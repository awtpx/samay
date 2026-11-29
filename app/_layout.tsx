import '../global.css';
import '@/lib/backgroundSync';
import AsyncStorage from '@react-native-async-storage/async-storage';
import React, { useEffect, useState } from 'react';
import { Platform, Pressable, Text, View } from 'react-native';
import {
  type ErrorBoundaryProps,
  Stack,
  useSegments,
} from 'expo-router';
import { StatusBar } from 'expo-status-bar';
import * as SplashScreen from 'expo-splash-screen';
import { GestureHandlerRootView } from 'react-native-gesture-handler';
import {
  initialWindowMetrics,
  SafeAreaProvider,
} from 'react-native-safe-area-context';
import { useFonts } from 'expo-font';
import {
  Montserrat_400Regular,
  Montserrat_500Medium,
  Montserrat_600SemiBold,
  Montserrat_700Bold,
} from '@expo-google-fonts/montserrat';
import {
  DMSans_400Regular,
  DMSans_500Medium,
  DMSans_600SemiBold,
  DMSans_700Bold,
} from '@expo-google-fonts/dm-sans';
import {
  SpaceGrotesk_400Regular,
  SpaceGrotesk_500Medium,
  SpaceGrotesk_600SemiBold,
  SpaceGrotesk_700Bold,
} from '@expo-google-fonts/space-grotesk';
import { AppProvider, useApp } from '@/context/AppContext';
import { BootSplashWindow } from '@/components/BootSplashWindow';
import { CreateActionSheet } from '@/components/CreateActionSheet';
import { AdminBroadcastModal } from '@/components/AdminBroadcastModal';
import { DocumentPreviewModal } from '@/components/DocumentPreviewModal';
import { OtaPatchModal } from '@/components/OtaPatchModal';
import { PatchUpdateModal } from '@/components/PatchUpdateModal';
import { ReliabilityPermissionModal } from '@/components/ReliabilityPermissionModal';
import { StatusPopupModal } from '@/components/StatusPopupModal';
import { ToastBanner } from '@/components/ToastBanner';

SplashScreen.preventAutoHideAsync().catch(() => {});

function RootShell() {
  const {
    themeMode,
    tokens,
    fonts,
    authReady,
    isAuthenticated,
    session,
    shouldShowUpdateScreen,
    pendingApkUpdate,
  } = useApp();
  const segments = useSegments();
  const isAdminRoute = segments[0] === 'admin';
  const [minBootSplashDone, setMinBootSplashDone] = useState(false);

  useEffect(() => {
    const timer = setTimeout(() => {
      setMinBootSplashDone(true);
    }, 950);
    return () => clearTimeout(timer);
  }, []);

  const showBootSplash = !authReady || !minBootSplashDone;
  const isSignedIn = Boolean(session || isAuthenticated);
  const hasMandatoryUpdate = Boolean(pendingApkUpdate || shouldShowUpdateScreen);

  return (
    <View
      style={{
        flex: 1,
        width: '100%',
        backgroundColor:
          Platform.OS === 'web'
            ? themeMode === 'dark'
              ? '#000000'
              : '#E9EEF6'
            : tokens.canvas,
      }}
    >
      <StatusBar style={themeMode === 'dark' ? 'light' : 'dark'} />
      <View
        style={{
          flex: 1,
          width: '100%',
          maxWidth: Platform.OS === 'web' ? (isAdminRoute ? 1140 : 430) : undefined,
          alignSelf: 'center',
          backgroundColor: tokens.canvas,
          overflow: 'hidden',
          ...(Platform.OS === 'web'
            ? {
                borderLeftWidth: 1,
                borderRightWidth: 1,
                borderColor: tokens.surfaceBorder,
              }
            : null),
        }}
      >
        <Stack screenOptions={{ headerShown: false }}>
          <Stack.Protected
            guard={isSignedIn && !hasMandatoryUpdate}
            redirectTo={hasMandatoryUpdate ? '/app-update' : '/login'}
          >
            <Stack.Screen name="(tabs)" options={{ headerShown: false }} />
            <Stack.Screen name="admin" options={{ headerShown: false }} />
            <Stack.Screen name="attendance" options={{ headerShown: false }} />
            <Stack.Screen name="room-chat" options={{ headerShown: false }} />
            <Stack.Screen name="theme-customizer" options={{ headerShown: false }} />
            <Stack.Screen name="font-customizer" options={{ headerShown: false }} />
          </Stack.Protected>

          <Stack.Protected
            guard={!isSignedIn && !hasMandatoryUpdate}
            redirectTo={hasMandatoryUpdate ? '/app-update' : '/(tabs)'}
          >
            <Stack.Screen name="login" options={{ headerShown: false }} />
            <Stack.Screen name="register" options={{ headerShown: false }} />
          </Stack.Protected>

          <Stack.Protected
            guard={hasMandatoryUpdate}
            redirectTo={isSignedIn ? '/(tabs)' : '/login'}
          >
            <Stack.Screen
              name="app-update"
              options={{ headerShown: false, gestureEnabled: false }}
            />
          </Stack.Protected>
        </Stack>
        <CreateActionSheet />
        <DocumentPreviewModal />
        <PatchUpdateModal />
        <OtaPatchModal />
        <AdminBroadcastModal />
        <ReliabilityPermissionModal />
        <StatusPopupModal />
        <ToastBanner />
        {showBootSplash ? (
          <BootSplashWindow fontFamily={fonts.bodyMedium} />
        ) : null}
      </View>
    </View>
  );
}

export function ErrorBoundary({ error, retry }: ErrorBoundaryProps) {
  const handleResetAndRetry = async () => {
    try {
      await AsyncStorage.clear();
    } catch {
      // ignore storage cleanup errors
    }
    retry();
  };

  return (
    <View
      style={{
        flex: 1,
        backgroundColor: '#000000',
        alignItems: 'center',
        justifyContent: 'center',
        padding: 24,
        gap: 14,
      }}
    >
      <Text
        style={{
          fontSize: 20,
          fontWeight: '700',
          color: '#F4F6FA',
          textAlign: 'center',
        }}
      >
        Samay Recovered from an Error
      </Text>
      <Text
        style={{
          fontSize: 13,
          color: '#9CA3AF',
          textAlign: 'center',
          maxWidth: 340,
        }}
      >
        {error?.message || 'An unexpected rendering error occurred.'}
      </Text>
      <View style={{ flexDirection: 'row', gap: 10, marginTop: 6 }}>
        <Pressable
          onPress={retry}
          style={{
            backgroundColor: '#0C2F7B',
            paddingHorizontal: 18,
            paddingVertical: 11,
            borderRadius: 12,
          }}
        >
          <Text style={{ color: '#FFFFFF', fontWeight: '700', fontSize: 13.5 }}>
            Try Again
          </Text>
        </Pressable>
        <Pressable
          onPress={() => {
            void handleResetAndRetry();
          }}
          style={{
            backgroundColor: '#181A20',
            borderWidth: 1,
            borderColor: '#FFFFFF24',
            paddingHorizontal: 14,
            paddingVertical: 11,
            borderRadius: 12,
          }}
        >
          <Text style={{ color: '#E5E7EB', fontWeight: '600', fontSize: 13.5 }}>
            Reset Cache
          </Text>
        </Pressable>
      </View>
    </View>
  );
}

export default function RootLayout() {
  const [fontsLoaded, fontError] = useFonts({
    Montserrat_400Regular,
    Montserrat_500Medium,
    Montserrat_600SemiBold,
    Montserrat_700Bold,
    DMSans_400Regular,
    DMSans_500Medium,
    DMSans_600SemiBold,
    DMSans_700Bold,
    SpaceGrotesk_400Regular,
    SpaceGrotesk_500Medium,
    SpaceGrotesk_600SemiBold,
    SpaceGrotesk_700Bold,
  });
  const [fontWaitExpired, setFontWaitExpired] = useState(false);

  useEffect(() => {
    const timer = setTimeout(() => {
      setFontWaitExpired(true);
    }, 1500);
    return () => clearTimeout(timer);
  }, []);

  useEffect(() => {
    if (fontError && __DEV__) {
      console.warn('Custom font loading fell back to system font:', fontError);
    }
  }, [fontError]);

  useEffect(() => {
    if (fontsLoaded || fontError || fontWaitExpired) {
      SplashScreen.hideAsync().catch(() => {});
    }
  }, [fontError, fontWaitExpired, fontsLoaded]);

  if (!fontsLoaded && !fontError && !fontWaitExpired) {
    return null;
  }

  return (
    <GestureHandlerRootView style={{ flex: 1, width: '100%' }}>
      <SafeAreaProvider initialMetrics={initialWindowMetrics} style={{ flex: 1 }}>
        <AppProvider>
          <RootShell />
        </AppProvider>
      </SafeAreaProvider>
    </GestureHandlerRootView>
  );
}
