import React from 'react';
import { Platform, Pressable, Text, View } from 'react-native';
import { useSafeAreaInsets } from 'react-native-safe-area-context';
import { AlertTriangle, CheckCircle2, X } from 'lucide-react-native';
import { useThemeState, useUiOverlayState } from '@/context/AppContext';

export function ToastBanner() {
  const { fonts, tokens } = useThemeState();
  const { activeToast, dismissToast } = useUiOverlayState();
  const insets = useSafeAreaInsets();

  if (!activeToast) return null;

  const isError = activeToast.variant === 'error';
  const palette = isError ? tokens.status.urgent : tokens.status.completed;
  const Icon = isError ? AlertTriangle : CheckCircle2;

  return (
    <View
      pointerEvents="box-none"
      style={{
        position: 'absolute',
        left: 16,
        right: 16,
        top: Math.max(insets.top, 12) + 54,
        alignItems: 'center',
        zIndex: 90,
      }}
    >
      <View
        pointerEvents="box-none"
        style={{
          width: '100%',
          maxWidth: Platform.OS === 'web' ? 398 : 420,
          backgroundColor: tokens.surface,
          borderRadius: 14,
          borderWidth: 1,
          borderColor: palette.border,
          paddingHorizontal: 14,
          paddingVertical: 11,
          flexDirection: 'row',
          alignItems: 'center',
          gap: 10,
          shadowColor: '#000',
          shadowOffset: { width: 0, height: 6 },
          shadowOpacity: tokens.mode === 'dark' ? 0.35 : 0.14,
          shadowRadius: 14,
          elevation: 8,
        }}
      >
        <View
          style={{
            width: 28,
            height: 28,
            borderRadius: 9,
            backgroundColor: palette.bg,
            alignItems: 'center',
            justifyContent: 'center',
          }}
        >
          <Icon size={15} color={palette.text} strokeWidth={2.2} />
        </View>
        <Text
          numberOfLines={2}
          style={{
            flex: 1,
            fontFamily: fonts.bodyMedium,
            fontSize: 12.5,
            lineHeight: 17,
            color: tokens.inkPrimary,
          }}
        >
          {activeToast.message}
        </Text>
        <Pressable
          onPress={dismissToast}
          hitSlop={8}
          accessibilityRole="button"
          accessibilityLabel="Dismiss notification"
          style={({ pressed }) => ({
            width: 24,
            height: 24,
            borderRadius: 12,
            backgroundColor: tokens.chipFill,
            alignItems: 'center',
            justifyContent: 'center',
            opacity: pressed ? 0.7 : 1,
          })}
        >
          <X size={13} color={tokens.inkMuted} />
        </Pressable>
      </View>
    </View>
  );
}
