import React from 'react';
import { Image, Linking, Modal, Pressable, ScrollView, Text, View } from 'react-native';
import {
  AlertTriangle,
  ExternalLink,
  Megaphone,
  Sparkles,
  X,
} from 'lucide-react-native';
import { useApp } from '@/context/AppContext';
import { getContrastingTextColor } from '@/theme/tokens';

function sanitizeActionHttpUrl(rawUrl?: string): string | null {
  const trimmed = rawUrl?.trim();
  if (
    !trimmed ||
    trimmed.startsWith('//') ||
    /[\u0000-\u001F\u007F]/.test(trimmed)
  ) {
    return null;
  }
  try {
    const candidate = /^[a-zA-Z][a-zA-Z0-9+.-]*:/.test(trimmed)
      ? trimmed
      : `https://${trimmed}`;
    const parsed = new URL(candidate);
    if (parsed.protocol !== 'http:' && parsed.protocol !== 'https:') {
      return null;
    }
    return parsed.toString();
  } catch {
    return null;
  }
}

export function AdminBroadcastModal() {
  const {
    fonts,
    tokens,
    activeAdminPopup,
    dismissAdminPopup,
    showErrorPopup,
  } = useApp();

  if (!activeAdminPopup) return null;

  const isUrgent = activeAdminPopup.severity === 'urgent';
  const isImportant = activeAdminPopup.severity === 'important';
  const badgeColor = isUrgent
    ? tokens.status.urgent.text
    : isImportant
      ? tokens.status.dueSoon.text
      : tokens.accent;
  const badgeBg = isUrgent
    ? tokens.status.urgent.bg
    : isImportant
      ? tokens.status.dueSoon.bg
      : tokens.accentSoft;
  const badgeBorder = isUrgent
    ? tokens.status.urgent.border
    : isImportant
      ? tokens.status.dueSoon.border
      : tokens.accentBorder;
  const badgeLabel = isUrgent
    ? 'URGENT NOTICE'
    : isImportant
      ? 'IMPORTANT MESSAGE'
      : 'SAMAY ANNOUNCEMENT';

  const handleOpenLink = async () => {
    const rawUrl = activeAdminPopup.actionUrl?.trim();
    if (!rawUrl) return;
    const safeUrl = sanitizeActionHttpUrl(rawUrl);
    if (!safeUrl) {
      showErrorPopup(
        'Invalid Link',
        'Only http:// and https:// links can be opened.'
      );
      return;
    }
    try {
      const supported = await Linking.canOpenURL(safeUrl);
      if (!supported) {
        showErrorPopup('Cannot Open Link', `Please open manually:\n${safeUrl}`);
        return;
      }
      await Linking.openURL(safeUrl);
      dismissAdminPopup(true);
    } catch {
      showErrorPopup('Open Link Failed', `Could not open:\n${safeUrl}`);
    }
  };

  return (
    <Modal
      visible={!!activeAdminPopup}
      transparent
      animationType="fade"
      statusBarTranslucent
      onRequestClose={() => dismissAdminPopup(true)}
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
            maxHeight: '85%',
            backgroundColor: tokens.surface,
            borderRadius: 22,
            borderWidth: 1,
            borderColor: badgeBorder,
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
                  backgroundColor: badgeBg,
                  borderWidth: 1,
                  borderColor: badgeBorder,
                  alignItems: 'center',
                  justifyContent: 'center',
                }}
              >
                {isUrgent ? (
                  <AlertTriangle size={19} color={badgeColor} strokeWidth={2.2} />
                ) : isImportant ? (
                  <Sparkles size={19} color={badgeColor} strokeWidth={2.2} />
                ) : (
                  <Megaphone size={19} color={badgeColor} strokeWidth={2.2} />
                )}
              </View>

              <View style={{ flex: 1 }}>
                <View
                  style={{
                    alignSelf: 'flex-start',
                    backgroundColor: badgeBg,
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
                      color: badgeColor,
                      letterSpacing: 0.5,
                    }}
                  >
                    {badgeLabel}
                  </Text>
                </View>
                <Text
                  style={{
                    fontFamily: fonts.displayBold,
                    fontSize: 16.5,
                    color: tokens.inkPrimary,
                  }}
                >
                  {activeAdminPopup.title}
                </Text>
              </View>
            </View>

            <Pressable
              onPress={() => dismissAdminPopup(true)}
              accessibilityLabel="Close announcement popup"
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
              <X size={16} color={tokens.inkSecondary} strokeWidth={2.3} />
            </Pressable>
          </View>

          <ScrollView
            showsVerticalScrollIndicator={false}
            style={{ maxHeight: 340 }}
          >
            <View
              style={{
                backgroundColor: tokens.inputFill,
                borderRadius: 14,
                borderWidth: 1,
                borderColor: tokens.surfaceBorder,
                padding: 13,
                gap: 10,
              }}
            >
              {activeAdminPopup.imageUrl ? (
                <Image
                  source={{ uri: activeAdminPopup.imageUrl }}
                  resizeMode="cover"
                  style={{
                    width: '100%',
                    height: 185,
                    borderRadius: 11,
                    backgroundColor: tokens.surface,
                  }}
                />
              ) : null}
              <Text
                style={{
                  fontFamily: fonts.bodyRegular,
                  fontSize: 13.5,
                  lineHeight: 23,
                  color: tokens.inkPrimary,
                }}
              >
                {activeAdminPopup.message}
              </Text>
            </View>
          </ScrollView>

          <View style={{ flexDirection: 'row', gap: 10 }}>
            {activeAdminPopup.actionUrl ? (
              <Pressable
                onPress={() => {
                  void handleOpenLink();
                }}
                style={({ pressed }) => ({
                  flex: 1,
                  height: 44,
                  borderRadius: 12,
                  backgroundColor: tokens.chipFill,
                  borderWidth: 1,
                  borderColor: tokens.chipBorder,
                  flexDirection: 'row',
                  alignItems: 'center',
                  justifyContent: 'center',
                  gap: 6,
                  opacity: pressed ? 0.8 : 1,
                })}
              >
                <ExternalLink size={15} color={tokens.inkPrimary} />
                <Text
                  style={{
                    fontFamily: fonts.bodyBold,
                    fontSize: 13,
                    color: tokens.inkPrimary,
                  }}
                >
                  {activeAdminPopup.actionLabel || 'Open Link'}
                </Text>
              </Pressable>
            ) : null}

            <Pressable
              onPress={() => dismissAdminPopup(true)}
              style={({ pressed }) => ({
                flex: 1,
                height: 44,
                borderRadius: 12,
                backgroundColor: isUrgent ? badgeColor : tokens.accent,
                alignItems: 'center',
                justifyContent: 'center',
                opacity: pressed ? 0.85 : 1,
              })}
            >
              <Text
                style={{
                  fontFamily: fonts.bodyBold,
                  fontSize: 13.5,
                  color: getContrastingTextColor(
                    isUrgent ? badgeColor : tokens.accent
                  ),
                }}
              >
                Got It
              </Text>
            </Pressable>
          </View>
        </View>
      </View>
    </Modal>
  );
}
