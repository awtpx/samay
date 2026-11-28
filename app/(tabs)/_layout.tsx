import React from 'react';
import { Platform, Pressable, StyleSheet, Text, View } from 'react-native';
import { Tabs } from 'expo-router';
import { BlurView } from 'expo-blur';
import { useSafeAreaInsets } from 'react-native-safe-area-context';
import { CalendarClock, FolderOpen, Plus, UserCheck, Users } from 'lucide-react-native';
import { useApp } from '@/context/AppContext';
import { fonts } from '@/theme/tokens';
import { triggerSelectionHaptic } from '@/utils/haptics';

type TabBarProps = Parameters<
  NonNullable<React.ComponentProps<typeof Tabs>['tabBar']>
>[0];

function FloatingTabBar({
  state,
  descriptors,
  emitter,
  navigateToTab,
}: TabBarProps) {
  const { themeMode, tokens, openCreateSheet, canPublish } = useApp();
  const insets = useSafeAreaInsets();
  const bottomPad = Math.max(insets.bottom, 10);

  const renderTabButton = (routeIndex: number) => {
    const route = state.routes[routeIndex];
    if (!route) return null;
    const { options } = descriptors[route.key];
    const isFocused = state.index === routeIndex;
    const label =
      typeof options.tabBarLabel === 'string'
        ? options.tabBarLabel
        : options.title ?? route.name;

    const onPress = () => {
      triggerSelectionHaptic();
      const event = emitter.emit({
        type: 'tabPress',
        target: route.key,
        canPreventDefault: true,
      });

      if (!isFocused && !event.defaultPrevented) {
        navigateToTab(route.key);
      }
    };

    const color = isFocused ? tokens.accentText : tokens.inkMuted;
    const IconComponent =
      route.name === 'index'
        ? CalendarClock
        : route.name === 'assets'
        ? FolderOpen
        : route.name === 'members'
        ? Users
        : UserCheck;

    return (
      <Pressable
        key={route.key}
        onPress={onPress}
        accessibilityRole="button"
        accessibilityState={isFocused ? { selected: true } : {}}
        style={({ pressed }) => ({
          flex: 1,
          alignItems: 'center',
          justifyContent: 'center',
          paddingVertical: 6,
          opacity: pressed ? 0.75 : 1,
        })}
      >
        <View
          style={{
            paddingHorizontal: 12,
            paddingVertical: 4,
            borderRadius: 999,
            backgroundColor: isFocused ? tokens.accentSoft : 'transparent',
          }}
        >
          <IconComponent
            size={20}
            color={color}
            strokeWidth={isFocused ? 2.3 : 1.9}
          />
        </View>
        <Text
          numberOfLines={1}
          adjustsFontSizeToFit
          minimumFontScale={0.85}
          style={{
            fontFamily: isFocused ? fonts.bodyBold : fonts.bodyMedium,
            fontSize: 10,
            color,
            marginTop: 2,
          }}
        >
          {label}
        </Text>
      </Pressable>
    );
  };

  const activeRouteName = state.routes[state.index]?.name;

  return (
    <View
      style={{
        position: 'absolute',
        left: 0,
        right: 0,
        bottom: 0,
      }}
      pointerEvents="box-none"
    >
      <View
        style={{
          borderTopWidth: 1,
          borderTopColor: tokens.tabBarBorder,
          overflow: 'visible',
        }}
      >
        {/* Frosted Blur Backdrop (iOS native blur, crisp solid translucent fallback on Android/Web) */}
        {Platform.OS === 'ios' ? (
          <BlurView
            intensity={75}
            tint={themeMode === 'dark' ? 'dark' : 'light'}
            style={StyleSheet.absoluteFill}
          />
        ) : null}
        <View
          style={[
            StyleSheet.absoluteFill,
            {
              backgroundColor: tokens.tabBarBg,
              opacity: Platform.OS === 'ios' ? 0.85 : 0.96,
            },
          ]}
        />

        <View
          style={{
            flexDirection: 'row',
            alignItems: 'center',
            paddingHorizontal: 6,
            paddingTop: 6,
            paddingBottom: bottomPad,
          }}
        >
          {renderTabButton(
            state.routes.findIndex((r) => r.name === 'index')
          )}
          {renderTabButton(
            state.routes.findIndex((r) => r.name === 'assets')
          )}

          {/* Raised Primary Action (+) Button (Admin or CR / Faculty only) */}
          {canPublish && (
            <View style={{ alignItems: 'center', justifyContent: 'center', width: 64 }}>
              <Pressable
                onPress={() =>
                  openCreateSheet(activeRouteName === 'assets' ? 'asset' : 'deadline')
                }
                accessibilityRole="button"
                accessibilityLabel="Create deadline or upload asset"
                style={({ pressed }) => ({
                  width: 52,
                  height: 52,
                  borderRadius: 26,
                  marginTop: -24,
                  backgroundColor: tokens.accent,
                  alignItems: 'center',
                  justifyContent: 'center',
                  borderWidth: 3,
                  borderColor: tokens.canvas,
                  shadowColor: tokens.accent,
                  shadowOpacity: 0.38,
                  shadowRadius: 10,
                  shadowOffset: { width: 0, height: 5 },
                  elevation: 8,
                  transform: [{ scale: pressed ? 0.94 : 1 }],
                })}
              >
                <Plus size={25} color={tokens.accentInk} strokeWidth={2.6} />
              </Pressable>
              <Text
                numberOfLines={1}
                adjustsFontSizeToFit
                minimumFontScale={0.85}
                style={{
                  fontFamily: fonts.bodyBold,
                  fontSize: 10,
                  color: tokens.accentText,
                  marginTop: 2,
                }}
              >
                Post
              </Text>
            </View>
          )}

          {renderTabButton(
            state.routes.findIndex((r) => r.name === 'members')
          )}
          {renderTabButton(
            state.routes.findIndex((r) => r.name === 'profile')
          )}
        </View>
      </View>
    </View>
  );
}

export default function TabsLayout() {
  return (
    <Tabs
      tabBar={(props) => <FloatingTabBar {...props} />}
      screenOptions={{
        headerShown: false,
      }}
    >
      <Tabs.Screen
        name="index"
        options={{
          title: 'Deadlines',
          tabBarLabel: 'Deadlines',
        }}
      />
      <Tabs.Screen
        name="assets"
        options={{
          title: 'Assets',
          tabBarLabel: 'Assets',
        }}
      />
      <Tabs.Screen
        name="members"
        options={{
          title: 'Members',
          tabBarLabel: 'Members',
        }}
      />
      <Tabs.Screen
        name="profile"
        options={{
          title: 'Profile',
          tabBarLabel: 'Profile',
        }}
      />
    </Tabs>
  );
}
