import React, { useState } from 'react';
import { Pressable, StyleSheet, Text, TextInput, View } from 'react-native';
import { router } from 'expo-router';
import {
  GraduationCap,
  KeyRound,
  Moon,
  Search,
  ShieldCheck,
  Sun,
  X,
} from 'lucide-react-native';
import { NetworkStatusDot } from '@/components/NetworkStatusDot';
import { SamayLogo } from '@/components/SamayLogo';
import { useApp } from '@/context/AppContext';

interface AppHeaderProps {
  title: string;
  subtitle?: string;
}

export function AppHeader({ title, subtitle }: AppHeaderProps) {
  const {
    themeMode,
    tokens,
    fonts,
    toggleTheme,
    role,
    searchQuery,
    setSearchQuery,
    isSearchOpen,
    toggleSearch,
    profile,
  } = useApp();

  const [searchFocused, setSearchFocused] = useState(false);

  const isAdmin = role === 'admin';
  const isCrFaculty = role === 'cr_faculty';
  const hasPublishRights = isAdmin || isCrFaculty;

  return (
    <View
      style={{
        backgroundColor: tokens.canvas,
        paddingHorizontal: 16,
        paddingTop: 8,
        paddingBottom: 10,
        borderBottomWidth: StyleSheet.hairlineWidth,
        borderBottomColor: tokens.surfaceBorder,
      }}
    >
      {/* Top Meta Row */}
      <View
        style={{
          flexDirection: 'row',
          alignItems: 'center',
          justifyContent: 'space-between',
          gap: 8,
          marginBottom: 8,
        }}
      >
        <View
          style={{
            flexShrink: 1,
            flexDirection: 'row',
            alignItems: 'center',
            gap: 8,
          }}
        >
          <NetworkStatusDot size={9} />
          <Pressable
            onPress={() => {
              if (hasPublishRights) router.push('/admin');
            }}
            style={{
              flexShrink: 1,
              flexDirection: 'row',
              alignItems: 'center',
              gap: 6,
              backgroundColor: tokens.surface,
              borderColor: tokens.surfaceBorder,
              borderWidth: 1,
              paddingHorizontal: 9,
              paddingVertical: 3.5,
              borderRadius: 6,
            }}
          >
            <Text
              numberOfLines={1}
              style={{
                flexShrink: 1,
                fontFamily: fonts.monoMedium,
                fontSize: 10,
                lineHeight: 14,
                letterSpacing: 0.4,
                color: tokens.inkSecondary,
              }}
            >
              {profile.semesterBadge}
            </Text>
          </Pressable>
        </View>

        <View
          style={{
            flexDirection: 'row',
            alignItems: 'center',
            gap: 7,
            flexShrink: 0,
          }}
        >
          {/* Role Chip */}
          <Pressable
            onPress={() => {
              if (hasPublishRights) {
                router.push('/admin');
              }
            }}
            disabled={!hasPublishRights}
            accessibilityRole="button"
            style={({ pressed }) => ({
              flexDirection: 'row',
              alignItems: 'center',
              gap: 5,
              paddingHorizontal: 9,
              paddingVertical: 4.5,
              borderRadius: 6,
              backgroundColor: hasPublishRights
                ? tokens.inkPrimary
                : tokens.surface,
              borderWidth: 1,
              borderColor: hasPublishRights
                ? tokens.inkPrimary
                : tokens.surfaceBorder,
              opacity: pressed ? 0.85 : 1,
            })}
          >
            {isAdmin ? (
              <KeyRound size={11.5} color={tokens.canvas} strokeWidth={2.1} />
            ) : hasPublishRights ? (
              <ShieldCheck size={12} color={tokens.canvas} strokeWidth={2.1} />
            ) : (
              <GraduationCap
                size={12}
                color={tokens.inkSecondary}
                strokeWidth={1.9}
              />
            )}
            <Text
              style={{
                fontFamily: fonts.bodyBold,
                fontSize: 11,
                lineHeight: 15,
                color: hasPublishRights ? tokens.canvas : tokens.inkSecondary,
              }}
            >
              {isAdmin ? 'Admin' : isCrFaculty ? 'CR' : 'Student'}
            </Text>
          </Pressable>

          {/* Search Toggle */}
          <Pressable
            onPress={toggleSearch}
            accessibilityRole="button"
            accessibilityLabel={isSearchOpen ? 'Close search' : 'Open search'}
            style={({ pressed }) => ({
              width: 30,
              height: 30,
              borderRadius: 8,
              alignItems: 'center',
              justifyContent: 'center',
              backgroundColor: isSearchOpen
                ? tokens.inkPrimary
                : tokens.surface,
              borderWidth: 1,
              borderColor: isSearchOpen
                ? tokens.inkPrimary
                : tokens.surfaceBorder,
              opacity: pressed ? 0.8 : 1,
            })}
          >
            {isSearchOpen ? (
              <X size={14} color={tokens.canvas} strokeWidth={2} />
            ) : (
              <Search size={14} color={tokens.inkSecondary} strokeWidth={1.85} />
            )}
          </Pressable>

          {/* Theme Switcher */}
          <Pressable
            onPress={toggleTheme}
            accessibilityRole="button"
            accessibilityLabel={
              themeMode === 'dark' ? 'Switch to light theme' : 'Switch to dark theme'
            }
            style={({ pressed }) => ({
              width: 30,
              height: 30,
              borderRadius: 8,
              alignItems: 'center',
              justifyContent: 'center',
              backgroundColor: tokens.surface,
              borderWidth: 1,
              borderColor: tokens.surfaceBorder,
              opacity: pressed ? 0.8 : 1,
            })}
          >
            {themeMode === 'dark' ? (
              <Sun size={14} color={tokens.inkPrimary} strokeWidth={1.85} />
            ) : (
              <Moon size={14} color={tokens.inkSecondary} strokeWidth={1.85} />
            )}
          </Pressable>
        </View>
      </View>

      {/* Screen Title Row */}
      <View
        style={{
          flexDirection: 'row',
          alignItems: 'center',
          justifyContent: 'space-between',
          gap: 10,
        }}
      >
        <View
          style={{
            flex: 1,
            flexShrink: 1,
            flexDirection: 'row',
            alignItems: 'center',
            gap: 9,
          }}
        >
          <SamayLogo size={25} />
          <Text
            numberOfLines={1}
            style={{
              flex: 1,
              flexShrink: 1,
              fontFamily: fonts.displayBold,
              fontSize: 21,
              lineHeight: 27,
              letterSpacing: -0.5,
              color: tokens.inkPrimary,
            }}
          >
            {title}
          </Text>
        </View>
        {subtitle ? (
          <Text
            numberOfLines={1}
            style={{
              flexShrink: 0,
              fontFamily: fonts.bodyMedium,
              fontSize: 11.5,
              lineHeight: 16,
              letterSpacing: -0.1,
              color: hasPublishRights ? tokens.accentText : tokens.inkMuted,
            }}
          >
            {subtitle}
          </Text>
        ) : null}
      </View>

      {/* Collapsible Search Input */}
      {isSearchOpen && (
        <View
          style={{
            marginTop: 10,
            flexDirection: 'row',
            alignItems: 'center',
            backgroundColor: tokens.surface,
            borderRadius: 8,
            borderWidth: 1,
            borderColor: searchFocused ? tokens.inkPrimary : tokens.surfaceBorder,
            paddingHorizontal: 11,
            height: 39,
            gap: 8,
          }}
        >
          <Search size={14} color={tokens.inkMuted} strokeWidth={1.85} />
          <TextInput
            value={searchQuery}
            onChangeText={setSearchQuery}
            onFocus={() => setSearchFocused(true)}
            onBlur={() => setSearchFocused(false)}
            placeholder="Search courses, deadlines, PDFs..."
            placeholderTextColor={tokens.inkMuted}
            autoFocus
            style={{
              flex: 1,
              fontFamily: fonts.bodyRegular,
              fontSize: 13.5,
              lineHeight: 18,
              color: tokens.inkPrimary,
              paddingVertical: 0,
            }}
          />
          {searchQuery.length > 0 && (
            <Pressable
              onPress={() => setSearchQuery('')}
              hitSlop={8}
              accessibilityRole="button"
              accessibilityLabel="Clear search"
            >
              <X size={14} color={tokens.inkMuted} />
            </Pressable>
          )}
        </View>
      )}
    </View>
  );
}
