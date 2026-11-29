import React, { useId } from 'react';
import Svg, { Defs, G, LinearGradient, Path, Rect, Stop } from 'react-native-svg';
import { useThemeState } from '@/context/AppContext';
import { AppThemeTokens, contrastRatio, ThemeMode } from '@/theme/tokens';

// Geometric two-ribbon 'S' emblem paths (348x387 view space, even-odd cutouts)
const SAMAY_GLYPH_PATH = [
  'M348 0 L126 0 L33 93 L33 171 L157 292 L183 292 L220 255 L108 143 L108 122 L156 74 L233 74 L233 115 Z',
  'M280 28 L138 28 L61 105 L61 159 L170 264 L182 252 L81 151 L81 110 L145 47 L248 47 L248 60 Z',
  'M0 387 L222 387 L318 291 L318 218 L194 94 L166 94 L129 131 L241 240 L241 265 L193 312 L118 312 L118 268 Z',
  'M66 359 L210 359 L290 279 L290 229 L180 122 L168 134 L270 236 L270 276 L205 340 L98 340 L98 327 Z',
].join(' ');

export interface SamayLogoProps {
  /** Rendered width and height in logical pixels (defaults to 32). */
  size?: number;
  /** Optional token override (e.g. live preview card in Theme Customizer). */
  overrideTokens?: AppThemeTokens;
  /** Optional mode override matching `overrideTokens`. */
  overrideMode?: ThemeMode;
  /** Optional explicit flag indicating customized theme colors. */
  hasCustomColor?: boolean;
}

/**
 * Renders the rounded geometric Samay 'S' badge and automatically adapts its
 * tile background, border, and emblem color to light, dark, and custom user themes.
 */
export function SamayLogo({
  size = 32,
  overrideTokens,
  overrideMode,
  hasCustomColor,
}: SamayLogoProps) {
  const { themeMode, tokens, customThemes } = useThemeState();
  const rawId = useId();
  const gradId = `samayTile_${rawId.replace(/[^a-zA-Z0-9_-]/g, '')}`;

  const activeMode = overrideMode ?? themeMode;
  const activeTokens = overrideTokens ?? tokens;
  const isCustom =
    hasCustomColor ??
    Boolean(
      customThemes[activeMode]?.primary ||
        customThemes[activeMode]?.background,
    );

  let tileStart: string;
  let tileEnd: string;
  let borderColor: string;
  let glyphColor: string;

  if (!isCustom) {
    if (activeMode === 'dark') {
      tileStart = '#141414';
      tileEnd = '#000000';
      borderColor = '#262626';
      glyphColor = '#FFFFFF';
    } else {
      tileStart = '#FFFFFF';
      tileEnd = '#F4F4F5';
      borderColor = '#E4E4E7';
      glyphColor = '#0A0A0A';
    }
  } else {
    const surfaceBg = activeTokens.surface;
    const isLightSurface = contrastRatio('#0A0A0A', surfaceBg) >= 4.5;
    tileStart = isLightSurface ? '#FFFFFF' : activeTokens.surfaceElevated;
    tileEnd = surfaceBg;
    borderColor = activeTokens.accentBorder;
    glyphColor =
      contrastRatio(activeTokens.accent, surfaceBg) >= 3.0
        ? activeTokens.accent
        : activeTokens.accentText;
  }

  return (
    <Svg
      width={size}
      height={size}
      viewBox="0 0 100 100"
      accessibilityLabel="Samay logo"
    >
      <Defs>
        <LinearGradient id={gradId} x1="0" y1="0" x2="1" y2="1">
          <Stop offset="0" stopColor={tileStart} />
          <Stop offset="1" stopColor={tileEnd} />
        </LinearGradient>
      </Defs>

      <Rect
        x="4"
        y="4"
        width="92"
        height="92"
        rx="22"
        ry="22"
        fill={`url(#${gradId})`}
        stroke={borderColor}
        strokeWidth="2.4"
      />

      <G transform="translate(22.12, 19) scale(0.1602)">
        <Path d={SAMAY_GLYPH_PATH} fill={glyphColor} fillRule="evenodd" />
      </G>
    </Svg>
  );
}
