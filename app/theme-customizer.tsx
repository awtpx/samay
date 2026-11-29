import React, { useEffect, useMemo, useRef, useState } from 'react';
import {
  KeyboardAvoidingView,
  PanResponder,
  Platform,
  Pressable,
  ScrollView,
  Text,
  TextInput,
  View,
} from 'react-native';
import { SafeAreaView } from 'react-native-safe-area-context';
import { router, useLocalSearchParams } from 'expo-router';
import Svg, { Defs, LinearGradient, Rect, Stop } from 'react-native-svg';
import {
  ArrowLeft,
  Check,
  ChevronRight,
  Moon,
  Palette,
  RotateCcw,
  Sparkles,
  Sun,
} from 'lucide-react-native';
import { SamayLogo } from '@/components/SamayLogo';
import { useApp } from '@/context/AppContext';
import {
  buildThemeTokens,
  contrastRatio,
  getContrastingTextColor,
  hexToHsv,
  hsvToHex,
  normalizeHexColor,
  ThemeMode,
  themes,
} from '@/theme/tokens';
import { triggerSelectionHaptic } from '@/utils/haptics';
import { safeGoBack } from '@/utils/navigation';

type ColorTarget = 'primary' | 'background';

const PRIMARY_PRESETS = [
  { label: 'Vercel Blue', hex: '#0070F3' },
  { label: 'Navy Blue', hex: '#0C2F7B' },
  { label: 'Emerald', hex: '#16E83D' },
  { label: 'Volt Lime', hex: '#BDF226' },
  { label: 'Cobalt', hex: '#1A73E8' },
  { label: 'Violet', hex: '#8B5CF6' },
  { label: 'Crimson', hex: '#F43F5E' },
  { label: 'Amber', hex: '#F59E0B' },
  { label: 'Cyan', hex: '#06B6D4' },
];

const DARK_BG_PRESETS = [
  { label: 'Void Black', hex: '#000000' },
  { label: 'Midnight Blue', hex: '#0B1120' },
  { label: 'Obsidian', hex: '#0A0A0C' },
  { label: 'Charcoal', hex: '#14171A' },
  { label: 'Forest', hex: '#08110C' },
  { label: 'Plum Dark', hex: '#130D1A' },
];

const LIGHT_BG_PRESETS = [
  { label: 'Geist Gray', hex: '#FAFAFA' },
  { label: 'Cloud', hex: '#F8F9FC' },
  { label: 'Pure White', hex: '#FFFFFF' },
  { label: 'Warm Cream', hex: '#FAF7F2' },
  { label: 'Soft Mint', hex: '#F1F8F4' },
  { label: 'Ice Blue', hex: '#F0F6FF' },
  { label: 'Lavender', hex: '#F6F3FF' },
];

interface VisualColorPickerProps {
  hexColor: string;
  onChangeHex: (nextHex: string) => void;
  onDragStateChange: (dragging: boolean) => void;
  borderColor: string;
}

function VisualColorPicker({
  hexColor,
  onChangeHex,
  onDragStateChange,
  borderColor,
}: VisualColorPickerProps) {
  const [hsv, setHsv] = useState(() => hexToHsv(hexColor));
  const lastEmittedRef = useRef(hexColor);

  useEffect(() => {
    const normalized = normalizeHexColor(hexColor);
    if (normalized && normalized !== lastEmittedRef.current) {
      setHsv(hexToHsv(normalized));
      lastEmittedRef.current = normalized;
    }
  }, [hexColor]);

  const hsvRef = useRef(hsv);
  hsvRef.current = hsv;

  const onChangeRef = useRef(onChangeHex);
  onChangeRef.current = onChangeHex;
  const onDragRef = useRef(onDragStateChange);
  onDragRef.current = onDragStateChange;

  const svBoxSizeRef = useRef({ width: 280, height: 156 });
  const hueBarWidthRef = useRef(280);

  const applySvFromTouch = (x: number, y: number) => {
    const { width, height } = svBoxSizeRef.current;
    if (width <= 0 || height <= 0) return;
    const clampedX = Math.max(0, Math.min(width, x));
    const clampedY = Math.max(0, Math.min(height, y));
    const nextS = clampedX / width;
    const nextV = 1 - clampedY / height;
    const nextHsv = { h: hsvRef.current.h, s: nextS, v: nextV };
    hsvRef.current = nextHsv;
    setHsv(nextHsv);
    const nextHex = hsvToHex(nextHsv.h, nextHsv.s, nextHsv.v);
    lastEmittedRef.current = nextHex;
    onChangeRef.current(nextHex);
  };

  const applyHueFromTouch = (x: number) => {
    const width = hueBarWidthRef.current;
    if (width <= 0) return;
    const clampedX = Math.max(0, Math.min(width, x));
    const nextH = (clampedX / width) * 360;
    const nextHsv = { h: nextH, s: hsvRef.current.s, v: hsvRef.current.v };
    hsvRef.current = nextHsv;
    setHsv(nextHsv);
    const nextHex = hsvToHex(nextHsv.h, nextHsv.s, nextHsv.v);
    lastEmittedRef.current = nextHex;
    onChangeRef.current(nextHex);
  };

  const svPanResponder = useRef(
    PanResponder.create({
      onStartShouldSetPanResponder: () => true,
      onMoveShouldSetPanResponder: () => true,
      onPanResponderTerminationRequest: () => false,
      onPanResponderGrant: (evt) => {
        onDragRef.current(true);
        applySvFromTouch(evt.nativeEvent.locationX, evt.nativeEvent.locationY);
      },
      onPanResponderMove: (evt) => {
        applySvFromTouch(evt.nativeEvent.locationX, evt.nativeEvent.locationY);
      },
      onPanResponderRelease: () => {
        onDragRef.current(false);
      },
      onPanResponderTerminate: () => {
        onDragRef.current(false);
      },
    })
  ).current;

  const huePanResponder = useRef(
    PanResponder.create({
      onStartShouldSetPanResponder: () => true,
      onMoveShouldSetPanResponder: () => true,
      onPanResponderTerminationRequest: () => false,
      onPanResponderGrant: (evt) => {
        onDragRef.current(true);
        applyHueFromTouch(evt.nativeEvent.locationX);
      },
      onPanResponderMove: (evt) => {
        applyHueFromTouch(evt.nativeEvent.locationX);
      },
      onPanResponderRelease: () => {
        onDragRef.current(false);
      },
      onPanResponderTerminate: () => {
        onDragRef.current(false);
      },
    })
  ).current;

  const pureHueHex = hsvToHex(hsv.h, 1, 1);
  const thumbLeftPct = `${Math.round(hsv.s * 1000) / 10}%` as const;
  const thumbTopPct = `${Math.round((1 - hsv.v) * 1000) / 10}%` as const;
  const hueLeftPct = `${Math.round((hsv.h / 360) * 1000) / 10}%` as const;

  return (
    <View style={{ gap: 12 }}>
      {/* 2D Saturation × Brightness Color Plane */}
      <View
        onLayout={(e) => {
          svBoxSizeRef.current = {
            width: e.nativeEvent.layout.width,
            height: e.nativeEvent.layout.height,
          };
        }}
        {...svPanResponder.panHandlers}
        style={{
          height: 164,
          borderRadius: 14,
          overflow: 'hidden',
          borderWidth: 1,
          borderColor,
          position: 'relative',
          backgroundColor: pureHueHex,
        }}
      >
        <View pointerEvents="none" style={{ width: '100%', height: '100%' }}>
          <Svg width="100%" height="100%" preserveAspectRatio="none">
            <Defs>
              <LinearGradient id="satGrad" x1="0%" y1="0%" x2="100%" y2="0%">
                <Stop offset="0%" stopColor="#FFFFFF" stopOpacity="1" />
                <Stop offset="100%" stopColor="#FFFFFF" stopOpacity="0" />
              </LinearGradient>
              <LinearGradient id="valGrad" x1="0%" y1="0%" x2="0%" y2="100%">
                <Stop offset="0%" stopColor="#000000" stopOpacity="0" />
                <Stop offset="100%" stopColor="#000000" stopOpacity="1" />
              </LinearGradient>
            </Defs>
            <Rect x="0" y="0" width="100%" height="100%" fill="url(#satGrad)" />
            <Rect x="0" y="0" width="100%" height="100%" fill="url(#valGrad)" />
          </Svg>
        </View>

        <View
          pointerEvents="none"
          style={{
            position: 'absolute',
            left: thumbLeftPct,
            top: thumbTopPct,
            width: 22,
            height: 22,
            marginLeft: -11,
            marginTop: -11,
            borderRadius: 11,
            borderWidth: 2.5,
            borderColor: '#FFFFFF',
            backgroundColor: hexColor,
            shadowColor: '#000',
            shadowOpacity: 0.45,
            shadowRadius: 4,
            shadowOffset: { width: 0, height: 2 },
            elevation: 4,
          }}
        />
      </View>

      {/* Rainbow Hue Slider */}
      <View
        onLayout={(e) => {
          hueBarWidthRef.current = e.nativeEvent.layout.width;
        }}
        {...huePanResponder.panHandlers}
        style={{
          height: 30,
          borderRadius: 15,
          overflow: 'hidden',
          borderWidth: 1,
          borderColor,
          justifyContent: 'center',
          position: 'relative',
        }}
      >
        <View pointerEvents="none" style={{ width: '100%', height: '100%' }}>
          <Svg width="100%" height="100%" preserveAspectRatio="none">
            <Defs>
              <LinearGradient id="hueGrad" x1="0%" y1="0%" x2="100%" y2="0%">
                <Stop offset="0%" stopColor="#FF0000" />
                <Stop offset="16.66%" stopColor="#FFFF00" />
                <Stop offset="33.33%" stopColor="#00FF00" />
                <Stop offset="50%" stopColor="#00FFFF" />
                <Stop offset="66.66%" stopColor="#0000FF" />
                <Stop offset="83.33%" stopColor="#FF00FF" />
                <Stop offset="100%" stopColor="#FF0000" />
              </LinearGradient>
            </Defs>
            <Rect x="0" y="0" width="100%" height="100%" fill="url(#hueGrad)" />
          </Svg>
        </View>

        <View
          pointerEvents="none"
          style={{
            position: 'absolute',
            left: hueLeftPct,
            width: 22,
            height: 22,
            marginLeft: -11,
            borderRadius: 11,
            borderWidth: 2.5,
            borderColor: '#FFFFFF',
            backgroundColor: pureHueHex,
            shadowColor: '#000',
            shadowOpacity: 0.4,
            shadowRadius: 3,
            shadowOffset: { width: 0, height: 1 },
            elevation: 4,
          }}
        />
      </View>
    </View>
  );
}

export default function ThemeCustomizerScreen() {
  const { mode: modeParam } = useLocalSearchParams<{ mode?: string }>();
  const {
    tokens,
    fonts,
    customThemes,
    saveCustomTheme,
    resetCustomTheme,
    showErrorPopup,
  } = useApp();

  const initialMode: ThemeMode | null =
    modeParam === 'light' || modeParam === 'dark' ? modeParam : null;

  const [selectedMode, setSelectedMode] = useState<ThemeMode | null>(
    initialMode
  );
  const [target, setTarget] = useState<ColorTarget>('primary');
  const [primaryHex, setPrimaryHex] = useState('#3291FF');
  const [backgroundHex, setBackgroundHex] = useState('#000000');
  const [hexDraft, setHexDraft] = useState('#3291FF');
  const [isDraggingColor, setIsDraggingColor] = useState(false);
  const [saving, setSaving] = useState(false);

  const loadModeIntoEditor = (modeToEdit: ThemeMode) => {
    const saved = customThemes[modeToEdit];
    const base = themes[modeToEdit];
    const nextPrimary = normalizeHexColor(saved?.primary ?? '') ?? base.accent;
    const nextBg = normalizeHexColor(saved?.background ?? '') ?? base.canvas;
    setPrimaryHex(nextPrimary);
    setBackgroundHex(nextBg);
    setHexDraft(target === 'primary' ? nextPrimary : nextBg);
    setSelectedMode(modeToEdit);
  };

  useEffect(() => {
    if (modeParam === 'light' || modeParam === 'dark') {
      loadModeIntoEditor(modeParam);
    }
    // Only run on explicit route param arrival
    // eslint-disable-next-line react-hooks/exhaustive-deps
  }, [modeParam]);

  const activeHex = target === 'primary' ? primaryHex : backgroundHex;

  const handleSelectTarget = (nextTarget: ColorTarget) => {
    triggerSelectionHaptic();
    setTarget(nextTarget);
    setHexDraft(nextTarget === 'primary' ? primaryHex : backgroundHex);
  };

  const handleVisualColorChange = (nextHex: string) => {
    if (target === 'primary') {
      setPrimaryHex(nextHex);
    } else {
      setBackgroundHex(nextHex);
    }
    setHexDraft(nextHex);
  };

  const handleHexInputChange = (raw: string) => {
    const sanitized = raw.replace(/[^#0-9a-fA-F]/g, '').slice(0, 7);
    const formatted =
      sanitized.length === 0
        ? '#'
        : sanitized.startsWith('#')
          ? sanitized.toUpperCase()
          : `#${sanitized.toUpperCase()}`;
    setHexDraft(formatted);

    const valid = normalizeHexColor(formatted);
    if (valid) {
      if (target === 'primary') {
        setPrimaryHex(valid);
      } else {
        setBackgroundHex(valid);
      }
    }
  };

  const previewTokens = useMemo(() => {
    const modeForPreview = selectedMode ?? 'dark';
    return buildThemeTokens(modeForPreview, {
      primary: primaryHex,
      background: backgroundHex,
    });
  }, [backgroundHex, primaryHex, selectedMode]);

  const previewIsCustom = Boolean(
    selectedMode &&
      (primaryHex !== themes[selectedMode].accent ||
        backgroundHex !== themes[selectedMode].canvas),
  );

  const handleSave = async () => {
    if (!selectedMode || saving) return;
    const validPrimary = normalizeHexColor(primaryHex);
    const validBg = normalizeHexColor(backgroundHex);
    if (!validPrimary || !validBg) {
      showErrorPopup(
        'Invalid Color Code',
        'Enter valid 6-digit hex color codes (for example #16E83D).'
      );
      return;
    }
    setSaving(true);
    try {
      await saveCustomTheme(selectedMode, {
        primary: validPrimary,
        background: validBg,
      });
      router.replace('/(tabs)/profile');
    } finally {
      setSaving(false);
    }
  };

  const handleReset = async () => {
    if (!selectedMode || saving) return;
    triggerSelectionHaptic();
    const base = themes[selectedMode];
    setPrimaryHex(base.accent);
    setBackgroundHex(base.canvas);
    setHexDraft(target === 'primary' ? base.accent : base.canvas);
    await resetCustomTheme(selectedMode);
  };

  const lightSummaryTokens = useMemo(
    () => buildThemeTokens('light', customThemes.light),
    [customThemes.light]
  );
  const darkSummaryTokens = useMemo(
    () => buildThemeTokens('dark', customThemes.dark),
    [customThemes.dark]
  );

  const activePresets =
    target === 'primary'
      ? PRIMARY_PRESETS
      : selectedMode === 'light'
        ? LIGHT_BG_PRESETS
        : DARK_BG_PRESETS;

  const isHexDraftValid = Boolean(normalizeHexColor(hexDraft));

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
          onPress={() => {
            triggerSelectionHaptic();
            if (selectedMode && !initialMode) {
              setSelectedMode(null);
            } else {
              safeGoBack('/(tabs)/profile');
            }
          }}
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
            {selectedMode && !initialMode ? 'Themes' : 'Profile'}
          </Text>
        </Pressable>

        <Text
          numberOfLines={1}
          style={{
            flex: 1,
            textAlign: 'center',
            fontFamily: fonts.displayBold,
            fontSize: 15.5,
            color: tokens.inkPrimary,
          }}
        >
          {selectedMode
            ? `Edit ${selectedMode === 'dark' ? 'Dark' : 'Light'} Theme`
            : 'Theme & Colors'}
        </Text>

        {selectedMode ? (
          <Pressable
            onPress={() => {
              triggerSelectionHaptic();
              loadModeIntoEditor(selectedMode === 'dark' ? 'light' : 'dark');
            }}
            style={({ pressed }) => ({
              width: 36,
              height: 36,
              borderRadius: 18,
              backgroundColor: tokens.chipFill,
              borderWidth: 1,
              borderColor: tokens.chipBorder,
              alignItems: 'center',
              justifyContent: 'center',
              opacity: pressed ? 0.8 : 1,
            })}
          >
            {selectedMode === 'dark' ? (
              <Sun size={16} color={tokens.accentText} />
            ) : (
              <Moon size={16} color={tokens.inkPrimary} />
            )}
          </Pressable>
        ) : (
          <View style={{ width: 36 }} />
        )}
      </View>

      <KeyboardAvoidingView
        style={{ flex: 1 }}
        behavior={Platform.OS === 'ios' ? 'padding' : undefined}
      >
        <ScrollView
          scrollEnabled={!isDraggingColor}
          keyboardShouldPersistTaps="handled"
          showsVerticalScrollIndicator={false}
          contentContainerStyle={{
            padding: 16,
            paddingBottom: 36,
            gap: 16,
          }}
        >
          {!selectedMode ? (
            <>
              <Text
                style={{
                  fontFamily: fonts.displayBold,
                  fontSize: 18,
                  color: tokens.inkPrimary,
                }}
              >
                Select Theme
              </Text>

              {(
                [
                  {
                    mode: 'light' as ThemeMode,
                    title: 'Light Theme',
                    preview: lightSummaryTokens,
                    isCustom: Boolean(
                      customThemes.light?.primary || customThemes.light?.background
                    ),
                    Icon: Sun,
                  },
                  {
                    mode: 'dark' as ThemeMode,
                    title: 'Dark Theme',
                    preview: darkSummaryTokens,
                    isCustom: Boolean(
                      customThemes.dark?.primary || customThemes.dark?.background
                    ),
                    Icon: Moon,
                  },
                ] as const
              ).map(({ mode: itemMode, title, preview, isCustom, Icon }) => (
                <Pressable
                  key={itemMode}
                  onPress={() => {
                    triggerSelectionHaptic();
                    loadModeIntoEditor(itemMode);
                  }}
                  style={({ pressed }) => ({
                    backgroundColor: tokens.surface,
                    borderRadius: 20,
                    borderWidth: 1,
                    borderColor: tokens.surfaceBorder,
                    padding: 16,
                    gap: 14,
                    opacity: pressed ? 0.9 : 1,
                  })}
                >
                  <View
                    style={{
                      flexDirection: 'row',
                      alignItems: 'center',
                      justifyContent: 'space-between',
                      gap: 12,
                    }}
                  >
                    <View
                      style={{
                        flexDirection: 'row',
                        alignItems: 'center',
                        gap: 12,
                        flex: 1,
                      }}
                    >
                      <View
                        style={{
                          width: 44,
                          height: 44,
                          borderRadius: 14,
                          backgroundColor: preview.canvas,
                          borderWidth: 1.5,
                          borderColor: preview.accentText,
                          alignItems: 'center',
                          justifyContent: 'center',
                        }}
                      >
                        <Icon size={20} color={preview.accentText} />
                      </View>
                      <View
                        style={{
                          flex: 1,
                          flexDirection: 'row',
                          alignItems: 'center',
                          gap: 8,
                        }}
                      >
                        <Text
                          style={{
                            fontFamily: fonts.bodyBold,
                            fontSize: 15,
                            color: tokens.inkPrimary,
                          }}
                        >
                          {title}
                        </Text>
                        {isCustom && (
                          <View
                            style={{
                              paddingHorizontal: 8,
                              paddingVertical: 2,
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
                              Custom
                            </Text>
                          </View>
                        )}
                      </View>
                    </View>
                    <ChevronRight size={19} color={tokens.inkMuted} />
                  </View>

                  {/* Mini Theme Swatch Bar */}
                  <View
                    style={{
                      backgroundColor: preview.canvas,
                      borderRadius: 14,
                      borderWidth: 1,
                      borderColor: preview.surfaceBorder,
                      padding: 12,
                      flexDirection: 'row',
                      alignItems: 'center',
                      justifyContent: 'space-between',
                      gap: 10,
                    }}
                  >
                    <View style={{ flexDirection: 'row', alignItems: 'center', gap: 10 }}>
                      <SamayLogo
                        size={32}
                        overrideTokens={preview}
                        overrideMode={itemMode}
                        hasCustomColor={isCustom}
                      />
                      <View>
                        <Text
                          style={{
                            fontFamily: fonts.bodyBold,
                            fontSize: 11,
                            color: preview.inkPrimary,
                          }}
                        >
                          Primary {preview.accent}
                        </Text>
                        <Text
                          style={{
                            fontFamily: fonts.bodyRegular,
                            fontSize: 10,
                            color: preview.inkMuted,
                          }}
                        >
                          Bg {preview.canvas}
                        </Text>
                      </View>
                    </View>

                    <View
                      style={{
                        backgroundColor: preview.accent,
                        paddingHorizontal: 11,
                        paddingVertical: 6,
                        borderRadius: 999,
                      }}
                    >
                      <Text
                        style={{
                          fontFamily: fonts.bodyBold,
                          fontSize: 10,
                          color: preview.accentInk,
                        }}
                      >
                        Edit
                      </Text>
                    </View>
                  </View>
                </Pressable>
              ))}
            </>
          ) : (
            <>
              {/* Live Interactive App Preview */}
              <View
                style={{
                  backgroundColor: previewTokens.canvas,
                  borderRadius: 22,
                  borderWidth: 1.5,
                  borderColor: previewTokens.surfaceBorder,
                  padding: 14,
                  gap: 11,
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
                    <SamayLogo
                      size={28}
                      overrideTokens={previewTokens}
                      overrideMode={selectedMode ?? 'dark'}
                      hasCustomColor={previewIsCustom}
                    />
                    <View
                      style={{
                        flexDirection: 'row',
                        alignItems: 'center',
                        gap: 6,
                        backgroundColor: previewTokens.accentSoft,
                        borderColor: previewTokens.accentBorder,
                        borderWidth: 1,
                        paddingHorizontal: 9,
                        paddingVertical: 4,
                        borderRadius: 999,
                      }}
                    >
                      <Sparkles size={11} color={previewTokens.accentText} />
                      <Text
                        style={{
                          fontFamily: fonts.bodyBold,
                          fontSize: 10,
                          color: previewTokens.accentText,
                        }}
                      >
                        LIVE PREVIEW
                      </Text>
                    </View>
                  </View>

                  <View
                    style={{
                      backgroundColor: previewTokens.accent,
                      paddingHorizontal: 10,
                      paddingVertical: 4,
                      borderRadius: 999,
                    }}
                  >
                    <Text
                      style={{
                        fontFamily: fonts.bodyBold,
                        fontSize: 10,
                        color: previewTokens.accentInk,
                      }}
                    >
                      Student
                    </Text>
                  </View>
                </View>

                {/* Preview Hero Banner */}
                <View
                  style={{
                    backgroundColor: previewTokens.heroBg,
                    borderColor: previewTokens.heroBorder,
                    borderWidth: 1,
                    borderRadius: 16,
                    padding: 12,
                    gap: 8,
                  }}
                >
                  <View
                    style={{
                      flexDirection: 'row',
                      alignItems: 'center',
                      justifyContent: 'space-between',
                    }}
                  >
                    <View
                      style={{
                        backgroundColor: previewTokens.heroChipBg,
                        paddingHorizontal: 8,
                        paddingVertical: 3,
                        borderRadius: 7,
                      }}
                    >
                      <Text
                        style={{
                          fontFamily: fonts.bodyBold,
                          fontSize: 10,
                          color: previewTokens.heroText,
                        }}
                      >
                        NEXT UP • MA231
                      </Text>
                    </View>
                    <Text
                      style={{
                        fontFamily: fonts.bodyBold,
                        fontSize: 10,
                        color: previewTokens.heroSubtext,
                      }}
                    >
                      Due Tomorrow
                    </Text>
                  </View>

                  <View
                    style={{
                      flexDirection: 'row',
                      alignItems: 'center',
                      justifyContent: 'space-between',
                      gap: 8,
                    }}
                  >
                    <Text
                      numberOfLines={1}
                      style={{
                        flex: 1,
                        fontFamily: fonts.bodyBold,
                        fontSize: 14,
                        color: previewTokens.heroText,
                      }}
                    >
                      Sample Deadline Card
                    </Text>
                    {(() => {
                      const previewDoneBg =
                        contrastRatio(
                          previewTokens.heroBg,
                          previewTokens.accent
                        ) >= 2.2
                          ? previewTokens.accent
                          : previewTokens.heroText;
                      const previewDoneInk = getContrastingTextColor(previewDoneBg);
                      return (
                        <View
                          style={{
                            flexDirection: 'row',
                            alignItems: 'center',
                            gap: 4,
                            backgroundColor: previewDoneBg,
                            borderWidth: 1,
                            borderColor:
                              previewDoneInk === '#090D0A'
                                ? 'rgba(9, 13, 10, 0.14)'
                                : 'rgba(255, 255, 255, 0.18)',
                            paddingHorizontal: 10,
                            paddingVertical: 5,
                            borderRadius: 999,
                          }}
                        >
                          <Check
                            size={12}
                            color={previewDoneInk}
                            strokeWidth={2.7}
                          />
                          <Text
                            style={{
                              fontFamily: fonts.bodyBold,
                              fontSize: 10,
                              color: previewDoneInk,
                            }}
                          >
                            Done
                          </Text>
                        </View>
                      );
                    })()}
                  </View>
                </View>

                {/* Preview Surface Task Card & Primary CTA */}
                <View
                  style={{
                    backgroundColor: previewTokens.surface,
                    borderRadius: 14,
                    borderWidth: 1,
                    borderColor: previewTokens.surfaceBorder,
                    padding: 11,
                    flexDirection: 'row',
                    alignItems: 'center',
                    justifyContent: 'space-between',
                    gap: 10,
                  }}
                >
                  <View style={{ flexDirection: 'row', alignItems: 'center', gap: 10, flex: 1 }}>
                    <View
                      style={{
                        width: 20,
                        height: 20,
                        borderRadius: 6,
                        backgroundColor: previewTokens.accent,
                        alignItems: 'center',
                        justifyContent: 'center',
                      }}
                    >
                      <Check size={12} color={previewTokens.accentInk} strokeWidth={3} />
                    </View>
                    <Text
                      numberOfLines={1}
                      style={{
                        flex: 1,
                        fontFamily: fonts.bodyBold,
                        fontSize: 12,
                        color: previewTokens.inkPrimary,
                      }}
                    >
                      Sample Task Card
                    </Text>
                  </View>

                  <View
                    style={{
                      backgroundColor: previewTokens.accent,
                      paddingHorizontal: 12,
                      paddingVertical: 6,
                      borderRadius: 999,
                    }}
                  >
                    <Text
                      style={{
                        fontFamily: fonts.bodyBold,
                        fontSize: 10.5,
                        color: previewTokens.accentInk,
                      }}
                    >
                      Action
                    </Text>
                  </View>
                </View>
              </View>

              {/* Target Color Selector Tabs (Primary vs Background) */}
              <View style={{ flexDirection: 'row', gap: 10 }}>
                {(
                  [
                    {
                      id: 'primary' as ColorTarget,
                      label: 'Primary Color',
                      hex: primaryHex,
                    },
                    {
                      id: 'background' as ColorTarget,
                      label: 'Background',
                      hex: backgroundHex,
                    },
                  ] as const
                ).map((item) => {
                  const isActive = target === item.id;
                  return (
                    <Pressable
                      key={item.id}
                      onPress={() => handleSelectTarget(item.id)}
                      style={({ pressed }) => ({
                        flex: 1,
                        backgroundColor: isActive
                          ? tokens.accentSoft
                          : tokens.surface,
                        borderRadius: 14,
                        borderWidth: 1.5,
                        borderColor: isActive
                          ? tokens.accent
                          : tokens.surfaceBorder,
                        paddingHorizontal: 12,
                        paddingVertical: 10,
                        flexDirection: 'row',
                        alignItems: 'center',
                        gap: 10,
                        opacity: pressed ? 0.85 : 1,
                      })}
                    >
                      <View
                        style={{
                          width: 26,
                          height: 26,
                          borderRadius: 8,
                          backgroundColor: item.hex,
                          borderWidth: 1.5,
                          borderColor: tokens.surfaceBorder,
                        }}
                      />
                      <View style={{ flex: 1 }}>
                        <Text
                          numberOfLines={1}
                          style={{
                            fontFamily: fonts.bodyBold,
                            fontSize: 11.5,
                            color: tokens.inkPrimary,
                          }}
                        >
                          {item.label}
                        </Text>
                        <Text
                          numberOfLines={1}
                          style={{
                            fontFamily: fonts.bodyMedium,
                            fontSize: 10,
                            color: isActive ? tokens.accentText : tokens.inkMuted,
                          }}
                        >
                          {item.hex}
                        </Text>
                      </View>
                    </Pressable>
                  );
                })}
              </View>

              {/* Color Picker + Hex Code Input + Quick Swatches */}
              <View
                style={{
                  backgroundColor: tokens.surface,
                  borderRadius: 20,
                  borderWidth: 1,
                  borderColor: tokens.surfaceBorder,
                  padding: 16,
                  gap: 14,
                }}
              >
                <View style={{ flexDirection: 'row', alignItems: 'center', gap: 8 }}>
                  <Palette size={16} color={tokens.accentText} />
                  <Text
                    style={{
                      fontFamily: fonts.bodyBold,
                      fontSize: 14,
                      color: tokens.inkPrimary,
                    }}
                  >
                    {target === 'primary' ? 'Primary Color' : 'Background Color'}
                  </Text>
                </View>

                <VisualColorPicker
                  hexColor={activeHex}
                  onChangeHex={handleVisualColorChange}
                  onDragStateChange={setIsDraggingColor}
                  borderColor={tokens.surfaceBorder}
                />

                {/* Hex Code Input */}
                <View style={{ gap: 6 }}>
                  <Text
                    style={{
                      fontFamily: fonts.bodyBold,
                      fontSize: 11.5,
                      color: tokens.inkSecondary,
                    }}
                  >
                    Hex Color Code
                  </Text>
                  <View
                    style={{
                      flexDirection: 'row',
                      alignItems: 'center',
                      gap: 10,
                      backgroundColor: tokens.inputFill,
                      borderRadius: 12,
                      borderWidth: 1,
                      borderColor: isHexDraftValid
                        ? tokens.surfaceBorder
                        : tokens.status.urgent.text,
                      paddingHorizontal: 12,
                      height: 46,
                    }}
                  >
                    <View
                      style={{
                        width: 24,
                        height: 24,
                        borderRadius: 7,
                        backgroundColor: activeHex,
                        borderWidth: 1,
                        borderColor: tokens.surfaceBorder,
                      }}
                    />
                    <TextInput
                      value={hexDraft}
                      onChangeText={handleHexInputChange}
                      autoCapitalize="characters"
                      autoCorrect={false}
                      maxLength={7}
                      placeholder={themes[selectedMode].accent}
                      placeholderTextColor={tokens.inkMuted}
                      style={{
                        flex: 1,
                        fontFamily: fonts.bodyBold,
                        fontSize: 14,
                        color: tokens.inkPrimary,
                      }}
                    />
                    {!isHexDraftValid && (
                      <Text
                        style={{
                          fontFamily: fonts.bodyMedium,
                          fontSize: 10,
                          color: tokens.status.urgent.text,
                        }}
                      >
                        Use #RRGGBB
                      </Text>
                    )}
                  </View>
                </View>

                {/* Quick Color Presets */}
                <View style={{ gap: 8 }}>
                  <Text
                    style={{
                      fontFamily: fonts.bodyBold,
                      fontSize: 11.5,
                      color: tokens.inkSecondary,
                    }}
                  >
                    Quick Presets
                  </Text>
                  <View
                    style={{
                      flexDirection: 'row',
                      flexWrap: 'wrap',
                      gap: 8,
                    }}
                  >
                    {activePresets.map((preset) => {
                      const isSelected = activeHex === preset.hex;
                      return (
                        <Pressable
                          key={preset.hex}
                          onPress={() => {
                            triggerSelectionHaptic();
                            handleVisualColorChange(preset.hex);
                          }}
                          style={({ pressed }) => ({
                            flexDirection: 'row',
                            alignItems: 'center',
                            gap: 6,
                            paddingHorizontal: 10,
                            paddingVertical: 7,
                            borderRadius: 999,
                            backgroundColor: isSelected
                              ? tokens.accentSoft
                              : tokens.chipFill,
                            borderWidth: 1,
                            borderColor: isSelected
                              ? tokens.accent
                              : tokens.chipBorder,
                            opacity: pressed ? 0.8 : 1,
                          })}
                        >
                          <View
                            style={{
                              width: 14,
                              height: 14,
                              borderRadius: 7,
                              backgroundColor: preset.hex,
                              borderWidth: 1,
                              borderColor: tokens.surfaceBorder,
                            }}
                          />
                          <Text
                            style={{
                              fontFamily: fonts.bodyMedium,
                              fontSize: 11,
                              color: tokens.inkPrimary,
                            }}
                          >
                            {preset.label}
                          </Text>
                        </Pressable>
                      );
                    })}
                  </View>
                </View>
              </View>

              {/* Bottom Save & Reset Actions */}
              <View style={{ flexDirection: 'row', gap: 10 }}>
                <Pressable
                  disabled={saving}
                  onPress={() => {
                    void handleReset();
                  }}
                  style={({ pressed }) => ({
                    flex: 0.75,
                    minHeight: 48,
                    borderRadius: 14,
                    backgroundColor: tokens.chipFill,
                    borderWidth: 1,
                    borderColor: tokens.chipBorder,
                    flexDirection: 'row',
                    alignItems: 'center',
                    justifyContent: 'center',
                    gap: 6,
                    paddingHorizontal: 12,
                    opacity: saving || pressed ? 0.8 : 1,
                  })}
                >
                  <RotateCcw size={15} color={tokens.inkPrimary} />
                  <Text
                    style={{
                      fontFamily: fonts.bodyBold,
                      fontSize: 12.5,
                      color: tokens.inkPrimary,
                    }}
                  >
                    Reset
                  </Text>
                </Pressable>

                <Pressable
                  disabled={saving}
                  onPress={() => {
                    void handleSave();
                  }}
                  style={({ pressed }) => ({
                    flex: 1.5,
                    minHeight: 48,
                    borderRadius: 14,
                    backgroundColor: tokens.accent,
                    flexDirection: 'row',
                    alignItems: 'center',
                    justifyContent: 'center',
                    gap: 7,
                    paddingHorizontal: 16,
                    opacity: saving || pressed ? 0.85 : 1,
                  })}
                >
                  <Check size={17} color={tokens.accentInk} strokeWidth={2.5} />
                  <Text
                    style={{
                      fontFamily: fonts.bodyBold,
                      fontSize: 13.5,
                      color: tokens.accentInk,
                    }}
                  >
                    {saving ? 'Applying...' : 'Save & Apply'}
                  </Text>
                </Pressable>
              </View>
            </>
          )}
        </ScrollView>
      </KeyboardAvoidingView>
    </SafeAreaView>
  );
}
