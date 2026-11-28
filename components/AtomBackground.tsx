import React, { useEffect, useRef } from 'react';
import { Animated, Easing, Platform, StyleSheet, View } from 'react-native';
import { hexToRgb, ThemeMode } from '@/theme/tokens';
import { useApp } from '@/context/AppContext';

interface AtomBackgroundProps {
  mode: ThemeMode;
}

function OrbitRing({
  size,
  durationMs,
  reverse = false,
  tiltDeg,
  ringColor,
  electronColor,
}: {
  size: number;
  durationMs: number;
  reverse?: boolean;
  tiltDeg: number;
  ringColor: string;
  electronColor: string;
}) {
  const spin = useRef(new Animated.Value(0)).current;

  useEffect(() => {
    const loop = Animated.loop(
      Animated.timing(spin, {
        toValue: 1,
        duration: durationMs,
        easing: Easing.linear,
        useNativeDriver: Platform.OS !== 'web',
      })
    );
    loop.start();
    return () => loop.stop();
  }, [durationMs, spin]);

  const rotate = spin.interpolate({
    inputRange: [0, 1],
    outputRange: reverse ? ['360deg', '0deg'] : ['0deg', '360deg'],
  });

  return (
    <View
      pointerEvents="none"
      style={{
        position: 'absolute',
        width: size,
        height: size,
        alignItems: 'center',
        justifyContent: 'center',
        transform: [{ rotate: `${tiltDeg}deg` }],
      }}
    >
      <Animated.View
        pointerEvents="none"
        renderToHardwareTextureAndroid
        shouldRasterizeIOS
        style={{
          width: size,
          height: size * 0.42,
          borderRadius: 999,
          borderWidth: 1.25,
          borderColor: ringColor,
          alignItems: 'center',
          justifyContent: 'center',
          transform: [{ rotate }],
        }}
      >
        <View
          pointerEvents="none"
          style={{
            position: 'absolute',
            right: -4.5,
            width: 9,
            height: 9,
            borderRadius: 999,
            backgroundColor: electronColor,
          }}
        />
        <View
          pointerEvents="none"
          style={{
            position: 'absolute',
            left: -3.5,
            width: 7,
            height: 7,
            borderRadius: 999,
            backgroundColor: electronColor,
            opacity: 0.65,
          }}
        />
      </Animated.View>
    </View>
  );
}

function AtomSystem({
  size,
  ringColor,
  secondaryRingColor,
  electronColor,
  secondaryElectronColor,
  nucleusColor,
  glowColor,
}: {
  size: number;
  ringColor: string;
  secondaryRingColor: string;
  electronColor: string;
  secondaryElectronColor: string;
  nucleusColor: string;
  glowColor: string;
}) {
  return (
    <View
      pointerEvents="none"
      style={{
        width: size,
        height: size,
        alignItems: 'center',
        justifyContent: 'center',
      }}
    >
      <View
        pointerEvents="none"
        style={{
          width: size * 0.24,
          height: size * 0.24,
          borderRadius: 999,
          backgroundColor: glowColor,
          alignItems: 'center',
          justifyContent: 'center',
        }}
      >
        <View
          pointerEvents="none"
          style={{
            width: 11,
            height: 11,
            borderRadius: 999,
            backgroundColor: nucleusColor,
          }}
        />
      </View>

      <OrbitRing
        size={size}
        durationMs={15000}
        tiltDeg={-28}
        ringColor={ringColor}
        electronColor={electronColor}
      />
      <OrbitRing
        size={size}
        durationMs={21000}
        reverse
        tiltDeg={34}
        ringColor={secondaryRingColor}
        electronColor={secondaryElectronColor}
      />
    </View>
  );
}

export function AtomBackground({ mode }: AtomBackgroundProps) {
  const { tokens } = useApp();
  const isDark = mode === 'dark';
  const { r, g, b } = hexToRgb(tokens.accentText);

  const primaryRing = isDark
    ? `rgba(${r}, ${g}, ${b}, 0.22)`
    : `rgba(${r}, ${g}, ${b}, 0.16)`;
  const secondaryRing = isDark
    ? 'rgba(255, 255, 255, 0.14)'
    : `rgba(${r}, ${g}, ${b}, 0.11)`;
  const primaryElectron = tokens.accentText;
  const secondaryElectron = isDark ? '#93C5FD' : `rgba(${r}, ${g}, ${b}, 0.72)`;
  const nucleusColor = tokens.accentText;
  const glowColor = isDark
    ? `rgba(${r}, ${g}, ${b}, 0.14)`
    : `rgba(${r}, ${g}, ${b}, 0.08)`;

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
      <View
        pointerEvents="none"
        style={{
          position: 'absolute',
          top: -36,
          right: -64,
          opacity: isDark ? 0.92 : 0.85,
        }}
      >
        <AtomSystem
          size={280}
          ringColor={primaryRing}
          secondaryRingColor={secondaryRing}
          electronColor={primaryElectron}
          secondaryElectronColor={secondaryElectron}
          nucleusColor={nucleusColor}
          glowColor={glowColor}
        />
      </View>

      <View
        pointerEvents="none"
        style={{
          position: 'absolute',
          bottom: -54,
          left: -72,
          opacity: isDark ? 0.82 : 0.72,
        }}
      >
        <AtomSystem
          size={250}
          ringColor={secondaryRing}
          secondaryRingColor={primaryRing}
          electronColor={secondaryElectron}
          secondaryElectronColor={primaryElectron}
          nucleusColor={secondaryElectron}
          glowColor={glowColor}
        />
      </View>
    </View>
  );
}
