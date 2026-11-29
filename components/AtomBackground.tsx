import React, { useEffect, useMemo, useState } from 'react';
import { Animated, AppState, Easing, Platform, StyleSheet, View } from 'react-native';
import { hexToRgb, ThemeMode } from '@/theme/tokens';
import { useThemeState } from '@/context/AppContext';

interface AtomBackgroundProps {
  mode: ThemeMode;
}

/**
 * Restrained Vercel-inspired geometric background (monochrome ring + soft corner glow)
 * that pauses its animation loop automatically when backgrounded.
 */
export function AtomBackground({ mode }: AtomBackgroundProps) {
  const { tokens } = useThemeState();
  const isDark = mode === 'dark';
  const [spin] = useState(() => new Animated.Value(0));

  useEffect(() => {
    let loop: Animated.CompositeAnimation | null = null;
    const startLoop = () => {
      if (Platform.OS !== 'web' && AppState.currentState !== 'active') return;
      loop?.stop();
      loop = Animated.loop(
        Animated.timing(spin, {
          toValue: 1,
          duration: 45000,
          easing: Easing.linear,
          useNativeDriver: Platform.OS !== 'web',
        })
      );
      loop.start();
    };

    startLoop();
    const sub =
      Platform.OS !== 'web'
        ? AppState.addEventListener('change', (state) => {
            if (state === 'active') {
              startLoop();
            } else {
              loop?.stop();
            }
          })
        : null;

    return () => {
      loop?.stop();
      sub?.remove();
    };
  }, [spin]);

  const colors = useMemo(() => {
    const { r, g, b } = hexToRgb(tokens.accentText);
    return {
      ring: isDark ? 'rgba(255, 255, 255, 0.06)' : 'rgba(10, 10, 10, 0.055)',
      axis: isDark ? 'rgba(255, 255, 255, 0.04)' : 'rgba(10, 10, 10, 0.04)',
      orb: isDark ? `rgba(${r}, ${g}, ${b}, 0.055)` : `rgba(${r}, ${g}, ${b}, 0.045)`,
      dot: isDark ? 'rgba(255, 255, 255, 0.25)' : 'rgba(10, 10, 10, 0.2)',
    };
  }, [isDark, tokens.accentText]);

  const rotate = spin.interpolate({
    inputRange: [0, 1],
    outputRange: ['0deg', '360deg'],
  });

  return (
    <View
      pointerEvents="none"
      importantForAccessibility="no-hide-descendants"
      style={[
        StyleSheet.absoluteFill,
        {
          overflow: 'hidden',
          zIndex: 0,
        },
      ]}
    >
      {/* Subtle geometric crosshair ring top-right */}
      <View
        pointerEvents="none"
        style={{
          position: 'absolute',
          top: -78,
          right: -78,
          width: 280,
          height: 280,
          alignItems: 'center',
          justifyContent: 'center',
        }}
      >
        <View
          style={{
            position: 'absolute',
            width: 280,
            height: StyleSheet.hairlineWidth,
            backgroundColor: colors.axis,
          }}
        />
        <View
          style={{
            position: 'absolute',
            width: StyleSheet.hairlineWidth,
            height: 280,
            backgroundColor: colors.axis,
          }}
        />
        <Animated.View
          style={{
            width: 220,
            height: 220,
            borderRadius: 110,
            borderWidth: StyleSheet.hairlineWidth,
            borderColor: colors.ring,
            alignItems: 'center',
            justifyContent: 'center',
            transform: [{ rotate }],
          }}
        >
          <View
            style={{
              position: 'absolute',
              top: -2.5,
              width: 5,
              height: 5,
              borderRadius: 999,
              backgroundColor: colors.dot,
            }}
          />
        </Animated.View>
      </View>

      {/* Soft ambient accent orb bottom-left */}
      <View
        pointerEvents="none"
        style={{
          position: 'absolute',
          bottom: -90,
          left: -90,
          width: 240,
          height: 240,
          borderRadius: 120,
          backgroundColor: colors.orb,
        }}
      />
    </View>
  );
}
