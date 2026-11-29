import React from 'react';
import { Pressable, ScrollView, Text, View } from 'react-native';
import { SafeAreaView } from 'react-native-safe-area-context';
import { router } from 'expo-router';
import { ArrowLeft, Check, RotateCcw, Sparkles, Type } from 'lucide-react-native';
import { SamayLogo } from '@/components/SamayLogo';
import { useApp } from '@/context/AppContext';
import { AppFontPresetId, FONT_PRESETS } from '@/theme/tokens';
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
          <Type size={16} color={tokens.accentText} />
          <Text
            style={{
              fontFamily: fonts.displayBold,
              fontSize: 16,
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
            borderRadius: 20,
            borderWidth: 1.5,
            borderColor: tokens.accentBorder,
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
              <SamayLogo size={26} />
              <View
                style={{
                  flexDirection: 'row',
                  alignItems: 'center',
                  gap: 5,
                  paddingHorizontal: 9,
                  paddingVertical: 4,
                  borderRadius: 999,
                  backgroundColor: tokens.accentSoft,
                  borderWidth: 1,
                  borderColor: tokens.accentBorder,
                }}
              >
                <Sparkles size={11} color={tokens.accentText} />
                <Text
                  style={{
                    fontFamily: fonts.bodyBold,
                    fontSize: 10,
                    color: tokens.accentText,
                  }}
                >
                  ACTIVE FONT • {activeMeta.label.toUpperCase()}
                </Text>
              </View>
            </View>
          </View>

          <Text
            style={{
              fontFamily: fonts.displayBold,
              fontSize: 20,
              color: tokens.inkPrimary,
            }}
          >
            CS301 • Algorithm Assignment 4
          </Text>
          <Text
            style={{
              fontFamily: fonts.bodyRegular,
              fontSize: 13.5,
              lineHeight: 20,
              color: tokens.inkBody,
            }}
          >
            {activeMeta.sampleText} Changes apply immediately across deadlines, cards, and navigation.
          </Text>
        </View>

        <Text
          style={{
            fontFamily: fonts.bodyBold,
            fontSize: 12,
            letterSpacing: 0.4,
            color: tokens.inkMuted,
            marginTop: 2,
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
                borderRadius: 16,
                borderWidth: isSelected ? 1.5 : 1,
                borderColor: isSelected ? tokens.accent : tokens.surfaceBorder,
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
                          borderRadius: 999,
                          backgroundColor: tokens.chipFill,
                          borderWidth: 1,
                          borderColor: tokens.chipBorder,
                        }}
                      >
                        <Text
                          style={{
                            fontFamily: preset.fonts.bodyBold,
                            fontSize: 9.5,
                            color: tokens.inkMuted,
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
                      color: tokens.inkSecondary,
                    }}
                  >
                    {preset.subtitle}
                  </Text>
                </View>

                <View
                  style={{
                    width: 26,
                    height: 26,
                    borderRadius: 13,
                    backgroundColor: isSelected ? tokens.accent : tokens.chipFill,
                    borderWidth: 1,
                    borderColor: isSelected ? tokens.accent : tokens.chipBorder,
                    alignItems: 'center',
                    justifyContent: 'center',
                  }}
                >
                  {isSelected ? (
                    <Check size={14} color={tokens.accentInk} strokeWidth={2.8} />
                  ) : null}
                </View>
              </View>

              <Text
                style={{
                  fontFamily: preset.fonts.bodyMedium,
                  fontSize: 12.5,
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
            height: 46,
            borderRadius: 12,
            backgroundColor: tokens.accent,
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
              color: tokens.accentInk,
            }}
          >
            Done
          </Text>
        </Pressable>
      </ScrollView>
    </SafeAreaView>
  );
}
