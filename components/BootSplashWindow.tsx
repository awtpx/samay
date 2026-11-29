import React from 'react';
import { Image, StyleSheet, Text, View } from 'react-native';
import { SafeAreaView } from 'react-native-safe-area-context';

export interface BootSplashWindowProps {
  fontFamily?: string;
}

/**
 * Full-screen pure-black startup window shown before entering Login or Dashboard,
 * featuring the black-backed Samay emblem and Fast Anchors Projects footer.
 */
export function BootSplashWindow({ fontFamily }: BootSplashWindowProps) {
  return (
    <SafeAreaView
      edges={['top', 'bottom']}
      testID="boot-splash-window"
      style={[
        StyleSheet.absoluteFill,
        {
          backgroundColor: '#000000',
          zIndex: 9999,
          elevation: 9999,
          justifyContent: 'space-between',
          alignItems: 'center',
          paddingHorizontal: 24,
          paddingVertical: 28,
        },
      ]}
    >
      <View />

      <View
        style={{
          backgroundColor: '#000000',
          alignItems: 'center',
          justifyContent: 'center',
          padding: 12,
        }}
      >
        <Image
          source={require('@/assets/images/splash-icon.png')}
          style={{ width: 132, height: 132, backgroundColor: '#000000' }}
          resizeMode="contain"
          accessibilityLabel="Samay"
        />
      </View>

      <View style={{ alignItems: 'center', paddingBottom: 8 }}>
        <Text
          testID="boot-splash-footer"
          style={{
            fontFamily,
            fontSize: 12.5,
            letterSpacing: 0.6,
            color: '#A1A1AA',
            textAlign: 'center',
          }}
        >
          Powered by Fast Anchors Projects
        </Text>
      </View>
    </SafeAreaView>
  );
}
