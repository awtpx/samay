import React from 'react';
import { Modal, Pressable, Text, View } from 'react-native';
import { AlertTriangle, CheckCircle2, X } from 'lucide-react-native';
import { useApp } from '@/context/AppContext';
import { getContrastingTextColor } from '@/theme/tokens';

export function StatusPopupModal() {
  const { fonts, tokens, activePopup, popupQueueCount, dismissPopup } = useApp();

  if (!activePopup) return null;

  const isSuccess = activePopup.variant === 'success';
  const palette = isSuccess ? tokens.status.completed : tokens.status.urgent;
  const Icon = isSuccess ? CheckCircle2 : AlertTriangle;

  return (
    <Modal
      visible={!!activePopup}
      transparent
      animationType="fade"
      statusBarTranslucent
      onRequestClose={() => dismissPopup(false)}
    >
      <View
        style={{
          flex: 1,
          backgroundColor: 'rgba(15, 23, 42, 0.58)',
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
            borderRadius: 20,
            borderWidth: 1,
            borderColor: palette.border,
            padding: 18,
            gap: 14,
            shadowColor: '#000',
            shadowOffset: { width: 0, height: 12 },
            shadowOpacity: 0.22,
            shadowRadius: 24,
            elevation: 12,
          }}
        >
          {/* Header */}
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
                  width: 38,
                  height: 38,
                  borderRadius: 12,
                  backgroundColor: palette.bg,
                  borderWidth: 1,
                  borderColor: palette.border,
                  alignItems: 'center',
                  justifyContent: 'center',
                }}
              >
                <Icon size={19} color={palette.text} strokeWidth={2.2} />
              </View>
              <View style={{ flex: 1 }}>
                <Text
                  style={{
                    fontFamily: fonts.displayBold,
                    fontSize: 16,
                    color: tokens.inkPrimary,
                  }}
                >
                  {activePopup.title}
                </Text>
                {isSuccess && activePopup.code ? (
                  <Text
                    style={{
                      fontFamily: fonts.bodyBold,
                      fontSize: 10,
                      color: palette.text,
                      marginTop: 2,
                      letterSpacing: 0.4,
                    }}
                  >
                    {activePopup.code}
                  </Text>
                ) : null}
              </View>
            </View>

            <Pressable
              onPress={() => dismissPopup(false)}
              accessibilityLabel="Close status popup"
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
              <X size={15} color={tokens.inkSecondary} />
            </Pressable>
          </View>

          {/* Message Body */}
          <View
            style={{
              backgroundColor: palette.bg,
              borderColor: palette.border,
              borderWidth: 1,
              borderRadius: 12,
              padding: 12,
            }}
          >
            <Text
              selectable
              style={{
                fontFamily: fonts.bodyMedium,
                fontSize: 13.5,
                lineHeight: 23,
                color: palette.text,
              }}
            >
              {activePopup.message}
            </Text>
          </View>

          {/* Footer Buttons */}
          <View
            style={{
              flexDirection: 'row',
              alignItems: 'center',
              justifyContent: 'space-between',
              gap: 10,
            }}
          >
            {popupQueueCount > 1 ? (
              <Pressable
                onPress={() => dismissPopup(true)}
                style={({ pressed }) => ({
                  paddingHorizontal: 12,
                  height: 40,
                  borderRadius: 11,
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
                  Clear All ({popupQueueCount})
                </Text>
              </Pressable>
            ) : (
              <View />
            )}

            <Pressable
              onPress={() => dismissPopup(false)}
              style={({ pressed }) => ({
                flex: popupQueueCount > 1 ? 1 : undefined,
                minWidth: 110,
                height: 40,
                paddingHorizontal: 18,
                borderRadius: 11,
                backgroundColor: palette.text,
                alignItems: 'center',
                justifyContent: 'center',
                opacity: pressed ? 0.88 : 1,
              })}
            >
              <Text
                style={{
                  fontFamily: fonts.bodyBold,
                  fontSize: 13.5,
                  color: getContrastingTextColor(palette.text),
                }}
              >
                {popupQueueCount > 1
                  ? 'Next'
                  : isSuccess
                  ? 'Done'
                  : 'OK, Got It'}
              </Text>
            </Pressable>
          </View>
        </View>
      </View>
    </Modal>
  );
}
