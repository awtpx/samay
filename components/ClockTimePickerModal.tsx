import React, { useEffect, useState } from 'react';
import { Modal, Pressable, Text, View } from 'react-native';
import { Clock, Minus, Plus, X } from 'lucide-react-native';
import { useApp } from '@/context/AppContext';
import { fonts } from '@/theme/tokens';
import { triggerSelectionHaptic } from '@/utils/haptics';

interface TimePreset {
  label: string;
  hhmm: string;
}

interface ClockTimePickerModalProps {
  visible: boolean;
  title: string;
  subtitle?: string;
  valueHHMM: string;
  presets?: TimePreset[];
  onClose: () => void;
  onSave: (hhmm: string) => void;
}

export function formatHHMM12h(hhmm?: string, fallback = '8:00 AM'): string {
  if (!hhmm || !/^\d{1,2}:\d{2}$/.test(hhmm.trim())) return fallback;
  const [hStr, mStr] = hhmm.trim().split(':');
  const h24 = Number(hStr);
  const m = Number(mStr);
  if (
    !Number.isFinite(h24) ||
    !Number.isFinite(m) ||
    h24 < 0 ||
    h24 > 23 ||
    m < 0 ||
    m > 59
  ) {
    return fallback;
  }
  const period = h24 >= 12 ? 'PM' : 'AM';
  const h12 = h24 % 12 === 0 ? 12 : h24 % 12;
  return `${h12}:${String(m).padStart(2, '0')} ${period}`;
}

function parseToParts(hhmm: string): { hour24: number; minute: number } {
  if (!hhmm || !/^\d{1,2}:\d{2}$/.test(hhmm.trim())) {
    return { hour24: 8, minute: 0 };
  }
  const [hStr, mStr] = hhmm.trim().split(':');
  const h = Math.max(0, Math.min(23, Number(hStr) || 0));
  const m = Math.max(0, Math.min(59, Number(mStr) || 0));
  return { hour24: h, minute: m };
}

function toHHMM(hour24: number, minute: number): string {
  const h = ((hour24 % 24) + 24) % 24;
  const m = ((minute % 60) + 60) % 60;
  return `${String(h).padStart(2, '0')}:${String(m).padStart(2, '0')}`;
}

export function ClockTimePickerModal({
  visible,
  title,
  subtitle,
  valueHHMM,
  presets = [],
  onClose,
  onSave,
}: ClockTimePickerModalProps) {
  const { tokens } = useApp();
  const [hour24, setHour24] = useState(() => parseToParts(valueHHMM).hour24);
  const [minute, setMinute] = useState(() => parseToParts(valueHHMM).minute);

  useEffect(() => {
    if (visible) {
      const parsed = parseToParts(valueHHMM);
      setHour24(parsed.hour24);
      setMinute(parsed.minute);
    }
  }, [valueHHMM, visible]);

  const isPm = hour24 >= 12;
  const hour12 = hour24 % 12 === 0 ? 12 : hour24 % 12;
  const currentHHMM = toHHMM(hour24, minute);

  const adjustHour = (delta: number) => {
    triggerSelectionHaptic();
    setHour24((prev) => ((prev + delta) % 24 + 24) % 24);
  };

  const adjustMinute = (delta: number) => {
    triggerSelectionHaptic();
    setMinute((prev) => ((prev + delta) % 60 + 60) % 60);
  };

  const setPeriod = (pm: boolean) => {
    triggerSelectionHaptic();
    setHour24((prev) => {
      if (pm && prev < 12) return prev + 12;
      if (!pm && prev >= 12) return prev - 12;
      return prev;
    });
  };

  return (
    <Modal
      visible={visible}
      transparent
      animationType="fade"
      statusBarTranslucent
      onRequestClose={onClose}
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
          style={{
            width: '100%',
            maxWidth: 380,
            backgroundColor: tokens.surface,
            borderRadius: 22,
            borderWidth: 1,
            borderColor: tokens.surfaceBorder,
            padding: 18,
            gap: 16,
            shadowColor: '#000',
            shadowOffset: { width: 0, height: 12 },
            shadowOpacity: 0.24,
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
              gap: 10,
            }}
          >
            <View style={{ flexDirection: 'row', alignItems: 'center', gap: 10, flex: 1 }}>
              <View
                style={{
                  width: 36,
                  height: 36,
                  borderRadius: 11,
                  backgroundColor: tokens.accentSoft,
                  borderWidth: 1,
                  borderColor: tokens.accentBorder,
                  alignItems: 'center',
                  justifyContent: 'center',
                }}
              >
                <Clock size={17} color={tokens.accentText} strokeWidth={2.2} />
              </View>
              <View style={{ flex: 1 }}>
                <Text
                  style={{
                    fontFamily: fonts.displayBold,
                    fontSize: 15.5,
                    color: tokens.inkPrimary,
                  }}
                >
                  {title}
                </Text>
                {subtitle ? (
                  <Text
                    style={{
                      fontFamily: fonts.bodyRegular,
                      fontSize: 11.5,
                      color: tokens.inkMuted,
                      marginTop: 1,
                    }}
                  >
                    {subtitle}
                  </Text>
                ) : null}
              </View>
            </View>

            <Pressable
              onPress={onClose}
              hitSlop={8}
              accessibilityRole="button"
              accessibilityLabel="Close time picker"
              style={({ pressed }) => ({
                width: 30,
                height: 30,
                borderRadius: 15,
                backgroundColor: tokens.chipFill,
                alignItems: 'center',
                justifyContent: 'center',
                opacity: pressed ? 0.7 : 1,
              })}
            >
              <X size={15} color={tokens.inkMuted} />
            </Pressable>
          </View>

          {/* Digital Preview */}
          <View
            style={{
              backgroundColor: tokens.inputFill,
              borderRadius: 14,
              borderWidth: 1,
              borderColor: tokens.surfaceBorder,
              paddingVertical: 12,
              alignItems: 'center',
            }}
          >
            <Text
              style={{
                fontFamily: fonts.displayBold,
                fontSize: 28,
                color: tokens.accentText,
                letterSpacing: 0.5,
              }}
            >
              {formatHHMM12h(currentHHMM)}
            </Text>
          </View>

          {/* Hour / Minute / AM-PM Controls */}
          <View
            style={{
              flexDirection: 'row',
              alignItems: 'center',
              justifyContent: 'space-between',
              gap: 10,
            }}
          >
            {/* Hour Stepper */}
            <View style={{ flex: 1, alignItems: 'center', gap: 6 }}>
              <Text
                style={{
                  fontFamily: fonts.bodyBold,
                  fontSize: 11,
                  color: tokens.inkMuted,
                }}
              >
                Hour
              </Text>
              <View
                style={{
                  flexDirection: 'row',
                  alignItems: 'center',
                  gap: 6,
                }}
              >
                <Pressable
                  onPress={() => adjustHour(-1)}
                  accessibilityRole="button"
                  accessibilityLabel="Decrease hour"
                  style={({ pressed }) => ({
                    width: 34,
                    height: 34,
                    borderRadius: 10,
                    backgroundColor: tokens.chipFill,
                    borderWidth: 1,
                    borderColor: tokens.chipBorder,
                    alignItems: 'center',
                    justifyContent: 'center',
                    opacity: pressed ? 0.75 : 1,
                  })}
                >
                  <Minus size={14} color={tokens.inkPrimary} />
                </Pressable>
                <Text
                  style={{
                    minWidth: 28,
                    textAlign: 'center',
                    fontFamily: fonts.displayBold,
                    fontSize: 16,
                    color: tokens.inkPrimary,
                  }}
                >
                  {String(hour12).padStart(2, '0')}
                </Text>
                <Pressable
                  onPress={() => adjustHour(1)}
                  accessibilityRole="button"
                  accessibilityLabel="Increase hour"
                  style={({ pressed }) => ({
                    width: 34,
                    height: 34,
                    borderRadius: 10,
                    backgroundColor: tokens.chipFill,
                    borderWidth: 1,
                    borderColor: tokens.chipBorder,
                    alignItems: 'center',
                    justifyContent: 'center',
                    opacity: pressed ? 0.75 : 1,
                  })}
                >
                  <Plus size={14} color={tokens.inkPrimary} />
                </Pressable>
              </View>
            </View>

            {/* Minute Stepper (5 min) */}
            <View style={{ flex: 1, alignItems: 'center', gap: 6 }}>
              <Text
                style={{
                  fontFamily: fonts.bodyBold,
                  fontSize: 11,
                  color: tokens.inkMuted,
                }}
              >
                Minute
              </Text>
              <View
                style={{
                  flexDirection: 'row',
                  alignItems: 'center',
                  gap: 6,
                }}
              >
                <Pressable
                  onPress={() => adjustMinute(-5)}
                  accessibilityRole="button"
                  accessibilityLabel="Decrease minutes by 5"
                  style={({ pressed }) => ({
                    width: 34,
                    height: 34,
                    borderRadius: 10,
                    backgroundColor: tokens.chipFill,
                    borderWidth: 1,
                    borderColor: tokens.chipBorder,
                    alignItems: 'center',
                    justifyContent: 'center',
                    opacity: pressed ? 0.75 : 1,
                  })}
                >
                  <Minus size={14} color={tokens.inkPrimary} />
                </Pressable>
                <Text
                  style={{
                    minWidth: 28,
                    textAlign: 'center',
                    fontFamily: fonts.displayBold,
                    fontSize: 16,
                    color: tokens.inkPrimary,
                  }}
                >
                  {String(minute).padStart(2, '0')}
                </Text>
                <Pressable
                  onPress={() => adjustMinute(5)}
                  accessibilityRole="button"
                  accessibilityLabel="Increase minutes by 5"
                  style={({ pressed }) => ({
                    width: 34,
                    height: 34,
                    borderRadius: 10,
                    backgroundColor: tokens.chipFill,
                    borderWidth: 1,
                    borderColor: tokens.chipBorder,
                    alignItems: 'center',
                    justifyContent: 'center',
                    opacity: pressed ? 0.75 : 1,
                  })}
                >
                  <Plus size={14} color={tokens.inkPrimary} />
                </Pressable>
              </View>
            </View>

            {/* AM / PM Toggle */}
            <View style={{ alignItems: 'center', gap: 6 }}>
              <Text
                style={{
                  fontFamily: fonts.bodyBold,
                  fontSize: 11,
                  color: tokens.inkMuted,
                }}
              >
                Period
              </Text>
              <View style={{ flexDirection: 'row', gap: 4 }}>
                <Pressable
                  onPress={() => setPeriod(false)}
                  accessibilityRole="button"
                  accessibilityLabel="Set AM"
                  style={{
                    paddingHorizontal: 10,
                    paddingVertical: 8,
                    borderRadius: 9,
                    backgroundColor: !isPm ? tokens.accent : tokens.chipFill,
                    borderWidth: 1,
                    borderColor: !isPm ? tokens.accent : tokens.chipBorder,
                  }}
                >
                  <Text
                    style={{
                      fontFamily: fonts.bodyBold,
                      fontSize: 11.5,
                      color: !isPm ? tokens.accentInk : tokens.inkSecondary,
                    }}
                  >
                    AM
                  </Text>
                </Pressable>
                <Pressable
                  onPress={() => setPeriod(true)}
                  accessibilityRole="button"
                  accessibilityLabel="Set PM"
                  style={{
                    paddingHorizontal: 10,
                    paddingVertical: 8,
                    borderRadius: 9,
                    backgroundColor: isPm ? tokens.accent : tokens.chipFill,
                    borderWidth: 1,
                    borderColor: isPm ? tokens.accent : tokens.chipBorder,
                  }}
                >
                  <Text
                    style={{
                      fontFamily: fonts.bodyBold,
                      fontSize: 11.5,
                      color: isPm ? tokens.accentInk : tokens.inkSecondary,
                    }}
                  >
                    PM
                  </Text>
                </Pressable>
              </View>
            </View>
          </View>

          {/* Optional Quick Presets */}
          {presets.length > 0 ? (
            <View style={{ flexDirection: 'row', flexWrap: 'wrap', gap: 6 }}>
              {presets.map((preset) => {
                const active = currentHHMM === preset.hhmm;
                return (
                  <Pressable
                    key={preset.hhmm}
                    onPress={() => {
                      triggerSelectionHaptic();
                      const parsed = parseToParts(preset.hhmm);
                      setHour24(parsed.hour24);
                      setMinute(parsed.minute);
                    }}
                    accessibilityRole="button"
                    style={{
                      paddingHorizontal: 10,
                      paddingVertical: 5,
                      borderRadius: 999,
                      backgroundColor: active ? tokens.accentSoft : tokens.chipFill,
                      borderWidth: 1,
                      borderColor: active ? tokens.accentBorder : tokens.chipBorder,
                    }}
                  >
                    <Text
                      style={{
                        fontFamily: active ? fonts.bodyBold : fonts.bodyMedium,
                        fontSize: 11,
                        color: active ? tokens.accentText : tokens.inkSecondary,
                      }}
                    >
                      {preset.label}
                    </Text>
                  </Pressable>
                );
              })}
            </View>
          ) : null}

          {/* Action Row */}
          <View style={{ flexDirection: 'row', gap: 8 }}>
            <Pressable
              onPress={onClose}
              accessibilityRole="button"
              style={({ pressed }) => ({
                flex: 1,
                height: 44,
                borderRadius: 12,
                backgroundColor: tokens.chipFill,
                borderWidth: 1,
                borderColor: tokens.chipBorder,
                alignItems: 'center',
                justifyContent: 'center',
                opacity: pressed ? 0.78 : 1,
              })}
            >
              <Text
                style={{
                  fontFamily: fonts.bodyBold,
                  fontSize: 13,
                  color: tokens.inkPrimary,
                }}
              >
                Cancel
              </Text>
            </Pressable>
            <Pressable
              onPress={() => {
                triggerSelectionHaptic();
                onSave(currentHHMM);
              }}
              accessibilityRole="button"
              style={({ pressed }) => ({
                flex: 1.4,
                height: 44,
                borderRadius: 12,
                backgroundColor: tokens.accent,
                alignItems: 'center',
                justifyContent: 'center',
                opacity: pressed ? 0.85 : 1,
              })}
            >
              <Text
                style={{
                  fontFamily: fonts.bodyBold,
                  fontSize: 13,
                  color: tokens.accentInk,
                }}
              >
                Save Time
              </Text>
            </Pressable>
          </View>
        </View>
      </View>
    </Modal>
  );
}
