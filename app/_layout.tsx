import '../global.css';
import '@/lib/backgroundSync';
import AsyncStorage from '@react-native-async-storage/async-storage';
import React, { useEffect, useState } from 'react';
import { Platform, Pressable, Text, View } from 'react-native';
import {
  type ErrorBoundaryProps,
  router,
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
import { AppProvider, useApp } from '@/context/AppContext';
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
    authReady,
    isAuthenticated,
    session,
    shouldShowUpdateScreen,
  } = useApp();
  const segments = useSegments();
  const isAdminRoute = segments[0] === 'admin';

  useEffect(() => {
    if (!authReady) return;
    const firstSegment = segments[0];
    const onAuthRoute =
      firstSegment === 'login' || firstSegment === 'register';

    if (shouldShowUpdateScreen && firstSegment !== 'app-update') {
      router.push('/app-update');
    } else if (
      !session &&
      !isAuthenticated &&
      !onAuthRoute &&
      firstSegment !== 'app-update'
    ) {
      router.replace('/login');
    } else if ((session || isAuthenticated) && onAuthRoute) {
      router.replace('/(tabs)');
    }
  }, [authReady, isAuthenticated, session, segments, shouldShowUpdateScreen]);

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
          <Stack.Screen name="(tabs)" options={{ headerShown: false }} />
          <Stack.Screen name="login" options={{ headerShown: false }} />
          <Stack.Screen name="register" options={{ headerShown: false }} />
          <Stack.Screen name="admin" options={{ headerShown: false }} />
          <Stack.Screen name="attendance" options={{ headerShown: false }} />
          <Stack.Screen name="room-chat" options={{ headerShown: false }} />
          <Stack.Screen name="theme-customizer" options={{ headerShown: false }} />
          <Stack.Screen
            name="app-update"
            options={{ headerShown: false, gestureEnabled: false }}
          />
        </Stack>
        <CreateActionSheet />
        <DocumentPreviewModal />
        <PatchUpdateModal />
        <OtaPatchModal />
        <AdminBroadcastModal />
        <ReliabilityPermissionModal />
        <StatusPopupModal />
        <ToastBanner />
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
