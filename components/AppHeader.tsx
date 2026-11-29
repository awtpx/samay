import React from 'react';
import { Pressable, Text, TextInput, View } from 'react-native';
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

  const isAdmin = role === 'admin';
  const isCrFaculty = role === 'cr_faculty';
  const hasPublishRights = isAdmin || isCrFaculty;

  return (
    <View
      style={{
        backgroundColor: tokens.canvas,
        paddingHorizontal: 16,
        paddingTop: 10,
        paddingBottom: 10,
        borderBottomWidth: 1,
        borderBottomColor: tokens.divider,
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
              backgroundColor: tokens.accentSoft,
              borderColor: tokens.accentBorder,
              borderWidth: 1,
              paddingHorizontal: 10,
              paddingVertical: 4,
              borderRadius: 999,
            }}
          >
            <Text
              numberOfLines={1}
              style={{
                flexShrink: 1,
                fontFamily: fonts.bodyBold,
                fontSize: 10,
                letterSpacing: 0.3,
                color: tokens.accentText,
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
            gap: 8,
            flexShrink: 0,
          }}
        >
          {/* Role Pill */}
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
              paddingHorizontal: 10,
              paddingVertical: 5,
              borderRadius: 999,
              backgroundColor: isAdmin
                ? tokens.heroBg
                : isCrFaculty
                ? tokens.accent
                : tokens.chipFill,
              borderWidth: 1,
              borderColor: isAdmin
                ? tokens.heroBorder
                : isCrFaculty
                ? tokens.accent
                : tokens.chipBorder,
              opacity: pressed ? 0.85 : 1,
            })}
          >
            {isAdmin ? (
              <KeyRound size={12} color={tokens.heroText} strokeWidth={2.2} />
            ) : hasPublishRights ? (
              <ShieldCheck size={13} color={tokens.accentInk} strokeWidth={2.2} />
            ) : (
              <GraduationCap
                size={13}
                color={tokens.inkSecondary}
                strokeWidth={2.1}
              />
            )}
            <Text
              style={{
                fontFamily: fonts.bodyBold,
                fontSize: 11.5,
                color: isAdmin
                  ? tokens.heroText
                  : isCrFaculty
                  ? tokens.accentInk
                  : tokens.inkPrimary,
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
              width: 32,
              height: 32,
              borderRadius: 16,
              alignItems: 'center',
              justifyContent: 'center',
              backgroundColor: isSearchOpen
                ? tokens.accentSoft
                : themeMode === 'dark'
                ? tokens.surface
                : tokens.chipFill,
              borderWidth: 1,
              borderColor: isSearchOpen
                ? tokens.accentBorder
                : themeMode === 'dark'
                ? tokens.surfaceBorder
                : tokens.chipBorder,
              opacity: pressed ? 0.8 : 1,
            })}
          >
            {isSearchOpen ? (
              <X size={15} color={tokens.accentText} strokeWidth={2.2} />
            ) : (
              <Search size={15} color={tokens.inkSecondary} strokeWidth={2.1} />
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
              width: 32,
              height: 32,
              borderRadius: 16,
              alignItems: 'center',
              justifyContent: 'center',
              backgroundColor:
                themeMode === 'dark' ? tokens.surface : tokens.chipFill,
              borderWidth: 1,
              borderColor:
                themeMode === 'dark' ? tokens.surfaceBorder : tokens.chipBorder,
              opacity: pressed ? 0.8 : 1,
            })}
          >
            {themeMode === 'dark' ? (
              <Sun size={15} color={tokens.accentText} strokeWidth={2.1} />
            ) : (
              <Moon size={15} color={tokens.inkSecondary} strokeWidth={2.1} />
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
          <SamayLogo size={28} />
          <Text
            numberOfLines={1}
            style={{
              flex: 1,
              flexShrink: 1,
              fontFamily: fonts.bodyBold,
              fontSize: 23,
              letterSpacing: -0.4,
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
              fontSize: 12,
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
            backgroundColor: tokens.inputFill,
            borderRadius: 12,
            borderWidth: 1,
            borderColor: tokens.surfaceBorder,
            paddingHorizontal: 12,
            height: 44,
            gap: 8,
          }}
        >
          <Search size={15} color={tokens.inkMuted} strokeWidth={2} />
          <TextInput
            value={searchQuery}
            onChangeText={setSearchQuery}
            placeholder="Search courses, deadlines, PDFs..."
            placeholderTextColor={tokens.inkMuted}
            autoFocus
            style={{
              flex: 1,
              fontFamily: fonts.bodyRegular,
              fontSize: 13.5,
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
