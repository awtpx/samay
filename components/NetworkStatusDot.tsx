import React, { useEffect, useState } from 'react';
import { Animated, Platform, View } from 'react-native';
import { useApp } from '@/context/AppContext';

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
  const { isOnline } = useApp();
  const [pulseOpacity] = useState(() => new Animated.Value(1));

  useEffect(() => {
    if (isOnline) {
      pulseOpacity.stopAnimation();
      pulseOpacity.setValue(1);
      return;
    }

    const anim = Animated.loop(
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
    return () => anim.stop();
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
            shadowColor: '#22C55E',
            shadowOpacity: 0.95,
            shadowRadius: 6,
            shadowOffset: { width: 0, height: 0 },
            elevation: 4,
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
          shadowColor: '#EF4444',
          shadowOpacity: 0.9,
          shadowRadius: 6,
          shadowOffset: { width: 0, height: 0 },
          elevation: 4,
          ...(Platform.OS === 'web'
            ? ({ boxShadow: '0 0 8px 2px rgba(239, 68, 68, 0.8)' } as object)
            : null),
        }}
      />
    </Animated.View>
  );
}
