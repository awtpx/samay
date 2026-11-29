import React, { useEffect } from 'react';
import {
  ActivityIndicator,
  BackHandler,
  Linking,
  Pressable,
  ScrollView,
  Text,
  View,
} from 'react-native';
import { SafeAreaView } from 'react-native-safe-area-context';
import {
  AlertTriangle,
  ArrowLeft,
  Check,
  CheckCircle2,
  Download,
  ExternalLink,
  RefreshCw,
  ShieldCheck,
  Sparkles,
} from 'lucide-react-native';
import { OtaUpdateStage, useApp } from '@/context/AppContext';
import { SamayLogo } from '@/components/SamayLogo';
import { CartoonUpdateBuddy } from '@/components/StudyIllustrations';
import { triggerSelectionHaptic } from '@/utils/haptics';
import { safeGoBack } from '@/utils/navigation';

const STEP_ORDER: OtaUpdateStage[] = [
  'checking',
  'downloading',
  'installing',
  'ready',
];

function getStepIndex(stage: OtaUpdateStage): number {
  const idx = STEP_ORDER.indexOf(stage);
  if (idx >= 0) return idx;
  if (stage === 'applying' || stage === 'up_to_date') return 3;
  return 0;
}

export default function AppUpdateProgressScreen() {
  const {
    fonts,
    tokens,
    installedAppVersion,
    installedAppDisplayVersion,
    pendingApkUpdate,
    apkUpdateTarget,
    apkNeedsPermission,
    startApkUpdateInstall,
    installReadyApkNow,
    openApkInstallPermissionSettings,
    otaStage,
    otaProgress,
    otaError,
    otaTargetVersion,
    isOtaPreviewMode,
    dismissUpdateScreen,
    checkForOtaPatch,
    applyOtaPatchNow,
  } = useApp();

  const isApkFlow = Boolean(apkUpdateTarget || pendingApkUpdate);
  const pct = Math.max(0, Math.min(100, Math.round(otaProgress * 100)));

  const isError = otaStage === 'error';
  const isReady = otaStage === 'ready';
  const isApplying = otaStage === 'applying';
  const isUpToDate = otaStage === 'up_to_date';
  const isPendingApkPrompt =
    Boolean(pendingApkUpdate) && (otaStage === 'idle' || otaStage === 'up_to_date');
  const currentIdx = isPendingApkPrompt ? 1 : getStepIndex(otaStage);
  const isWorking =
    !apkNeedsPermission &&
    (otaStage === 'checking' ||
      otaStage === 'downloading' ||
      otaStage === 'installing' ||
      isApplying);
  const isTransferActive =
    !isOtaPreviewMode &&
    !apkNeedsPermission &&
    (otaStage === 'downloading' ||
      otaStage === 'installing' ||
      otaStage === 'applying');
  const isLockedLiveUpdate =
    !isOtaPreviewMode &&
    Boolean(isTransferActive || pendingApkUpdate);

  useEffect(() => {
    if (!isLockedLiveUpdate) return;
    const sub = BackHandler.addEventListener('hardwareBackPress', () => true);
    return () => sub.remove();
  }, [isLockedLiveUpdate]);

  const stageTitle = isError
    ? isApkFlow
      ? 'APK Download Failed'
      : 'Update Check Failed'
    : apkNeedsPermission
      ? 'Permission Needed to Install'
      : isApplying
        ? 'Restarting & Applying...'
        : isReady
          ? isApkFlow
            ? 'APK Installer Ready'
            : 'Update Ready to Restart'
          : isUpToDate
            ? pendingApkUpdate
              ? 'New APK Update Available'
              : 'You Are Up to Date'
            : otaStage === 'installing'
              ? isApkFlow
                ? 'Launching APK Installer...'
                : 'Installing Update...'
              : otaStage === 'downloading'
                ? isApkFlow
                  ? `Downloading APK ${apkUpdateTarget?.versionLabel ?? ''}...`
                  : 'Downloading Update...'
                : 'Checking App Version...';

  const stageSubtitle = isError
    ? otaError || 'Update failed.'
    : apkNeedsPermission
      ? `Allow "Install unknown apps" for Samay in Android Settings to install ${apkUpdateTarget?.versionLabel ?? 'the new APK'}.`
      : isApplying
        ? `Applying ${otaTargetVersion ?? 'latest update'} and restarting Samay...`
        : isReady
          ? isApkFlow
            ? `Tap Install APK below if the Android system "Update" dialog did not open automatically.`
            : 'Tap Restart & Apply to finish updating.'
          : isUpToDate
            ? pendingApkUpdate
              ? `Installed APK is v${installedAppVersion}. New APK ${pendingApkUpdate.versionLabel} is ready to install.`
              : `Running APK v${installedAppVersion}${
                  installedAppDisplayVersion !== installedAppVersion
                    ? ` (Patch ${installedAppDisplayVersion})`
                    : ''
                }.`
            : otaStage === 'installing'
              ? isApkFlow
                ? 'Opening Android package installer to update Samay in-place...'
                : 'Installing update into your existing Samay app...'
              : otaStage === 'downloading'
                ? isApkFlow
                  ? `Fetching Samay ${apkUpdateTarget?.versionLabel ?? ''} APK (from v${installedAppVersion})...`
                  : `Downloading ${otaTargetVersion ?? 'latest version'}...`
                : 'Checking for the latest version...';

  const steps = isApkFlow
    ? [
        {
          label: `Check APK (v${installedAppVersion})`,
        },
        {
          label: otaTargetVersion
            ? `Fetch ${otaTargetVersion} APK`
            : 'Fetch APK package',
        },
        {
          label: 'Verify & allow installer',
        },
        {
          label: 'Install APK update',
        },
      ]
    : [
        {
          label: 'Check version',
        },
        {
          label: otaTargetVersion
            ? `Download ${otaTargetVersion}`
            : 'Download update',
        },
        {
          label: 'Install into existing app',
        },
        {
          label: 'Restart & Apply',
        },
      ];

  const handleCloseToApp = () => {
    if (isLockedLiveUpdate) return;
    triggerSelectionHaptic();
    dismissUpdateScreen();
    safeGoBack('/(tabs)');
  };

  return (
    <SafeAreaView
      edges={['top', 'bottom']}
      style={{ flex: 1, backgroundColor: tokens.canvas }}
    >
      {/* Top Bar */}
      <View
        style={{
          flexDirection: 'row',
          alignItems: 'center',
          justifyContent: 'space-between',
          paddingHorizontal: 16,
          paddingVertical: 12,
          borderBottomWidth: 1,
          borderBottomColor: tokens.divider,
        }}
      >
        {isLockedLiveUpdate ? (
          <View style={{ width: 64 }} />
        ) : (
          <Pressable
            onPress={handleCloseToApp}
            accessibilityRole="button"
            style={({ pressed }) => ({
              flexDirection: 'row',
              alignItems: 'center',
              gap: 6,
              paddingHorizontal: 10,
              paddingVertical: 6,
              borderRadius: 10,
              backgroundColor: tokens.chipFill,
              borderWidth: 1,
              borderColor: tokens.chipBorder,
              opacity: pressed ? 0.8 : 1,
            })}
          >
            <ArrowLeft size={16} color={tokens.inkPrimary} />
            <Text
              style={{
                fontFamily: fonts.bodyBold,
                fontSize: 12,
                color: tokens.inkPrimary,
              }}
            >
              Back
            </Text>
          </Pressable>
        )}

        <View style={{ flexDirection: 'row', alignItems: 'center', gap: 8 }}>
          <SamayLogo size={24} />
          <Text
            style={{
              fontFamily: fonts.displayBold,
              fontSize: 15.5,
              color: tokens.inkPrimary,
            }}
          >
            App Update
          </Text>
        </View>

        <View
          style={{
            paddingHorizontal: 9,
            paddingVertical: 4,
            borderRadius: 999,
            backgroundColor: tokens.accentSoft,
            borderWidth: 1,
            borderColor: tokens.accentBorder,
          }}
        >
          <Text
            style={{
              fontFamily: fonts.bodyBold,
              fontSize: 10,
              color: tokens.accentText,
            }}
          >
            v{installedAppDisplayVersion}
          </Text>
        </View>
      </View>

      <ScrollView
        contentContainerStyle={{
          flexGrow: 1,
          padding: 20,
          justifyContent: 'center',
          gap: 18,
        }}
        showsVerticalScrollIndicator={false}
      >
        {/* Main Status Card */}
        <View
          style={{
            backgroundColor: tokens.surface,
            borderRadius: 22,
            borderWidth: 1,
            borderColor: isError
              ? tokens.status.urgent.border
              : tokens.accentBorder,
            padding: 20,
            gap: 16,
          }}
        >
          <View style={{ alignItems: 'center', gap: 10 }}>
            {isWorking ? (
              <CartoonUpdateBuddy size={78} />
            ) : (
              <View
                style={{
                  width: 68,
                  height: 68,
                  borderRadius: 22,
                  backgroundColor: isError
                    ? tokens.status.urgent.bg
                    : tokens.accentSoft,
                  borderWidth: 1.5,
                  borderColor: isError
                    ? tokens.status.urgent.border
                    : tokens.accentBorder,
                  alignItems: 'center',
                  justifyContent: 'center',
                }}
              >
                {isError ? (
                  <AlertTriangle size={30} color={tokens.status.urgent.text} />
                ) : (
                  <CheckCircle2 size={32} color={tokens.accentText} />
                )}
              </View>
            )}

            {isOtaPreviewMode && (
              <View
                style={{
                  flexDirection: 'row',
                  alignItems: 'center',
                  gap: 5,
                  paddingHorizontal: 10,
                  paddingVertical: 3,
                  borderRadius: 999,
                  backgroundColor: tokens.chipFill,
                  borderWidth: 1,
                  borderColor: tokens.chipBorder,
                }}
              >
                <Sparkles size={11} color={tokens.accentText} />
                <Text
                  style={{
                    fontFamily: fonts.bodyBold,
                    fontSize: 10,
                    color: tokens.inkSecondary,
                  }}
                >
                  LOCAL PREVIEW MODE
                </Text>
              </View>
            )}

            <Text
              style={{
                fontFamily: fonts.displayBold,
                fontSize: 20,
                textAlign: 'center',
                color: tokens.inkPrimary,
              }}
            >
              {stageTitle}
            </Text>

            <Text
              style={{
                fontFamily: fonts.bodyRegular,
                fontSize: 12.5,
                lineHeight: 21,
                textAlign: 'center',
                color: tokens.inkSecondary,
              }}
            >
              {stageSubtitle}
            </Text>
          </View>

          {/* Progress Bar */}
          <View style={{ gap: 7 }}>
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
                  fontSize: 11,
                  color: tokens.inkSecondary,
                }}
              >
                {isError
                  ? 'Stopped'
                  : isApplying
                    ? 'Restarting & Applying...'
                    : isReady
                      ? 'Completed'
                      : otaStage === 'installing'
                        ? 'Installing...'
                        : otaStage === 'downloading'
                          ? 'Downloading...'
                          : isApkFlow
                            ? 'Update Required'
                            : 'Checking...'}
              </Text>
              <Text
                style={{
                  fontFamily: fonts.bodyBold,
                  fontSize: 12,
                  color: isError ? tokens.status.urgent.text : tokens.accentText,
                }}
              >
                {pct}%
              </Text>
            </View>

            <View
              style={{
                height: 10,
                borderRadius: 999,
                backgroundColor: tokens.chipFill,
                overflow: 'hidden',
                borderWidth: 1,
                borderColor: tokens.chipBorder,
              }}
            >
              <View
                style={{
                  width: `${pct}%`,
                  height: '100%',
                  borderRadius: 999,
                  backgroundColor: isError
                    ? tokens.status.urgent.text
                    : tokens.accent,
                }}
              />
            </View>
          </View>

          {/* Stepper Timeline */}
          <View
            style={{
              backgroundColor: tokens.inputFill,
              borderRadius: 16,
              borderWidth: 1,
              borderColor: tokens.surfaceBorder,
              padding: 14,
              gap: 12,
            }}
          >
            {steps.map((step, index) => {
              const done =
                isReady ||
                (isUpToDate && !isPendingApkPrompt) ||
                (index < currentIdx && !isError);
              const active =
                !isError &&
                !isReady &&
                !(isUpToDate && !isPendingApkPrompt) &&
                index === currentIdx;
              const failedHere = isError && index === currentIdx;

              return (
                <View
                  key={step.label}
                  style={{
                    flexDirection: 'row',
                    alignItems: 'center',
                    gap: 11,
                  }}
                >
                  <View
                    style={{
                      width: 26,
                      height: 26,
                      borderRadius: 13,
                      alignItems: 'center',
                      justifyContent: 'center',
                      backgroundColor: failedHere
                        ? tokens.status.urgent.bg
                        : done
                          ? tokens.accent
                          : active
                            ? tokens.accentSoft
                            : tokens.chipFill,
                      borderWidth: 1,
                      borderColor: failedHere
                        ? tokens.status.urgent.border
                        : done || active
                          ? tokens.accent
                          : tokens.chipBorder,
                    }}
                  >
                    {done ? (
                      <Check
                        size={14}
                        color={tokens.accentInk}
                        strokeWidth={2.8}
                      />
                    ) : active ? (
                      <ActivityIndicator size="small" color={tokens.accentText} />
                    ) : failedHere ? (
                      <AlertTriangle
                        size={13}
                        color={tokens.status.urgent.text}
                      />
                    ) : (
                      <Text
                        style={{
                          fontFamily: fonts.bodyBold,
                          fontSize: 10,
                          color: tokens.inkMuted,
                        }}
                      >
                        {index + 1}
                      </Text>
                    )}
                  </View>

                  <Text
                    style={{
                      flex: 1,
                      fontFamily:
                        done || active ? fonts.bodyBold : fonts.bodyMedium,
                      fontSize: 12.5,
                      color:
                        done || active ? tokens.inkPrimary : tokens.inkMuted,
                    }}
                  >
                    {step.label}
                  </Text>
                </View>
              );
            })}
          </View>

          {/* Action Buttons */}
          {apkNeedsPermission ? (
            <View style={{ gap: 10 }}>
              <Pressable
                onPress={() => {
                  void openApkInstallPermissionSettings();
                }}
                style={({ pressed }) => ({
                  minHeight: 50,
                  borderRadius: 14,
                  backgroundColor: tokens.accent,
                  flexDirection: 'row',
                  alignItems: 'center',
                  justifyContent: 'center',
                  gap: 8,
                  paddingHorizontal: 16,
                  opacity: pressed ? 0.86 : 1,
                })}
              >
                <ShieldCheck size={17} color={tokens.accentInk} strokeWidth={2.4} />
                <Text
                  style={{
                    fontFamily: fonts.bodyBold,
                    fontSize: 13.5,
                    color: tokens.accentInk,
                  }}
                >
                  Open Permission Settings
                </Text>
              </Pressable>

              <Pressable
                onPress={() => {
                  void installReadyApkNow();
                }}
                style={({ pressed }) => ({
                  minHeight: 46,
                  borderRadius: 12,
                  backgroundColor: tokens.accentSoft,
                  borderWidth: 1,
                  borderColor: tokens.accentBorder,
                  flexDirection: 'row',
                  alignItems: 'center',
                  justifyContent: 'center',
                  gap: 7,
                  opacity: pressed ? 0.85 : 1,
                })}
              >
                <Download size={15} color={tokens.accentText} strokeWidth={2.3} />
                <Text
                  style={{
                    fontFamily: fonts.bodyBold,
                    fontSize: 13,
                    color: tokens.accentText,
                  }}
                >
                  Install APK Now
                </Text>
              </Pressable>

              {!isLockedLiveUpdate ? (
                <Pressable
                  onPress={handleCloseToApp}
                  style={({ pressed }) => ({
                    minHeight: 42,
                    borderRadius: 10,
                    backgroundColor: tokens.chipFill,
                    borderWidth: 1,
                    borderColor: tokens.chipBorder,
                    alignItems: 'center',
                    justifyContent: 'center',
                    opacity: pressed ? 0.8 : 1,
                  })}
                >
                  <Text
                    style={{
                      fontFamily: fonts.bodyBold,
                      fontSize: 12.5,
                      color: tokens.inkSecondary,
                    }}
                  >
                    Later
                  </Text>
                </Pressable>
              ) : null}
            </View>
          ) : isReady ? (
            <View style={{ gap: 10 }}>
              <Pressable
                onPress={() => {
                  if (isApkFlow) {
                    void installReadyApkNow();
                  } else {
                    void applyOtaPatchNow();
                  }
                }}
                style={({ pressed }) => ({
                  minHeight: 48,
                  borderRadius: 10,
                  backgroundColor: tokens.inkPrimary,
                  flexDirection: 'row',
                  alignItems: 'center',
                  justifyContent: 'center',
                  gap: 8,
                  paddingHorizontal: 16,
                  opacity: pressed ? 0.86 : 1,
                })}
              >
                {isApkFlow ? (
                  <Download size={17} color={tokens.canvas} strokeWidth={2.4} />
                ) : (
                  <RefreshCw size={17} color={tokens.canvas} strokeWidth={2.4} />
                )}
                <Text
                  style={{
                    fontFamily: fonts.bodyBold,
                    fontSize: 13.5,
                    color: tokens.canvas,
                  }}
                >
                  {isApkFlow ? 'Install APK Now' : 'Apply & Restart'}
                </Text>
              </Pressable>

              {!isLockedLiveUpdate ? (
                <Pressable
                  onPress={handleCloseToApp}
                  style={({ pressed }) => ({
                    minHeight: 44,
                    borderRadius: 10,
                    backgroundColor: tokens.chipFill,
                    borderWidth: 1,
                    borderColor: tokens.chipBorder,
                    alignItems: 'center',
                    justifyContent: 'center',
                    opacity: pressed ? 0.8 : 1,
                  })}
                >
                  <Text
                    style={{
                      fontFamily: fonts.bodyBold,
                      fontSize: 12.5,
                      color: tokens.inkSecondary,
                    }}
                  >
                    Later
                  </Text>
                </Pressable>
              ) : null}
            </View>
          ) : isError ? (
            <View style={{ gap: 10 }}>
              <View style={{ flexDirection: 'row', gap: 10 }}>
                {!isLockedLiveUpdate ? (
                  <Pressable
                    onPress={handleCloseToApp}
                    style={({ pressed }) => ({
                      flex: 1,
                      minHeight: 46,
                      borderRadius: 12,
                      backgroundColor: tokens.chipFill,
                      borderWidth: 1,
                      borderColor: tokens.chipBorder,
                      alignItems: 'center',
                      justifyContent: 'center',
                      opacity: pressed ? 0.8 : 1,
                    })}
                  >
                    <Text
                      style={{
                        fontFamily: fonts.bodyBold,
                        fontSize: 12.5,
                        color: tokens.inkSecondary,
                      }}
                    >
                      Continue to App
                    </Text>
                  </Pressable>
                ) : null}
                <Pressable
                  onPress={() => {
                    if (apkUpdateTarget) {
                      void startApkUpdateInstall(apkUpdateTarget);
                    } else {
                      void checkForOtaPatch(true);
                    }
                  }}
                  style={({ pressed }) => ({
                    flex: 1.2,
                    minHeight: 46,
                    borderRadius: 12,
                    backgroundColor: tokens.accent,
                    flexDirection: 'row',
                    alignItems: 'center',
                    justifyContent: 'center',
                    gap: 6,
                    opacity: pressed ? 0.86 : 1,
                  })}
                >
                  <RefreshCw size={15} color={tokens.accentInk} strokeWidth={2.3} />
                  <Text
                    style={{
                      fontFamily: fonts.bodyBold,
                      fontSize: 12.5,
                      color: tokens.accentInk,
                    }}
                  >
                    Retry Update
                  </Text>
                </Pressable>
              </View>
              {apkUpdateTarget?.downloadUrl ? (
                <Pressable
                  onPress={() => {
                    void Linking.openURL(apkUpdateTarget.downloadUrl.trim());
                  }}
                  style={({ pressed }) => ({
                    minHeight: 42,
                    borderRadius: 12,
                    backgroundColor: tokens.accentSoft,
                    borderWidth: 1,
                    borderColor: tokens.accentBorder,
                    flexDirection: 'row',
                    alignItems: 'center',
                    justifyContent: 'center',
                    gap: 6,
                    opacity: pressed ? 0.8 : 1,
                  })}
                >
                  <ExternalLink size={14} color={tokens.accentText} />
                  <Text
                    style={{
                      fontFamily: fonts.bodyBold,
                      fontSize: 12.5,
                      color: tokens.accentText,
                    }}
                  >
                    Download APK in Browser
                  </Text>
                </Pressable>
              ) : null}
            </View>
          ) : isTransferActive ? (
            <View
              style={{
                minHeight: 46,
                borderRadius: 12,
                backgroundColor: tokens.accentSoft,
                borderWidth: 1,
                borderColor: tokens.accentBorder,
                flexDirection: 'row',
                alignItems: 'center',
                justifyContent: 'center',
                gap: 8,
                paddingHorizontal: 14,
              }}
            >
              <ActivityIndicator size="small" color={tokens.accentText} />
              <Text
                style={{
                  fontFamily: fonts.bodyBold,
                  fontSize: 12,
                  color: tokens.accentText,
                }}
              >
                {isApplying
                  ? 'Restarting to apply update...'
                  : otaStage === 'installing'
                    ? 'Installing update — please wait...'
                    : 'Downloading update — please wait...'}
              </Text>
            </View>
          ) : isWorking ? (
            isLockedLiveUpdate ? null : (
              <Pressable
                onPress={handleCloseToApp}
                style={({ pressed }) => ({
                  minHeight: 44,
                  borderRadius: 12,
                  backgroundColor: tokens.chipFill,
                  borderWidth: 1,
                  borderColor: tokens.chipBorder,
                  alignItems: 'center',
                  justifyContent: 'center',
                  opacity: pressed ? 0.8 : 1,
                })}
              >
                <Text
                  style={{
                    fontFamily: fonts.bodyBold,
                    fontSize: 12,
                    color: tokens.inkSecondary,
                  }}
                >
                  Close Preview
                </Text>
              </Pressable>
            )
          ) : (
            <View style={{ gap: 10 }}>
              {pendingApkUpdate ? (
                <>
                  <Pressable
                    onPress={() => {
                      void startApkUpdateInstall(pendingApkUpdate);
                    }}
                    style={({ pressed }) => ({
                      minHeight: 46,
                      borderRadius: 12,
                      backgroundColor: tokens.accent,
                      alignItems: 'center',
                      justifyContent: 'center',
                      opacity: pressed ? 0.86 : 1,
                    })}
                  >
                    <Text
                      style={{
                        fontFamily: fonts.bodyBold,
                        fontSize: 13,
                        color: tokens.accentInk,
                      }}
                    >
                      Install APK {pendingApkUpdate.versionLabel}
                    </Text>
                  </Pressable>
                  <Pressable
                    onPress={() => {
                      void Linking.openURL(pendingApkUpdate.downloadUrl.trim());
                    }}
                    style={({ pressed }) => ({
                      minHeight: 44,
                      borderRadius: 12,
                      backgroundColor: tokens.chipFill,
                      borderWidth: 1,
                      borderColor: tokens.chipBorder,
                      flexDirection: 'row',
                      alignItems: 'center',
                      justifyContent: 'center',
                      gap: 7,
                      opacity: pressed ? 0.85 : 1,
                    })}
                  >
                    <ExternalLink size={15} color={tokens.inkSecondary} />
                    <Text
                      style={{
                        fontFamily: fonts.bodyBold,
                        fontSize: 12.5,
                        color: tokens.inkSecondary,
                      }}
                    >
                      Download APK in Browser
                    </Text>
                  </Pressable>
                </>
              ) : null}
              {!isLockedLiveUpdate ? (
                <Pressable
                  onPress={handleCloseToApp}
                  style={({ pressed }) => ({
                    minHeight: 46,
                    borderRadius: 12,
                    backgroundColor: pendingApkUpdate ? tokens.chipFill : tokens.accent,
                    borderWidth: pendingApkUpdate ? 1 : 0,
                    borderColor: tokens.chipBorder,
                    alignItems: 'center',
                    justifyContent: 'center',
                    opacity: pressed ? 0.86 : 1,
                  })}
                >
                  <Text
                    style={{
                      fontFamily: fonts.bodyBold,
                      fontSize: 13,
                      color: pendingApkUpdate ? tokens.inkSecondary : tokens.accentInk,
                    }}
                  >
                    Back to App
                  </Text>
                </Pressable>
              ) : null}
            </View>
          )}
        </View>
      </ScrollView>
    </SafeAreaView>
  );
}
