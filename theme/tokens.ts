import { Platform } from 'react-native';

export type ThemeMode = 'light' | 'dark';

/**
 * Exact raw CSS variables imported from `root.css`.
 */
export const rootCssTokens = {
  color1: '#121317',
  color2: '#45474D',
  color3: '#FFFFFF',
  color4: '#3C4043',
  color5: '#202124',
  color6: '#000000',
  color7: '#2122260F',
  color8: '#5F6368',
  color9: '#0000000F',
  color10: '#0C2F7B',
  color11: '#6A6A71',
  color12: '#B7BFD917',
  color13: '#FFFFFF2E',
  color14: '#1213178F',
  color15: '#0000000B',
  color16: '#F8F9FC',
  color17: '#101010',
  color18: '#FFFFFFDB',
  color19: '#E6EAF0',
  color20: '#E6EAF00F',
  color21: '#00000014',
  color22: '#188038',
  color23: '#202024D9',
  color24: '#CDD4DC',
  color25: '#E1E6EC',
  color26: '#FFFFFFB8',
  color27: '#0000001F',
  color28: '#0000001A',
  color29: '#0C2F7B38',
  color30: '#12131738',
  color31: '#767676',
  color32: '#21222633',
  color33: '#FFFFFFD9',
  color34: '#FFFFFF1F',
  color35: '#B7BFD91A',
  color36: '#0000004D',
  color37: '#202124F5',
  color38: '#121214',
  color39: '#212226',
  color40: '#B7BFD933',
  color41: '#0C2F7B',
  color42: '#FFFFFFFA',
  color43: '#0C2F7B1A',
  color44: '#0C2F7B24',
  color45: '#F8F9FA',
  color46: '#12131714',
  color47: '#1213171F',
  color48: '#00000012',
  color49: '#EFF2F7',
} as const;

export interface SemanticStatusToken {
  text: string;
  bg: string;
  border: string;
}

export interface AppThemeTokens {
  mode: ThemeMode;
  canvas: string;
  surface: string;
  surfaceElevated: string;
  surfaceBorder: string;
  chipFill: string;
  chipBorder: string;
  inputFill: string;
  inkPrimary: string;
  inkBody: string;
  inkSecondary: string;
  inkMuted: string;
  accent: string;
  accentInk: string;
  accentText: string;
  accentSoft: string;
  accentBorder: string;
  heroBg: string;
  heroText: string;
  heroSubtext: string;
  heroBorder: string;
  heroChipBg: string;
  tabBarBg: string;
  tabBarBorder: string;
  overlayBackdrop: string;
  divider: string;
  status: {
    completed: SemanticStatusToken;
    dueSoon: SemanticStatusToken;
    urgent: SemanticStatusToken;
  };
}

export const lightTheme: AppThemeTokens = {
  mode: 'light',
  canvas: '#FAFAFA',
  surface: '#FFFFFF',
  surfaceElevated: '#F4F4F5',
  surfaceBorder: '#E4E4E7',
  chipFill: '#F4F4F5',
  chipBorder: '#E4E4E7',
  inputFill: '#F4F4F5',
  inkPrimary: '#0A0A0A',
  inkBody: '#27272A',
  inkSecondary: '#52525B',
  inkMuted: '#666666',
  accent: '#0070F3',
  accentInk: '#FFFFFF',
  accentText: '#0062D1',
  accentSoft: '#0070F31A',
  accentBorder: '#0070F33D',
  heroBg: '#0A0A0A',
  heroText: '#FFFFFF',
  heroSubtext: '#A1A1AA',
  heroBorder: '#27272A',
  heroChipBg: '#FFFFFF1A',
  tabBarBg: '#FAFAFAEB',
  tabBarBorder: '#E4E4E7',
  overlayBackdrop: '#0000004D',
  divider: '#00000014',
  status: {
    completed: {
      text: '#157A36',
      bg: '#157A3614',
      border: '#157A3633',
    },
    dueSoon: {
      text: '#A15206',
      bg: '#A1520614',
      border: '#A1520633',
    },
    urgent: {
      text: '#CE1E2D',
      bg: '#CE1E2D14',
      border: '#CE1E2D33',
    },
  },
};

export const darkTheme: AppThemeTokens = {
  mode: 'dark',
  canvas: '#000000',
  surface: '#0A0A0A',
  surfaceElevated: '#111111',
  surfaceBorder: '#262626',
  chipFill: '#141414',
  chipBorder: '#262626',
  inputFill: '#0A0A0A',
  inkPrimary: '#FAFAFA',
  inkBody: '#D4D4D8',
  inkSecondary: '#A1A1AA',
  inkMuted: '#888888',
  accent: '#3291FF',
  accentInk: '#000000',
  accentText: '#3291FF',
  accentSoft: '#3291FF24',
  accentBorder: '#3291FF52',
  heroBg: '#0A0A0A',
  heroText: '#FAFAFA',
  heroSubtext: '#A1A1AA',
  heroBorder: '#262626',
  heroChipBg: '#FFFFFF14',
  tabBarBg: '#0A0A0AEB',
  tabBarBorder: '#262626',
  overlayBackdrop: '#000000D9',
  divider: '#FFFFFF1A',
  status: {
    completed: {
      text: '#46E29B',
      bg: '#46E29B1F',
      border: '#46E29B47',
    },
    dueSoon: {
      text: '#F5A623',
      bg: '#F5A6231F',
      border: '#F5A62347',
    },
    urgent: {
      text: '#FF6166',
      bg: '#FF61661F',
      border: '#FF616647',
    },
  },
};

export const themes: Record<ThemeMode, AppThemeTokens> = {
  light: lightTheme,
  dark: darkTheme,
};

export type AppFontPresetId =
  | 'default'
  | 'dm_sans'
  | 'space_grotesk'
  | 'arial'
  | 'sf_pro'
  | 'sf_pro_display'
  | 'times_roman'
  | 'georgia';

export interface AppFontSet {
  displayMedium: string;
  displaySemiBold: string;
  displayBold: string;
  bodyRegular: string;
  bodyMedium: string;
  bodyBold: string;
  monoRegular: string;
  monoMedium: string;
}

const MONO_REGULAR =
  Platform.select({
    web: 'ui-monospace, SFMono-Regular, Menlo, Monaco, Consolas, monospace',
    ios: 'Menlo-Regular',
    android: 'monospace',
    default: 'monospace',
  }) ?? 'monospace';

const MONO_MEDIUM =
  Platform.select({
    web: 'ui-monospace, SFMono-Regular, Menlo, Monaco, Consolas, monospace',
    ios: 'Menlo-Bold',
    android: 'monospace',
    default: 'monospace',
  }) ?? 'monospace';

export const TABULAR_NUMS = {
  fontVariant: ['tabular-nums'] as const,
};

export interface FontPresetMeta {
  id: AppFontPresetId;
  label: string;
  subtitle: string;
  sampleText: string;
  fonts: AppFontSet;
}

export const FONT_PRESETS: FontPresetMeta[] = [
  {
    id: 'default',
    label: 'Samay Default',
    subtitle: 'Montserrat • Clean geometric default',
    sampleText: 'Deadlines, lectures, and notes stay crisp.',
    fonts: {
      displayMedium: 'Montserrat_500Medium',
      displaySemiBold: 'Montserrat_600SemiBold',
      displayBold: 'Montserrat_700Bold',
      bodyRegular: 'Montserrat_400Regular',
      bodyMedium: 'Montserrat_500Medium',
      bodyBold: 'Montserrat_600SemiBold',
      monoRegular: MONO_REGULAR,
      monoMedium: MONO_MEDIUM,
    },
  },
  {
    id: 'dm_sans',
    label: 'DM Sans',
    subtitle: 'Modern low-contrast academic sans',
    sampleText: 'Fast, legible cards with friendly geometry.',
    fonts: {
      displayMedium: 'DMSans_500Medium',
      displaySemiBold: 'DMSans_600SemiBold',
      displayBold: 'DMSans_700Bold',
      bodyRegular: 'DMSans_400Regular',
      bodyMedium: 'DMSans_500Medium',
      bodyBold: 'DMSans_600SemiBold',
      monoRegular: MONO_REGULAR,
      monoMedium: MONO_MEDIUM,
    },
  },
  {
    id: 'space_grotesk',
    label: 'Space Grotesk',
    subtitle: 'Sharp technical display sans',
    sampleText: 'Engineered headings with distinctive character.',
    fonts: {
      displayMedium: 'SpaceGrotesk_500Medium',
      displaySemiBold: 'SpaceGrotesk_600SemiBold',
      displayBold: 'SpaceGrotesk_700Bold',
      bodyRegular: 'SpaceGrotesk_400Regular',
      bodyMedium: 'SpaceGrotesk_500Medium',
      bodyBold: 'SpaceGrotesk_600SemiBold',
      monoRegular: MONO_REGULAR,
      monoMedium: MONO_MEDIUM,
    },
  },
  {
    id: 'arial',
    label: 'Arial',
    subtitle: 'Classic neutral sans-serif',
    sampleText: 'Familiar, high-clarity everyday workspace type.',
    fonts: {
      displayMedium:
        Platform.select({
          web: 'Arial, Helvetica, sans-serif',
          ios: 'Arial-BoldMT',
          android: 'sans-serif-medium',
          default: 'sans-serif',
        }) ?? 'sans-serif',
      displaySemiBold:
        Platform.select({
          web: 'Arial, Helvetica, sans-serif',
          ios: 'Arial-BoldMT',
          android: 'sans-serif-medium',
          default: 'sans-serif',
        }) ?? 'sans-serif',
      displayBold:
        Platform.select({
          web: 'Arial, Helvetica, sans-serif',
          ios: 'Arial-BoldMT',
          android: 'sans-serif-medium',
          default: 'sans-serif',
        }) ?? 'sans-serif',
      bodyRegular:
        Platform.select({
          web: 'Arial, Helvetica, sans-serif',
          ios: 'Arial',
          android: 'sans-serif',
          default: 'sans-serif',
        }) ?? 'sans-serif',
      bodyMedium:
        Platform.select({
          web: 'Arial, Helvetica, sans-serif',
          ios: 'Arial',
          android: 'sans-serif-medium',
          default: 'sans-serif',
        }) ?? 'sans-serif',
      bodyBold:
        Platform.select({
          web: 'Arial, Helvetica, sans-serif',
          ios: 'Arial-BoldMT',
          android: 'sans-serif-medium',
          default: 'sans-serif',
        }) ?? 'sans-serif',
      monoRegular: MONO_REGULAR,
      monoMedium: MONO_MEDIUM,
    },
  },
  {
    id: 'sf_pro',
    label: 'Apple SF Pro',
    subtitle: 'Crisp Apple system UI typography',
    sampleText: 'Refined system clarity for long reading sessions.',
    fonts: {
      displayMedium:
        Platform.select({
          web: '-apple-system, BlinkMacSystemFont, "SF Pro Text", "Helvetica Neue", sans-serif',
          ios: 'System',
          android: 'sans-serif-medium',
          default: 'sans-serif',
        }) ?? 'sans-serif',
      displaySemiBold:
        Platform.select({
          web: '-apple-system, BlinkMacSystemFont, "SF Pro Text", "Helvetica Neue", sans-serif',
          ios: 'System',
          android: 'sans-serif-medium',
          default: 'sans-serif',
        }) ?? 'sans-serif',
      displayBold:
        Platform.select({
          web: '-apple-system, BlinkMacSystemFont, "SF Pro Text", "Helvetica Neue", sans-serif',
          ios: 'System',
          android: 'sans-serif-medium',
          default: 'sans-serif',
        }) ?? 'sans-serif',
      bodyRegular:
        Platform.select({
          web: '-apple-system, BlinkMacSystemFont, "SF Pro Text", "Helvetica Neue", sans-serif',
          ios: 'System',
          android: 'sans-serif',
          default: 'sans-serif',
        }) ?? 'sans-serif',
      bodyMedium:
        Platform.select({
          web: '-apple-system, BlinkMacSystemFont, "SF Pro Text", "Helvetica Neue", sans-serif',
          ios: 'System',
          android: 'sans-serif-medium',
          default: 'sans-serif',
        }) ?? 'sans-serif',
      bodyBold:
        Platform.select({
          web: '-apple-system, BlinkMacSystemFont, "SF Pro Text", "Helvetica Neue", sans-serif',
          ios: 'System',
          android: 'sans-serif-medium',
          default: 'sans-serif',
        }) ?? 'sans-serif',
      monoRegular: MONO_REGULAR,
      monoMedium: MONO_MEDIUM,
    },
  },
  {
    id: 'sf_pro_display',
    label: 'SF Pro Display',
    subtitle: 'Tight, high-impact display headlines',
    sampleText: 'Bold visual hierarchy built for dashboards.',
    fonts: {
      displayMedium:
        Platform.select({
          web: '"SF Pro Display", -apple-system, BlinkMacSystemFont, "Helvetica Neue", sans-serif',
          ios: 'System',
          android: 'sans-serif-medium',
          default: 'sans-serif',
        }) ?? 'sans-serif',
      displaySemiBold:
        Platform.select({
          web: '"SF Pro Display", -apple-system, BlinkMacSystemFont, "Helvetica Neue", sans-serif',
          ios: 'System',
          android: 'sans-serif-medium',
          default: 'sans-serif',
        }) ?? 'sans-serif',
      displayBold:
        Platform.select({
          web: '"SF Pro Display", -apple-system, BlinkMacSystemFont, "Helvetica Neue", sans-serif',
          ios: 'System',
          android: 'sans-serif-medium',
          default: 'sans-serif',
        }) ?? 'sans-serif',
      bodyRegular:
        Platform.select({
          web: '-apple-system, BlinkMacSystemFont, "SF Pro Text", "Helvetica Neue", sans-serif',
          ios: 'System',
          android: 'sans-serif',
          default: 'sans-serif',
        }) ?? 'sans-serif',
      bodyMedium:
        Platform.select({
          web: '-apple-system, BlinkMacSystemFont, "SF Pro Text", "Helvetica Neue", sans-serif',
          ios: 'System',
          android: 'sans-serif-medium',
          default: 'sans-serif',
        }) ?? 'sans-serif',
      bodyBold:
        Platform.select({
          web: '-apple-system, BlinkMacSystemFont, "SF Pro Text", "Helvetica Neue", sans-serif',
          ios: 'System',
          android: 'sans-serif-medium',
          default: 'sans-serif',
        }) ?? 'sans-serif',
      monoRegular: MONO_REGULAR,
      monoMedium: MONO_MEDIUM,
    },
  },
  {
    id: 'times_roman',
    label: 'Times New Roman',
    subtitle: 'Traditional academic editorial serif',
    sampleText: 'Formal scholarly legibility for course notices.',
    fonts: {
      displayMedium:
        Platform.select({
          web: '"Times New Roman", Times, serif',
          ios: 'Times New Roman',
          android: 'serif',
          default: 'serif',
        }) ?? 'serif',
      displaySemiBold:
        Platform.select({
          web: '"Times New Roman", Times, serif',
          ios: 'TimesNewRomanPS-BoldMT',
          android: 'serif',
          default: 'serif',
        }) ?? 'serif',
      displayBold:
        Platform.select({
          web: '"Times New Roman", Times, serif',
          ios: 'TimesNewRomanPS-BoldMT',
          android: 'serif',
          default: 'serif',
        }) ?? 'serif',
      bodyRegular:
        Platform.select({
          web: '"Times New Roman", Times, serif',
          ios: 'Times New Roman',
          android: 'serif',
          default: 'serif',
        }) ?? 'serif',
      bodyMedium:
        Platform.select({
          web: '"Times New Roman", Times, serif',
          ios: 'Times New Roman',
          android: 'serif',
          default: 'serif',
        }) ?? 'serif',
      bodyBold:
        Platform.select({
          web: '"Times New Roman", Times, serif',
          ios: 'TimesNewRomanPS-BoldMT',
          android: 'serif',
          default: 'serif',
        }) ?? 'serif',
      monoRegular: MONO_REGULAR,
      monoMedium: MONO_MEDIUM,
    },
  },
  {
    id: 'georgia',
    label: 'Georgia',
    subtitle: 'Warm bookish screen-optimized serif',
    sampleText: 'Comfortable editorial rhythm across dark and light.',
    fonts: {
      displayMedium:
        Platform.select({
          web: 'Georgia, "Times New Roman", serif',
          ios: 'Georgia',
          android: 'serif',
          default: 'serif',
        }) ?? 'serif',
      displaySemiBold:
        Platform.select({
          web: 'Georgia, "Times New Roman", serif',
          ios: 'Georgia-Bold',
          android: 'serif',
          default: 'serif',
        }) ?? 'serif',
      displayBold:
        Platform.select({
          web: 'Georgia, "Times New Roman", serif',
          ios: 'Georgia-Bold',
          android: 'serif',
          default: 'serif',
        }) ?? 'serif',
      bodyRegular:
        Platform.select({
          web: 'Georgia, "Times New Roman", serif',
          ios: 'Georgia',
          android: 'serif',
          default: 'serif',
        }) ?? 'serif',
      bodyMedium:
        Platform.select({
          web: 'Georgia, "Times New Roman", serif',
          ios: 'Georgia',
          android: 'serif',
          default: 'serif',
        }) ?? 'serif',
      bodyBold:
        Platform.select({
          web: 'Georgia, "Times New Roman", serif',
          ios: 'Georgia-Bold',
          android: 'serif',
          default: 'serif',
        }) ?? 'serif',
      monoRegular: MONO_REGULAR,
      monoMedium: MONO_MEDIUM,
    },
  },
];

export function isValidFontPresetId(raw: unknown): raw is AppFontPresetId {
  return FONT_PRESETS.some((p) => p.id === raw);
}

export function getFontSet(preset: AppFontPresetId = 'default'): AppFontSet {
  const found = FONT_PRESETS.find((p) => p.id === preset);
  return found ? found.fonts : FONT_PRESETS[0].fonts;
}

export const fonts: AppFontSet = FONT_PRESETS[0].fonts;

export interface CustomThemePalette {
  primary?: string;
  background?: string;
}

export type CustomThemesMap = Partial<Record<ThemeMode, CustomThemePalette>>;

export function normalizeHexColor(raw: string): string | null {
  const cleaned = raw.trim().replace(/^#+/, '');
  if (/^[0-9a-fA-F]{6}$/.test(cleaned)) {
    return `#${cleaned.toUpperCase()}`;
  }
  if (/^[0-9a-fA-F]{3}$/.test(cleaned)) {
    const [r, g, b] = cleaned.split('');
    return `#${r}${r}${g}${g}${b}${b}`.toUpperCase();
  }
  return null;
}

export function hexToRgb(hex: string): { r: number; g: number; b: number } {
  const normalized = normalizeHexColor(hex) ?? '#000000';
  const num = parseInt(normalized.slice(1), 16);
  return {
    r: (num >> 16) & 255,
    g: (num >> 8) & 255,
    b: num & 255,
  };
}

export function rgbToHex(r: number, g: number, b: number): string {
  const clamp = (v: number) => Math.max(0, Math.min(255, Math.round(v)));
  return (
    '#' +
    [clamp(r), clamp(g), clamp(b)]
      .map((n) => n.toString(16).padStart(2, '0').toUpperCase())
      .join('')
  );
}

export function hexToHsv(hex: string): { h: number; s: number; v: number } {
  const { r, g, b } = hexToRgb(hex);
  const rn = r / 255;
  const gn = g / 255;
  const bn = b / 255;
  const max = Math.max(rn, gn, bn);
  const min = Math.min(rn, gn, bn);
  const d = max - min;

  let h = 0;
  if (d !== 0) {
    if (max === rn) h = ((gn - bn) / d) % 6;
    else if (max === gn) h = (bn - rn) / d + 2;
    else h = (rn - gn) / d + 4;
    h *= 60;
    if (h < 0) h += 360;
  }

  const s = max === 0 ? 0 : d / max;
  return { h, s, v: max };
}

export function hsvToHex(h: number, s: number, v: number): string {
  const hue = ((h % 360) + 360) % 360;
  const sat = Math.max(0, Math.min(1, s));
  const val = Math.max(0, Math.min(1, v));
  const c = val * sat;
  const x = c * (1 - Math.abs(((hue / 60) % 2) - 1));
  const m = val - c;

  let r1 = 0;
  let g1 = 0;
  let b1 = 0;
  if (hue < 60) {
    r1 = c;
    g1 = x;
  } else if (hue < 120) {
    r1 = x;
    g1 = c;
  } else if (hue < 180) {
    g1 = c;
    b1 = x;
  } else if (hue < 240) {
    g1 = x;
    b1 = c;
  } else if (hue < 300) {
    r1 = x;
    b1 = c;
  } else {
    r1 = c;
    b1 = x;
  }

  return rgbToHex((r1 + m) * 255, (g1 + m) * 255, (b1 + m) * 255);
}

function mixHex(hexA: string, hexB: string, t: number): string {
  const ratio = Math.max(0, Math.min(1, t));
  const a = hexToRgb(hexA);
  const b = hexToRgb(hexB);
  return rgbToHex(
    a.r + (b.r - a.r) * ratio,
    a.g + (b.g - a.g) * ratio,
    a.b + (b.b - a.b) * ratio
  );
}

function relativeLuminance(hex: string): number {
  const { r, g, b } = hexToRgb(hex);
  const toLinear = (channel: number) => {
    const c = channel / 255;
    return c <= 0.03928 ? c / 12.92 : Math.pow((c + 0.055) / 1.055, 2.4);
  };
  return 0.2126 * toLinear(r) + 0.7152 * toLinear(g) + 0.0722 * toLinear(b);
}

export function contrastRatio(hexA: string, hexB: string): number {
  const lumA = relativeLuminance(hexA);
  const lumB = relativeLuminance(hexB);
  const lighter = Math.max(lumA, lumB);
  const darker = Math.min(lumA, lumB);
  return (lighter + 0.05) / (darker + 0.05);
}

/**
 * Returns whichever ink (`darkInk` or `lightInk`) achieves higher WCAG contrast
 * against any arbitrary background hex color (6-digit or 8-digit with alpha).
 */
export function getContrastingTextColor(
  backgroundHex: string,
  darkInk = '#090D0A',
  lightInk = '#FFFFFF'
): string {
  const stripped = backgroundHex.trim().replace(/^#+/, '').slice(0, 6);
  const clean = normalizeHexColor(stripped) ?? '#000000';
  return contrastRatio(clean, darkInk) >= contrastRatio(clean, lightInk)
    ? darkInk
    : lightInk;
}

function withHexAlpha(hex: string, alphaHex: string): string {
  const clean = normalizeHexColor(hex) ?? '#000000';
  return `${clean}${alphaHex}`;
}

function ensureReadableAccentText(
  accentHex: string,
  surfaceHex: string,
  hasLightBg: boolean
): string {
  if (contrastRatio(accentHex, surfaceHex) >= 4.5) {
    return accentHex;
  }
  if (!hasLightBg) {
    const { h, s } = hexToHsv(accentHex);
    const vivid = s > 0.15 ? hsvToHex(h, Math.min(s, 0.56), 1) : '#E2E8F0';
    if (contrastRatio(vivid, surfaceHex) >= 4.5) {
      return vivid;
    }
  }
  const target = hasLightBg ? '#0F172A' : '#FFFFFF';
  for (let step = 1; step <= 10; step += 1) {
    const candidate = mixHex(accentHex, target, step * 0.09);
    if (contrastRatio(candidate, surfaceHex) >= 4.8) {
      return candidate;
    }
  }
  return target;
}

export function buildThemeTokens(
  mode: ThemeMode,
  custom?: CustomThemePalette
): AppThemeTokens {
  const base = themes[mode];
  const customPrimary = custom?.primary
    ? normalizeHexColor(custom.primary)
    : null;
  const customBackground = custom?.background
    ? normalizeHexColor(custom.background)
    : null;

  if (!customPrimary && !customBackground) {
    return base;
  }

  const canvas = customBackground ?? base.canvas;
  const hasLightBg =
    getContrastingTextColor(canvas, '#121317', '#FFFFFF') === '#121317';

  const surface = customBackground
    ? hasLightBg
      ? mixHex(canvas, '#FFFFFF', 0.78)
      : mixHex(canvas, '#FFFFFF', 0.065)
    : base.surface;

  const surfaceElevated = customBackground
    ? hasLightBg
      ? mixHex(canvas, '#FFFFFF', 0.92)
      : mixHex(canvas, '#FFFFFF', 0.11)
    : base.surfaceElevated;

  const surfaceBorder = customBackground
    ? hasLightBg
      ? mixHex(canvas, '#0A0A0A', 0.12)
      : mixHex(canvas, '#FFFFFF', 0.14)
    : base.surfaceBorder;

  const chipFill = customBackground
    ? hasLightBg
      ? mixHex(canvas, '#0A0A0A', 0.05)
      : mixHex(canvas, '#FFFFFF', 0.08)
    : base.chipFill;

  const chipBorder = customBackground
    ? hasLightBg
      ? mixHex(canvas, '#0A0A0A', 0.11)
      : mixHex(canvas, '#FFFFFF', 0.15)
    : base.chipBorder;

  const inputFill = customBackground
    ? hasLightBg
      ? mixHex(canvas, '#0A0A0A', 0.045)
      : mixHex(canvas, '#FFFFFF', 0.04)
    : base.inputFill;

  const accent = customPrimary ?? base.accent;
  const accentInk = getContrastingTextColor(accent, '#090D0A', '#FFFFFF');
  const accentText = ensureReadableAccentText(accent, surface, hasLightBg);
  const softSeed =
    contrastRatio(accent, canvas) < 2.2 ? accentText : accent;
  const accentSoft = withHexAlpha(softSeed, hasLightBg ? '1A' : '24');
  const accentBorder = withHexAlpha(softSeed, hasLightBg ? '3D' : '55');

  const inkPrimary = customBackground
    ? hasLightBg
      ? '#0A0A0A'
      : '#FAFAFA'
    : base.inkPrimary;
  const inkBody = customBackground
    ? hasLightBg
      ? '#27272A'
      : '#D4D4D8'
    : base.inkBody;
  const inkSecondary = customBackground
    ? hasLightBg
      ? '#52525B'
      : '#A1A1AA'
    : base.inkSecondary;
  const inkMuted = customBackground
    ? hasLightBg
      ? '#666666'
      : '#888888'
    : base.inkMuted;

  // Hero banner highlights the primary accent cleanly with contrast-safe typography
  const heroBg = accent;
  const heroText = getContrastingTextColor(heroBg, '#090D0A', '#FFFFFF');
  const heroIsBright = heroText === '#090D0A';
  const heroSubtext = heroIsBright
    ? mixHex(heroText, heroBg, 0.22)
    : '#FFFFFFCC';
  const heroBorder = heroIsBright
    ? mixHex(heroBg, '#000000', 0.14)
    : mixHex(heroBg, '#FFFFFF', 0.18);
  const heroChipBg = withHexAlpha(heroText, '1F');

  return {
    ...base,
    canvas,
    surface,
    surfaceElevated,
    surfaceBorder,
    chipFill,
    chipBorder,
    inputFill,
    inkPrimary,
    inkBody,
    inkSecondary,
    inkMuted,
    accent,
    accentInk,
    accentText,
    accentSoft,
    accentBorder,
    heroBg,
    heroText,
    heroSubtext,
    heroBorder,
    heroChipBg,
    tabBarBg: customBackground ? withHexAlpha(surface, 'FA') : base.tabBarBg,
    tabBarBorder: surfaceBorder,
    divider: customBackground
      ? hasLightBg
        ? '#12131712'
        : '#FFFFFF14'
      : base.divider,
  };
}
