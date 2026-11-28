import React from 'react';
import { Modal, Pressable, Text, View } from 'react-native';
import { useSegments } from 'expo-router';
import { RefreshCw, Sparkles, X } from 'lucide-react-native';
import { useApp } from '@/context/AppContext';
import { fonts } from '@/theme/tokens';

export function OtaPatchModal() {
  const { tokens, otaPatchReady, applyOtaPatchNow, dismissOtaPatch } = useApp();
  const segments = useSegments();

  if (!otaPatchReady || segments[0] === 'app-update') return null;

  return (
    <Modal
      visible={otaPatchReady}
      transparent
      animationType="fade"
      statusBarTranslucent
      onRequestClose={dismissOtaPatch}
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
                <Text
                  style={{
                    fontFamily: fonts.bodyBold,
                    fontSize: 10,
                    color: tokens.accentText,
                    letterSpacing: 0.5,
                  }}
                >
                  OVER-THE-AIR PATCH READY
                </Text>
                <Text
                  style={{
                    fontFamily: fonts.displayBold,
                    fontSize: 16.5,
                    color: tokens.inkPrimary,
                    marginTop: 2,
                  }}
                >
                  Update Downloaded
                </Text>
              </View>
            </View>

            <Pressable
              onPress={dismissOtaPatch}
              accessibilityLabel="Close patch ready modal"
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

          <View
            style={{
              backgroundColor: tokens.inputFill,
              borderRadius: 14,
              borderWidth: 1,
              borderColor: tokens.surfaceBorder,
              padding: 13,
            }}
          >
            <Text
              style={{
                fontFamily: fonts.bodyRegular,
                fontSize: 13.5,
                lineHeight: 23,
                color: tokens.inkPrimary,
              }}
            >
              A new Samay patch has been downloaded in the background — no APK
              install required. Restart now to apply it immediately, or it will
              apply automatically next time you open Samay.
            </Text>
          </View>

          <View style={{ flexDirection: 'row', gap: 10 }}>
            <Pressable
              onPress={dismissOtaPatch}
              style={({ pressed }) => ({
                flex: 0.85,
                height: 44,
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
                  fontSize: 13,
                  color: tokens.inkSecondary,
                }}
              >
                Later
              </Text>
            </Pressable>

            <Pressable
              onPress={() => {
                void applyOtaPatchNow();
              }}
              style={({ pressed }) => ({
                flex: 1.3,
                height: 44,
                borderRadius: 12,
                backgroundColor: tokens.accent,
                flexDirection: 'row',
                alignItems: 'center',
                justifyContent: 'center',
                gap: 7,
                opacity: pressed ? 0.85 : 1,
              })}
            >
              <RefreshCw size={15} color={tokens.accentInk} strokeWidth={2.2} />
              <Text
                style={{
                  fontFamily: fonts.bodyBold,
                  fontSize: 13.5,
                  color: tokens.accentInk,
                }}
              >
                Restart &amp; Apply
              </Text>
            </Pressable>
          </View>
        </View>
      </View>
    </Modal>
  );
}
