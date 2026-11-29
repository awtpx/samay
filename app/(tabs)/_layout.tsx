import React from 'react';
import { Platform, Pressable, StyleSheet, Text, View } from 'react-native';
import { Tabs } from 'expo-router';
import { BlurView } from 'expo-blur';
import { useSafeAreaInsets } from 'react-native-safe-area-context';
import { CalendarClock, FolderOpen, Plus, UserCheck, Users } from 'lucide-react-native';
import { useApp } from '@/context/AppContext';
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
  const { fonts, themeMode, tokens, openCreateSheet, canPublish } = useApp();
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

    const color = isFocused ? tokens.inkPrimary : tokens.inkMuted;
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
          paddingVertical: 5,
          opacity: pressed ? 0.72 : 1,
        })}
      >
        <View
          style={{
            paddingHorizontal: 10,
            paddingVertical: 3,
            borderRadius: 8,
            backgroundColor: isFocused ? tokens.chipFill : 'transparent',
            alignItems: 'center',
            justifyContent: 'center',
          }}
        >
          <IconComponent
            size={19}
            color={color}
            strokeWidth={isFocused ? 2.15 : 1.65}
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
        left: 14,
        right: 14,
        bottom: bottomPad,
      }}
      pointerEvents="box-none"
    >
      <View
        style={{
          borderWidth: 1,
          borderColor: tokens.tabBarBorder,
          borderRadius: 18,
          overflow: 'hidden',
        }}
      >
        {/* Frosted Blur Backdrop */}
        {Platform.OS === 'ios' ? (
          <BlurView
            intensity={65}
            tint={themeMode === 'dark' ? 'dark' : 'light'}
            style={StyleSheet.absoluteFill}
          />
        ) : null}
        <View
          style={[
            StyleSheet.absoluteFill,
            {
              backgroundColor: tokens.tabBarBg,
              opacity: Platform.OS === 'ios' ? 0.78 : 0.94,
            },
          ]}
        />

        <View
          style={{
            flexDirection: 'row',
            alignItems: 'center',
            paddingHorizontal: 8,
            paddingVertical: 6,
          }}
        >
          {renderTabButton(
            state.routes.findIndex((r) => r.name === 'index')
          )}
          {renderTabButton(
            state.routes.findIndex((r) => r.name === 'assets')
          )}

          {/* Compact Inline Action (+) Button (Admin or CR / Faculty only) */}
          {canPublish && (
            <View style={{ alignItems: 'center', justifyContent: 'center', width: 50 }}>
              <Pressable
                onPress={() =>
                  openCreateSheet(activeRouteName === 'assets' ? 'asset' : 'deadline')
                }
                accessibilityRole="button"
                accessibilityLabel="Create deadline or upload asset"
                style={({ pressed }) => ({
                  width: 36,
                  height: 36,
                  borderRadius: 10,
                  backgroundColor: tokens.inkPrimary,
                  alignItems: 'center',
                  justifyContent: 'center',
                  transform: [{ scale: pressed ? 0.93 : 1 }],
                })}
              >
                <Plus size={18} color={tokens.canvas} strokeWidth={2.3} />
              </Pressable>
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
