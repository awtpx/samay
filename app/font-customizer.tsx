import React from 'react';
import { Pressable, ScrollView, Text, View } from 'react-native';
import { SafeAreaView } from 'react-native-safe-area-context';
import { router } from 'expo-router';
import { ArrowLeft, Check, RotateCcw, Sparkles, Type } from 'lucide-react-native';
import { SamayLogo } from '@/components/SamayLogo';
import { useApp } from '@/context/AppContext';
import { AppFontPresetId, FONT_PRESETS, TABULAR_NUMS } from '@/theme/tokens';
import { triggerSelectionHaptic } from '@/utils/haptics';
import { safeGoBack } from '@/utils/navigation';

export default function FontCustomizerScreen() {
  const { tokens, fonts, fontPreset, setFontPreset } = useApp();

  const activeMeta =
    FONT_PRESETS.find((item) => item.id === fontPreset) ?? FONT_PRESETS[0];

  const handleSelectFont = (id: AppFontPresetId) => {
    setFontPreset(id);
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
          gap: 10,
        }}
      >
        <Pressable
          onPress={() => safeGoBack('/(tabs)/profile')}
          accessibilityRole="button"
          accessibilityLabel="Back to profile"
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

        <View style={{ flexDirection: 'row', alignItems: 'center', gap: 6 }}>
          <Type size={16} color={tokens.inkPrimary} strokeWidth={1.85} />
          <Text
            style={{
              fontFamily: fonts.displayBold,
              fontSize: 17,
              lineHeight: 22,
              letterSpacing: -0.35,
              color: tokens.inkPrimary,
            }}
          >
            App Typography
          </Text>
        </View>

        <Pressable
          onPress={() => {
            triggerSelectionHaptic();
            setFontPreset('default');
          }}
          accessibilityRole="button"
          accessibilityLabel="Reset font to default"
          style={({ pressed }) => ({
            width: 36,
            height: 36,
            borderRadius: 10,
            backgroundColor: tokens.chipFill,
            borderWidth: 1,
            borderColor: tokens.chipBorder,
            alignItems: 'center',
            justifyContent: 'center',
            opacity: pressed ? 0.78 : 1,
          })}
        >
          <RotateCcw size={15} color={tokens.inkSecondary} />
        </Pressable>
      </View>

      <ScrollView
        style={{ flex: 1 }}
        contentContainerStyle={{
          padding: 16,
          paddingBottom: 40,
          gap: 14,
        }}
        showsVerticalScrollIndicator={false}
      >
        {/* Live Preview Card */}
        <View
          testID="font-live-preview"
          style={{
            backgroundColor: tokens.surface,
            borderRadius: 12,
            borderWidth: 1,
            borderColor: tokens.surfaceBorder,
            padding: 16,
            gap: 10,
          }}
        >
          <View
            style={{
              flexDirection: 'row',
              alignItems: 'center',
              justifyContent: 'space-between',
              gap: 8,
            }}
          >
            <View style={{ flexDirection: 'row', alignItems: 'center', gap: 8 }}>
              <SamayLogo size={24} />
              <View
                style={{
                  flexDirection: 'row',
                  alignItems: 'center',
                  gap: 5,
                  paddingHorizontal: 8,
                  paddingVertical: 4,
                  borderRadius: 999,
                  backgroundColor: tokens.chipFill,
                  borderWidth: 1,
                  borderColor: tokens.chipBorder,
                }}
              >
                <Sparkles size={11} color={tokens.accentText} />
                <Text
                  style={{
                    fontFamily: fonts.monoMedium,
                    fontSize: 10,
                    lineHeight: 14,
                    letterSpacing: 0.7,
                    color: tokens.inkSecondary,
                  }}
                >
                  ACTIVE FONT • {activeMeta.label.toUpperCase()}
                </Text>
              </View>
            </View>
            <View
              style={{
                paddingHorizontal: 8,
                paddingVertical: 3,
                borderRadius: 6,
                backgroundColor: tokens.status.dueSoon.bg,
                borderWidth: 1,
                borderColor: tokens.status.dueSoon.border,
              }}
            >
              <Text
                style={{
                  fontFamily: fonts.monoMedium,
                  fontSize: 10.5,
                  lineHeight: 14,
                  color: tokens.status.dueSoon.text,
                  ...TABULAR_NUMS,
                }}
              >
                02d 14h
              </Text>
            </View>
          </View>

          <Text
            style={{
              fontFamily: fonts.displayBold,
              fontSize: 20,
              lineHeight: 26,
              letterSpacing: -0.5,
              color: tokens.inkPrimary,
            }}
          >
            CS301 • Algorithm Assignment 4
          </Text>
          <Text
            style={{
              fontFamily: fonts.bodyRegular,
              fontSize: 14,
              lineHeight: 21,
              letterSpacing: -0.1,
              color: tokens.inkBody,
            }}
          >
            {activeMeta.sampleText} Changes apply immediately across deadlines, cards, and navigation.
          </Text>
        </View>

        <Text
          style={{
            fontFamily: fonts.bodyBold,
            fontSize: 11,
            lineHeight: 14,
            letterSpacing: 0.8,
            color: tokens.inkMuted,
            marginTop: 4,
          }}
        >
          SELECT FONT STYLE
        </Text>

        {/* Curated Font Options */}
        {FONT_PRESETS.map((preset) => {
          const isSelected = preset.id === fontPreset;
          return (
            <Pressable
              key={preset.id}
              testID={`font-option-${preset.id}`}
              onPress={() => handleSelectFont(preset.id)}
              accessibilityRole="button"
              accessibilityState={{ selected: isSelected }}
              style={({ pressed }) => ({
                backgroundColor: tokens.surface,
                borderRadius: 12,
                borderWidth: 1,
                borderColor: isSelected ? tokens.inkPrimary : tokens.surfaceBorder,
                paddingHorizontal: 14,
                paddingVertical: 13,
                gap: 6,
                opacity: pressed ? 0.88 : 1,
              })}
            >
              <View
                style={{
                  flexDirection: 'row',
                  alignItems: 'center',
                  justifyContent: 'space-between',
                  gap: 10,
                }}
              >
                <View style={{ flex: 1, gap: 2 }}>
                  <View style={{ flexDirection: 'row', alignItems: 'center', gap: 8 }}>
                    <Text
                      style={{
                        fontFamily: preset.fonts.displayBold,
                        fontSize: 16,
                        lineHeight: 22,
                        letterSpacing: -0.3,
                        color: tokens.inkPrimary,
                      }}
                    >
                      {preset.label}
                    </Text>
                    {preset.id === 'default' ? (
                      <View
                        style={{
                          paddingHorizontal: 7,
                          paddingVertical: 2,
                          borderRadius: 6,
                          backgroundColor: tokens.chipFill,
                          borderWidth: 1,
                          borderColor: tokens.chipBorder,
                        }}
                      >
                        <Text
                          style={{
                            fontFamily: preset.fonts.monoMedium,
                            fontSize: 9.5,
                            lineHeight: 13,
                            color: tokens.inkSecondary,
                          }}
                        >
                          Default
                        </Text>
                      </View>
                    ) : null}
                  </View>
                  <Text
                    style={{
                      fontFamily: preset.fonts.bodyRegular,
                      fontSize: 12,
                      lineHeight: 17,
                      color: tokens.inkSecondary,
                    }}
                  >
                    {preset.subtitle}
                  </Text>
                </View>

                <View
                  style={{
                    width: 24,
                    height: 24,
                    borderRadius: 12,
                    backgroundColor: isSelected ? tokens.inkPrimary : tokens.chipFill,
                    borderWidth: 1,
                    borderColor: isSelected ? tokens.inkPrimary : tokens.chipBorder,
                    alignItems: 'center',
                    justifyContent: 'center',
                  }}
                >
                  {isSelected ? (
                    <Check size={13} color={tokens.canvas} strokeWidth={2.8} />
                  ) : null}
                </View>
              </View>

              <Text
                style={{
                  fontFamily: preset.fonts.bodyMedium,
                  fontSize: 13,
                  lineHeight: 18,
                  letterSpacing: -0.1,
                  color: tokens.inkMuted,
                }}
              >
                Aa Bb Cc • {preset.sampleText}
              </Text>
            </Pressable>
          );
        })}

        <Pressable
          onPress={() => router.back()}
          style={({ pressed }) => ({
            height: 44,
            borderRadius: 10,
            backgroundColor: tokens.inkPrimary,
            alignItems: 'center',
            justifyContent: 'center',
            marginTop: 4,
            opacity: pressed ? 0.88 : 1,
          })}
        >
          <Text
            style={{
              fontFamily: fonts.bodyBold,
              fontSize: 14,
              color: tokens.canvas,
            }}
          >
            Done
          </Text>
        </Pressable>
      </ScrollView>
    </SafeAreaView>
  );
}
