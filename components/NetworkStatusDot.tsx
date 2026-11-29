import React, { useEffect, useState } from 'react';
import { Animated, AppState, Platform, View } from 'react-native';
import { useNetworkStatus } from '@/context/AppContext';

export interface NetworkStatusDotProps {
  /** Dot diameter in pixels (default 9). */
  size?: number;
}

/**
 * Top-left connectivity indicator:
 * - Online: glowing green dot (#22C55E)
 * - Offline: blinking red dot (#EF4444)
 */
export function NetworkStatusDot({ size = 9 }: NetworkStatusDotProps) {
  const isOnline = useNetworkStatus();
  const [pulseOpacity] = useState(() => new Animated.Value(1));

  useEffect(() => {
    if (isOnline) {
      pulseOpacity.stopAnimation();
      pulseOpacity.setValue(1);
      return;
    }

    let anim: Animated.CompositeAnimation | null = null;
    const startBlink = () => {
      if (Platform.OS !== 'web' && AppState.currentState !== 'active') return;
      anim?.stop();
      anim = Animated.loop(
        Animated.sequence([
          Animated.timing(pulseOpacity, {
            toValue: 0.18,
            duration: 550,
            useNativeDriver: Platform.OS !== 'web',
          }),
          Animated.timing(pulseOpacity, {
            toValue: 1,
            duration: 550,
            useNativeDriver: Platform.OS !== 'web',
          }),
        ])
      );
      anim.start();
    };

    startBlink();
    const sub =
      Platform.OS !== 'web'
        ? AppState.addEventListener('change', (state) => {
            if (state === 'active') {
              startBlink();
            } else {
              anim?.stop();
            }
          })
        : null;

    return () => {
      anim?.stop();
      sub?.remove();
    };
  }, [isOnline, pulseOpacity]);

  const radius = size / 2;
  const haloSize = size + 8;

  if (isOnline) {
    return (
      <View
        testID="network-status-dot"
        accessibilityLabel="Online"
        data-network-state="online"
        style={{
          width: haloSize,
          height: haloSize,
          borderRadius: haloSize / 2,
          alignItems: 'center',
          justifyContent: 'center',
          backgroundColor: 'rgba(34, 197, 94, 0.22)',
        }}
      >
        <View
          style={{
            width: size,
            height: size,
            borderRadius: radius,
            backgroundColor: '#22C55E',
            ...(Platform.OS === 'web'
              ? ({ boxShadow: '0 0 8px 2px rgba(34, 197, 94, 0.85)' } as object)
              : null),
          }}
        />
      </View>
    );
  }

  return (
    <Animated.View
      testID="network-status-dot"
      accessibilityLabel="Offline"
      data-network-state="offline"
      style={{
        width: haloSize,
        height: haloSize,
        borderRadius: haloSize / 2,
        alignItems: 'center',
        justifyContent: 'center',
        backgroundColor: 'rgba(239, 68, 68, 0.22)',
        opacity: pulseOpacity,
      }}
    >
      <View
        style={{
          width: size,
          height: size,
          borderRadius: radius,
          backgroundColor: '#EF4444',
          ...(Platform.OS === 'web'
            ? ({ boxShadow: '0 0 8px 2px rgba(239, 68, 68, 0.8)' } as object)
            : null),
        }}
      />
    </Animated.View>
  );
}
