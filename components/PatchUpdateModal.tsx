import React, { useState } from 'react';
import {
  ActivityIndicator,
  Linking,
  Modal,
  Pressable,
  Text,
  View,
} from 'react-native';
import { Download, ExternalLink, ShieldCheck, Sparkles, X } from 'lucide-react-native';
import { useApp } from '@/context/AppContext';
import {
  downloadAndInstallApk,
  installDownloadedApkFile,
  isDirectApkDownloadUrl,
  isInAppApkInstallerSupported,
} from '@/lib/apkUpdater';
import { fonts } from '@/theme/tokens';

export function PatchUpdateModal() {
  const { activePatchUpdate } = useApp();

  if (
    !activePatchUpdate ||
    activePatchUpdate.versionLabel.trim().toUpperCase().startsWith('POPUP:') ||
    activePatchUpdate.downloadUrl.trim().startsWith('none://')
  ) {
    return null;
  }

  return <PatchUpdateModalBody key={activePatchUpdate.id} />;
}

function PatchUpdateModalBody() {
  const {
    tokens,
    installedAppVersion,
    activePatchUpdate,
    dismissPatchUpdate,
    showErrorPopup,
  } = useApp();

  const [downloading, setDownloading] = useState(false);
  const [downloadProgress, setDownloadProgress] = useState(0);
  const [downloadedFilePath, setDownloadedFilePath] = useState<string | null>(null);
  const [needsUnknownSourcePerm, setNeedsUnknownSourcePerm] = useState(false);
  const [installError, setInstallError] = useState<string | null>(null);

  if (!activePatchUpdate) {
    return null;
  }

  const canDirectInstall =
    isInAppApkInstallerSupported() &&
    isDirectApkDownloadUrl(activePatchUpdate.downloadUrl);

  const handleOpenInBrowser = async () => {
    const url = activePatchUpdate.downloadUrl.trim();
    if (!url) {
      showErrorPopup('Missing Link', 'No download link was provided for this update.');
      return;
    }
    try {
      const supported = await Linking.canOpenURL(url);
      if (!supported) {
        showErrorPopup(
          'Cannot Open Link',
          `Open this release link in your browser:\n${url}`
        );
        return;
      }
      await Linking.openURL(url);
      dismissPatchUpdate(true);
    } catch {
      showErrorPopup(
        'Open Link Failed',
        `Please open the release link manually:\n${url}`
      );
    }
  };

  const handleDownloadAndInstall = async () => {
    if (downloading) return;
    const url = activePatchUpdate.downloadUrl.trim();
    if (!url) {
      showErrorPopup('Missing Link', 'No download link was provided for this update.');
      return;
    }

    if (!canDirectInstall) {
      await handleOpenInBrowser();
      return;
    }

    setInstallError(null);

    if (downloadedFilePath) {
      const retryInstall = await installDownloadedApkFile(downloadedFilePath);
      if (retryInstall.status === 'permission_required') {
        setNeedsUnknownSourcePerm(true);
        return;
      }
      if (retryInstall.status === 'installer_launched') {
        setNeedsUnknownSourcePerm(false);
        return;
      }
      setDownloadedFilePath(null);
    }

    setDownloading(true);
    setDownloadProgress(0.03);
    setNeedsUnknownSourcePerm(false);

    try {
      const outcome = await downloadAndInstallApk(
        url,
        activePatchUpdate.versionLabel,
        (pct) => setDownloadProgress(pct),
        activePatchUpdate.id
      );

      if (outcome.status === 'unsupported') {
        await handleOpenInBrowser();
        return;
      }

      if (outcome.status === 'permission_required') {
        setDownloadedFilePath(outcome.filePath ?? null);
        setNeedsUnknownSourcePerm(true);
        return;
      }

      if (outcome.status === 'error') {
        setInstallError(outcome.error || 'Could not download APK update.');
        return;
      }

      setDownloadedFilePath(outcome.filePath ?? null);
      setNeedsUnknownSourcePerm(false);
    } finally {
      setDownloading(false);
    }
  };

  const pctLabel = Math.max(0, Math.min(100, Math.round(downloadProgress * 100)));

  return (
    <Modal
      visible={!!activePatchUpdate}
      transparent
      animationType="fade"
      statusBarTranslucent
      onRequestClose={() => {
        if (!downloading) dismissPatchUpdate(true);
      }}
    >
      <View
        style={{
          flex: 1,
          backgroundColor: 'rgba(0, 0, 0, 0.72)',
          alignItems: 'center',
          justifyContent: 'center',
          padding: 20,
        }}
      >
        <View
          accessibilityRole="alert"
          style={{
            width: '100%',
            maxWidth: 400,
            backgroundColor: tokens.surface,
            borderRadius: 22,
            borderWidth: 1,
            borderColor: tokens.accentBorder,
            padding: 18,
            gap: 14,
            shadowColor: '#000',
            shadowOffset: { width: 0, height: 12 },
            shadowOpacity: 0.28,
            shadowRadius: 24,
            elevation: 14,
          }}
        >
          <View
            style={{
              flexDirection: 'row',
              alignItems: 'flex-start',
              justifyContent: 'space-between',
              gap: 12,
            }}
          >
            <View
              style={{
                flexDirection: 'row',
                alignItems: 'center',
                gap: 10,
                flex: 1,
              }}
            >
              <View
                style={{
                  width: 40,
                  height: 40,
                  borderRadius: 12,
                  backgroundColor: tokens.accentSoft,
                  borderWidth: 1,
                  borderColor: tokens.accentBorder,
                  alignItems: 'center',
                  justifyContent: 'center',
                }}
              >
                <Sparkles size={19} color={tokens.accentText} strokeWidth={2.2} />
              </View>
              <View style={{ flex: 1 }}>
                <View
                  style={{
                    alignSelf: 'flex-start',
                    backgroundColor: tokens.accentSoft,
                    borderRadius: 999,
                    paddingHorizontal: 8,
                    paddingVertical: 2,
                    marginBottom: 4,
                  }}
                >
                  <Text
                    style={{
                      fontFamily: fonts.bodyBold,
                      fontSize: 10,
                      color: tokens.accentText,
                      letterSpacing: 0.5,
                    }}
                  >
                    APK UPDATE {activePatchUpdate.versionLabel.toUpperCase()}
                  </Text>
                </View>
                <Text
                  style={{
                    fontFamily: fonts.displayBold,
                    fontSize: 16.5,
                    color: tokens.inkPrimary,
                  }}
                >
                  {activePatchUpdate.title}
                </Text>
              </View>
            </View>

            {!downloading && (
              <Pressable
                onPress={() => dismissPatchUpdate(true)}
                accessibilityLabel="Dismiss APK update modal"
                style={({ pressed }) => ({
                  width: 30,
                  height: 30,
                  borderRadius: 9,
                  backgroundColor: tokens.chipFill,
                  alignItems: 'center',
                  justifyContent: 'center',
                  opacity: pressed ? 0.75 : 1,
                })}
              >
                <X size={16} color={tokens.inkMuted} />
              </Pressable>
            )}
          </View>

          <View
            style={{
              backgroundColor: tokens.inputFill,
              borderRadius: 12,
              borderWidth: 1,
              borderColor: tokens.surfaceBorder,
              padding: 12,
              gap: 6,
            }}
          >
            <Text
              style={{
                fontFamily: fonts.bodyBold,
                fontSize: 11.5,
                color: tokens.inkSecondary,
              }}
            >
              Installed APK: v{installedAppVersion} → New APK: {activePatchUpdate.versionLabel}
            </Text>
            <Text
              style={{
                fontFamily: fonts.bodyRegular,
                fontSize: 13.5,
                lineHeight: 22,
                color: tokens.inkBody,
              }}
            >
              {activePatchUpdate.message}
            </Text>
            <Text
              style={{
                fontFamily: fonts.bodyMedium,
                fontSize: 11,
                color: tokens.inkMuted,
              }}
            >
              Installing this APK updates Samay in Android Settings and persists even if you clear app data.
            </Text>
          </View>

          {downloading && (
            <View style={{ gap: 6 }}>
              <View
                style={{
                  flexDirection: 'row',
                  alignItems: 'center',
                  justifyContent: 'space-between',
                }}
              >
                <Text
                  style={{
                    fontFamily: fonts.bodyBold,
                    fontSize: 11.5,
                    color: tokens.inkSecondary,
                  }}
                >
                  Downloading APK package...
                </Text>
                <Text
                  style={{
                    fontFamily: fonts.bodyBold,
                    fontSize: 11.5,
                    color: tokens.accentText,
                  }}
                >
                  {pctLabel}%
                </Text>
              </View>
              <View
                style={{
                  height: 8,
                  borderRadius: 999,
                  backgroundColor: tokens.chipFill,
                  overflow: 'hidden',
                  borderWidth: 1,
                  borderColor: tokens.chipBorder,
                }}
              >
                <View
                  style={{
                    width: `${pctLabel}%`,
                    height: '100%',
                    borderRadius: 999,
                    backgroundColor: tokens.accent,
                  }}
                />
              </View>
            </View>
          )}

          {needsUnknownSourcePerm && (
            <View
              style={{
                backgroundColor: tokens.accentSoft,
                borderRadius: 12,
                borderWidth: 1,
                borderColor: tokens.accentBorder,
                padding: 11,
                flexDirection: 'row',
                alignItems: 'center',
                gap: 9,
              }}
            >
              <ShieldCheck size={18} color={tokens.accentText} />
              <Text
                style={{
                  flex: 1,
                  fontFamily: fonts.bodyMedium,
                  fontSize: 12,
                  lineHeight: 18,
                  color: tokens.inkPrimary,
                }}
              >
                Enable &quot;Allow from this source&quot; in Settings, then tap Install APK below.
              </Text>
            </View>
          )}

          {installError && (
            <View
              style={{
                backgroundColor: tokens.status.urgent.bg,
                borderRadius: 12,
                borderWidth: 1,
                borderColor: tokens.status.urgent.border,
                padding: 10,
                gap: 6,
              }}
            >
              <Text
                style={{
                  fontFamily: fonts.bodyMedium,
                  fontSize: 12,
                  color: tokens.status.urgent.text,
                }}
              >
                {installError}
              </Text>
              <Pressable
                onPress={() => {
                  void handleOpenInBrowser();
                }}
                style={{
                  flexDirection: 'row',
                  alignItems: 'center',
                  gap: 5,
                  alignSelf: 'flex-start',
                }}
              >
                <ExternalLink size={13} color={tokens.accentText} />
                <Text
                  style={{
                    fontFamily: fonts.bodyBold,
                    fontSize: 12,
                    color: tokens.accentText,
                  }}
                >
                  Open download link in browser instead
                </Text>
              </Pressable>
            </View>
          )}

          <View style={{ flexDirection: 'row', gap: 10 }}>
            <Pressable
              disabled={downloading}
              onPress={() => dismissPatchUpdate(true)}
              style={({ pressed }) => ({
                flex: 0.8,
                height: 44,
                borderRadius: 12,
                backgroundColor: tokens.chipFill,
                borderWidth: 1,
                borderColor: tokens.chipBorder,
                alignItems: 'center',
                justifyContent: 'center',
                opacity: downloading ? 0.45 : pressed ? 0.85 : 1,
              })}
            >
              <Text
                style={{
                  fontFamily: fonts.bodyBold,
                  fontSize: 13,
                  color: tokens.inkSecondary,
                }}
              >
                Later
              </Text>
            </Pressable>

            <Pressable
              disabled={downloading}
              onPress={() => {
                void handleDownloadAndInstall();
              }}
              style={({ pressed }) => ({
                flex: 1.5,
                height: 44,
                borderRadius: 12,
                backgroundColor: tokens.accent,
                flexDirection: 'row',
                alignItems: 'center',
                justifyContent: 'center',
                gap: 7,
                opacity: downloading || pressed ? 0.86 : 1,
              })}
            >
              {downloading ? (
                <ActivityIndicator size="small" color={tokens.accentInk} />
              ) : (
                <Download size={16} color={tokens.accentInk} strokeWidth={2.3} />
              )}
              <Text
                style={{
                  fontFamily: fonts.bodyBold,
                  fontSize: 13.5,
                  color: tokens.accentInk,
                }}
              >
                {downloading
                  ? `Downloading ${pctLabel}%`
                  : downloadedFilePath
                    ? 'Install APK'
                    : canDirectInstall
                      ? 'Download & Install'
                      : 'Download APK'}
              </Text>
            </Pressable>
          </View>
        </View>
      </View>
    </Modal>
  );
}
