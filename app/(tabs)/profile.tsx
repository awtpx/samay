import React, { useState } from 'react';
import {
  Platform,
  Pressable,
  ScrollView,
  Switch,
  Text,
  View,
} from 'react-native';
import { SafeAreaView } from 'react-native-safe-area-context';
import * as DocumentPicker from 'expo-document-picker';
import * as FileSystem from 'expo-file-system/legacy';
import { router } from 'expo-router';
import {
  BellRing,
  BookOpenCheck,
  ChevronRight,
  Clock,
  Cloud,
  CloudOff,
  HardDriveDownload,
  KeyRound,
  LogOut,
  Moon,
  Palette,
  RefreshCw,
  Sparkles,
  Sunrise,
  Volume2,
} from 'lucide-react-native';
import { NOTIFICATION_SOUND_OPTIONS } from '@/lib/network';
import { AppHeader } from '@/components/AppHeader';
import {
  ClockTimePickerModal,
  formatHHMM12h,
} from '@/components/ClockTimePickerModal';
import { useApp } from '@/context/AppContext';
import { previewNotificationSound } from '@/lib/notifications';
import { fonts } from '@/theme/tokens';

export default function ProfileScreen() {
  const {
    tokens,
    role,
    deadlines,
    assets,
    classSubjects: subjects,
    courseAlerts,
    toggleCourseAlert,
    setAllCourseAlerts,
    reminderPrefs,
    toggleReminderPref,
    updateReminderPrefs,
    sendMorningBriefingPreview,
    focusMinutes,
    installedAppVersion,
    installedOtaPatchLabel,
    pendingApkUpdate,
    startApkUpdateInstall,
    sendTestPhoneAlert,
    openBatteryWhitelistSettings,
    reliabilityStatus,
    checkingOtaPatch,
    checkForOtaPatch,
    openReliabilityPrompt,
    refreshReliabilityStatus,
    isAuthenticated,
    session,
    profile,
    rooms,
    roomMembers,
    syncStatus,
    syncMessage,
    signOut,
    refreshRemoteData,
    showErrorPopup,
  } = useApp();

  const completedDeadlines = deadlines.filter((d) => d.completed).length;
  const totalAssetMb = assets.reduce((sum, a) => sum + a.sizeMb, 0);
  const allCoursesEnabled =
    subjects.length > 0 &&
    subjects.every((course) => courseAlerts[course.code] !== false);
  const QUIET_PRESETS = [
    { label: '10 PM – 6 AM', start: '22:00', end: '06:00' },
    { label: '11 PM – 7 AM', start: '23:00', end: '07:00' },
    { label: '12 AM – 7 AM', start: '00:00', end: '07:00' },
  ];
  const DIGEST_PRESETS = [
    { label: '7:00 AM', hhmm: '07:00' },
    { label: '7:30 AM', hhmm: '07:30' },
    { label: '8:00 AM', hhmm: '08:00' },
    { label: '9:00 AM', hhmm: '09:00' },
  ];
  const [timePickerTarget, setTimePickerTarget] = useState<
    'quietStart' | 'quietEnd' | 'digest' | null
  >(null);
  const isAdmin = role === 'admin';
  const isCrFaculty = role === 'cr_faculty';
  const isOfflineCacheMode =
    syncStatus === 'error' &&
    Boolean(syncMessage?.toLowerCase().includes('offline'));

  const myRoom = profile.roomId
    ? rooms.find((r) => r.id === profile.roomId) ?? null
    : null;
  const myMemberRecord = profile.id
    ? roomMembers.find((m) => m.id === profile.id) ?? null
    : null;
  const sameRoomMember = profile.roomId
    ? roomMembers.find(
        (m) => m.roomId === profile.roomId && (m.roomName || m.roomCode)
      ) ?? null
    : null;
  const resolvedRoomName =
    myRoom?.roomName ??
    myMemberRecord?.roomName ??
    sameRoomMember?.roomName ??
    profile.roomName;
  const resolvedRoomCode =
    myRoom?.secretCode ??
    myMemberRecord?.roomCode ??
    sameRoomMember?.roomCode ??
    profile.roomCode;
  const profileMetaLine = [
    profile.rollNumber,
    resolvedRoomName,
    resolvedRoomCode ? `Room ${resolvedRoomCode}` : 'No Room Assigned',
  ]
    .filter(Boolean)
    .join(' • ');

  const initials =
    profile.fullName
      .split(' ')
      .filter(Boolean)
      .slice(0, 2)
      .map((p) => p[0]?.toUpperCase() ?? '')
      .join('') || 'AH';

  return (
    <SafeAreaView
      edges={['top']}
      style={{ flex: 1, backgroundColor: tokens.canvas }}
    >
      <AppHeader title="Profile" />

      <ScrollView
        contentContainerStyle={{
          padding: 16,
          paddingBottom: 112,
          gap: 14,
        }}
        showsVerticalScrollIndicator={false}
      >
        {/* Admin & CR / Faculty Panel Console Card */}
        {(isAdmin || isCrFaculty) && (
          <Pressable
            onPress={() => router.push('/admin')}
            style={({ pressed }) => ({
              backgroundColor: tokens.heroBg,
              borderRadius: tokens.mode === 'dark' ? 20 : 16,
              borderWidth: 1,
              borderColor: tokens.heroBorder,
              padding: 14,
              flexDirection: 'row',
              alignItems: 'center',
              justifyContent: 'space-between',
              gap: 12,
              overflow: 'hidden',
              opacity: pressed ? 0.9 : 1,
            })}
          >
            <View style={{ flexDirection: 'row', alignItems: 'center', gap: 12, flex: 1 }}>
              <View
                style={{
                  width: 36,
                  height: 36,
                  borderRadius: tokens.mode === 'dark' ? 18 : 11,
                  backgroundColor: tokens.heroChipBg,
                  alignItems: 'center',
                  justifyContent: 'center',
                }}
              >
                <KeyRound size={17} color={tokens.heroText} />
              </View>
              <Text
                style={{
                  flex: 1,
                  fontFamily: fonts.bodyBold,
                  fontSize: 14.5,
                  color: tokens.heroText,
                }}
              >
                {isAdmin ? 'Admin Console' : 'CR Dashboard'}
              </Text>
            </View>
            <ChevronRight size={18} color={tokens.heroText} />
          </Pressable>
        )}

        {/* Compact Cloud Sync & Account Bar */}
        <View
          style={{
            backgroundColor: tokens.surface,
            borderRadius: 16,
            borderWidth: 1,
            borderColor:
              isOfflineCacheMode
                ? tokens.status.dueSoon.border
                : syncStatus === 'error'
                ? tokens.status.urgent.border
                : tokens.surfaceBorder,
            paddingHorizontal: 14,
            paddingVertical: 12,
          }}
        >
          <View
            style={{
              flexDirection: 'row',
              alignItems: 'center',
              justifyContent: 'space-between',
              gap: 10,
            }}
          >
            <View style={{ flexDirection: 'row', alignItems: 'center', gap: 10, flex: 1 }}>
              <View
                style={{
                  width: 32,
                  height: 32,
                  borderRadius: 10,
                  backgroundColor:
                    syncStatus === 'synced'
                      ? tokens.status.completed.bg
                      : isOfflineCacheMode
                      ? tokens.status.dueSoon.bg
                      : syncStatus === 'error'
                      ? tokens.status.urgent.bg
                      : tokens.accentSoft,
                  alignItems: 'center',
                  justifyContent: 'center',
                }}
              >
                {session && !isOfflineCacheMode ? (
                  <Cloud
                    size={16}
                    color={
                      syncStatus === 'error'
                        ? tokens.status.urgent.text
                        : syncStatus === 'synced'
                        ? tokens.status.completed.text
                        : tokens.accent
                    }
                  />
                ) : (
                  <CloudOff
                    size={16}
                    color={
                      isOfflineCacheMode
                        ? tokens.status.dueSoon.text
                        : tokens.accent
                    }
                  />
                )}
              </View>

              <View style={{ flex: 1 }}>
                <Text
                  style={{
                    fontFamily: fonts.bodyBold,
                    fontSize: 13.5,
                    color: tokens.inkPrimary,
                  }}
                >
                  {syncStatus === 'synced'
                    ? 'Cloud Synced'
                    : syncStatus === 'syncing'
                    ? 'Syncing...'
                    : isOfflineCacheMode
                    ? 'Offline Cache Active'
                    : syncStatus === 'error'
                    ? 'Sync Error'
                    : session
                    ? 'Connected'
                    : 'Offline'}
                </Text>
                {syncStatus === 'error' && syncMessage ? (
                  <Text
                    numberOfLines={1}
                    style={{
                      fontFamily: fonts.bodyRegular,
                      fontSize: 11,
                      color: isOfflineCacheMode
                        ? tokens.status.dueSoon.text
                        : tokens.status.urgent.text,
                    }}
                  >
                    {syncMessage}
                  </Text>
                ) : null}
              </View>
            </View>

            {session || isAuthenticated ? (
              <View style={{ flexDirection: 'row', gap: 6 }}>
                <Pressable
                  onPress={refreshRemoteData}
                  accessibilityRole="button"
                  accessibilityLabel="Refresh cloud sync"
                  style={{
                    width: 34,
                    height: 34,
                    borderRadius: 10,
                    backgroundColor: tokens.chipFill,
                    alignItems: 'center',
                    justifyContent: 'center',
                  }}
                >
                  <RefreshCw size={15} color={tokens.inkPrimary} />
                </Pressable>
                <Pressable
                  onPress={async () => {
                    await signOut();
                    router.replace('/login');
                  }}
                  accessibilityRole="button"
                  accessibilityLabel="Sign out"
                  style={{
                    width: 34,
                    height: 34,
                    borderRadius: 10,
                    backgroundColor: tokens.status.urgent.bg,
                    alignItems: 'center',
                    justifyContent: 'center',
                  }}
                >
                  <LogOut size={15} color={tokens.status.urgent.text} />
                </Pressable>
              </View>
            ) : (
              <Pressable
                onPress={async () => {
                  await signOut();
                  router.replace('/login');
                }}
                style={({ pressed }) => ({
                  flexDirection: 'row',
                  alignItems: 'center',
                  gap: 5,
                  backgroundColor: tokens.status.urgent.bg,
                  paddingHorizontal: 12,
                  paddingVertical: 8,
                  borderRadius: 10,
                  opacity: pressed ? 0.85 : 1,
                })}
              >
                <LogOut size={14} color={tokens.status.urgent.text} />
                <Text
                  style={{
                    fontFamily: fonts.bodyBold,
                    fontSize: 12,
                    color: tokens.status.urgent.text,
                  }}
                >
                  Sign Out
                </Text>
              </Pressable>
            )}
          </View>
        </View>

        {/* Student Identity Card */}
        <View
          style={{
            backgroundColor: tokens.surface,
            borderRadius: 20,
            borderWidth: 1,
            borderColor: tokens.surfaceBorder,
            padding: 16,
            gap: 14,
          }}
        >
          <View style={{ flexDirection: 'row', alignItems: 'center', gap: 12 }}>
            <View
              style={{
                width: 54,
                height: 54,
                borderRadius: 18,
                backgroundColor: tokens.heroBg,
                borderWidth: 1,
                borderColor: tokens.heroBorder,
                alignItems: 'center',
                justifyContent: 'center',
              }}
            >
              <Text
                style={{
                  fontFamily: fonts.bodyBold,
                  fontSize: 19,
                  color: tokens.heroText,
                }}
              >
                {initials}
              </Text>
            </View>

            <View style={{ flex: 1, gap: 2 }}>
              <View style={{ flexDirection: 'row', alignItems: 'center', gap: 8 }}>
                <Text
                  style={{
                    fontFamily: fonts.bodyBold,
                    fontSize: 17.5,
                    color: tokens.inkPrimary,
                  }}
                >
                  {profile.fullName}
                </Text>
                <View
                  style={{
                    backgroundColor: isAdmin
                      ? tokens.heroBg
                      : isCrFaculty
                      ? tokens.accentSoft
                      : tokens.chipFill,
                    borderWidth: 1,
                    borderColor: isAdmin
                      ? tokens.heroBorder
                      : isCrFaculty
                      ? tokens.accentBorder
                      : tokens.chipBorder,
                    paddingHorizontal: 8,
                    paddingVertical: 2,
                    borderRadius: 999,
                  }}
                >
                  <Text
                    style={{
                      fontFamily: fonts.bodyBold,
                      fontSize: 10,
                      color: isAdmin
                        ? tokens.heroText
                        : isCrFaculty
                        ? tokens.accentText
                        : tokens.inkSecondary,
                    }}
                  >
                    {isAdmin
                      ? 'Admin'
                      : isCrFaculty
                      ? 'CR'
                      : 'Student'}
                  </Text>
                </View>
              </View>

              <Text
                numberOfLines={1}
                style={{
                  fontFamily: fonts.bodyRegular,
                  fontSize: 11.5,
                  color: tokens.inkMuted,
                }}
              >
                {profileMetaLine}
              </Text>
            </View>
          </View>

          {/* Compact Academic Metrics Strip */}
          <View
            style={{
              flexDirection: 'row',
              gap: 8,
              paddingTop: 12,
              borderTopWidth: 1,
              borderTopColor: tokens.divider,
            }}
          >
            <View
              style={{
                flex: 1,
                backgroundColor: tokens.chipFill,
                borderRadius: 12,
                padding: 10,
                gap: 2,
              }}
            >
              <Text
                style={{
                  fontFamily: fonts.bodyBold,
                  fontSize: 16,
                  color: tokens.inkPrimary,
                }}
              >
                {completedDeadlines}/{deadlines.length}
              </Text>
              <Text
                style={{
                  fontFamily: fonts.bodyMedium,
                  fontSize: 11,
                  color: tokens.inkMuted,
                }}
              >
                Tasks Done
              </Text>
            </View>

            <View
              style={{
                flex: 1,
                backgroundColor: tokens.status.completed.bg,
                borderRadius: 12,
                padding: 10,
                gap: 2,
              }}
            >
              <Text
                style={{
                  fontFamily: fonts.bodyBold,
                  fontSize: 16,
                  color: tokens.status.completed.text,
                }}
              >
                {assets.length} ({totalAssetMb.toFixed(1)}M)
              </Text>
              <Text
                style={{
                  fontFamily: fonts.bodyMedium,
                  fontSize: 11,
                  color: tokens.status.completed.text,
                }}
              >
                Assets
              </Text>
            </View>

            <View
              style={{
                flex: 1,
                backgroundColor: tokens.accentSoft,
                borderRadius: 12,
                padding: 10,
                gap: 2,
              }}
            >
              <Text
                style={{
                  fontFamily: fonts.bodyBold,
                  fontSize: 16,
                  color: tokens.accentText,
                }}
              >
                {focusMinutes}m
              </Text>
              <Text
                style={{
                  fontFamily: fonts.bodyMedium,
                  fontSize: 11,
                  color: tokens.accentText,
                }}
              >
                Focus Time
              </Text>
            </View>
          </View>
        </View>

        {/* Theme & Colors Customization Entry */}
        <Pressable
          onPress={() => router.push('/theme-customizer')}
          accessibilityRole="button"
          style={({ pressed }) => ({
            backgroundColor: tokens.surface,
            borderRadius: 16,
            borderWidth: 1,
            borderColor: tokens.surfaceBorder,
            paddingHorizontal: 14,
            paddingVertical: 12,
            flexDirection: 'row',
            alignItems: 'center',
            justifyContent: 'space-between',
            gap: 12,
            opacity: pressed ? 0.88 : 1,
          })}
        >
          <View style={{ flexDirection: 'row', alignItems: 'center', gap: 12, flex: 1 }}>
            <View
              style={{
                width: 36,
                height: 36,
                borderRadius: 11,
                backgroundColor: tokens.accentSoft,
                borderWidth: 1,
                borderColor: tokens.accentBorder,
                alignItems: 'center',
                justifyContent: 'center',
              }}
            >
              <Palette size={17} color={tokens.accentText} strokeWidth={2.1} />
            </View>
            <Text
              style={{
                fontFamily: fonts.bodyBold,
                fontSize: 14,
                color: tokens.inkPrimary,
              }}
            >
              Theme &amp; Colors
            </Text>
          </View>

          <View style={{ flexDirection: 'row', alignItems: 'center', gap: 6 }}>
            <View
              style={{
                width: 14,
                height: 14,
                borderRadius: 7,
                backgroundColor: tokens.canvas,
                borderWidth: 1.5,
                borderColor: tokens.surfaceBorder,
              }}
            />
            <View
              style={{
                width: 14,
                height: 14,
                borderRadius: 7,
                backgroundColor: tokens.accent,
                borderWidth: 1,
                borderColor: tokens.surfaceBorder,
              }}
            />
            <ChevronRight size={17} color={tokens.inkMuted} />
          </View>
        </Pressable>

        {/* Reminders & Updates */}
        <View
          style={{
            backgroundColor: tokens.surface,
            borderRadius: 16,
            borderWidth: 1,
            borderColor: tokens.surfaceBorder,
            padding: 14,
            gap: 10,
          }}
        >
          <View style={{ flexDirection: 'row', alignItems: 'center', gap: 8 }}>
            <Sparkles size={15} color={tokens.accentText} />
            <Text
              style={{
                fontFamily: fonts.bodyBold,
                fontSize: 14,
                color: tokens.inkPrimary,
              }}
            >
              Reminders
            </Text>
          </View>

          <View
            style={{
              flexDirection: 'row',
              alignItems: 'center',
              justifyContent: 'space-between',
              paddingVertical: 2,
            }}
          >
            <View style={{ flexDirection: 'row', alignItems: 'center', gap: 10, flex: 1 }}>
              <Clock size={15} color={tokens.status.dueSoon.text} />
              <Text
                style={{
                  fontFamily: fonts.bodyMedium,
                  fontSize: 13.5,
                  color: tokens.inkPrimary,
                }}
              >
                24h before deadline
              </Text>
            </View>
            <Switch
              value={reminderPrefs.before24h}
              onValueChange={() => toggleReminderPref('before24h')}
              trackColor={{ false: tokens.chipFill, true: tokens.accentText }}
              thumbColor="#FFFFFF"
            />
          </View>

          <View style={{ height: 1, backgroundColor: tokens.divider }} />

          <View
            style={{
              flexDirection: 'row',
              alignItems: 'center',
              justifyContent: 'space-between',
              paddingVertical: 2,
            }}
          >
            <View style={{ flexDirection: 'row', alignItems: 'center', gap: 10, flex: 1 }}>
              <BellRing size={15} color={tokens.status.urgent.text} />
              <Text
                style={{
                  fontFamily: fonts.bodyMedium,
                  fontSize: 13.5,
                  color: tokens.inkPrimary,
                }}
              >
                2h before deadline
              </Text>
            </View>
            <Switch
              value={reminderPrefs.before2h}
              onValueChange={() => toggleReminderPref('before2h')}
              trackColor={{ false: tokens.chipFill, true: tokens.accentText }}
              thumbColor="#FFFFFF"
            />
          </View>

          <View style={{ height: 1, backgroundColor: tokens.divider }} />

          <View
            style={{
              flexDirection: 'row',
              alignItems: 'center',
              justifyContent: 'space-between',
              paddingVertical: 2,
            }}
          >
            <View style={{ flexDirection: 'row', alignItems: 'center', gap: 10, flex: 1 }}>
              <HardDriveDownload size={15} color={tokens.accentText} />
              <Text
                style={{
                  fontFamily: fonts.bodyMedium,
                  fontSize: 13.5,
                  color: tokens.inkPrimary,
                }}
              >
                New asset alerts
              </Text>
            </View>
            <Switch
              value={reminderPrefs.instantAssetAlerts}
              onValueChange={() => toggleReminderPref('instantAssetAlerts')}
              trackColor={{ false: tokens.chipFill, true: tokens.accentText }}
              thumbColor="#FFFFFF"
            />
          </View>

          <View style={{ height: 1, backgroundColor: tokens.divider }} />

          {/* Quiet Hours (Do Not Disturb) */}
          <View style={{ gap: 8 }}>
            <View
              style={{
                flexDirection: 'row',
                alignItems: 'center',
                justifyContent: 'space-between',
                paddingVertical: 2,
              }}
            >
              <View style={{ flexDirection: 'row', alignItems: 'center', gap: 10, flex: 1 }}>
                <Moon size={15} color={tokens.accentText} />
                <View style={{ flex: 1 }}>
                  <Text
                    style={{
                      fontFamily: fonts.bodyMedium,
                      fontSize: 13.5,
                      color: tokens.inkPrimary,
                    }}
                  >
                    Quiet Hours (DND)
                  </Text>
                  <Text
                    style={{
                      fontFamily: fonts.bodyRegular,
                      fontSize: 11,
                      color: tokens.inkMuted,
                    }}
                  >
                    Silence alerts {formatHHMM12h(reminderPrefs.quietHoursStart, '11:00 PM')} –{' '}
                    {formatHHMM12h(reminderPrefs.quietHoursEnd, '7:00 AM')} • 10m file batching
                  </Text>
                </View>
              </View>
              <Switch
                value={Boolean(reminderPrefs.quietHoursEnabled)}
                onValueChange={() => toggleReminderPref('quietHoursEnabled')}
                trackColor={{ false: tokens.chipFill, true: tokens.accentText }}
                thumbColor="#FFFFFF"
              />
            </View>

            {reminderPrefs.quietHoursEnabled ? (
              <View style={{ gap: 8 }}>
                <View style={{ flexDirection: 'row', flexWrap: 'wrap', gap: 6 }}>
                  {QUIET_PRESETS.map((preset) => {
                    const active =
                      reminderPrefs.quietHoursStart === preset.start &&
                      reminderPrefs.quietHoursEnd === preset.end;
                    return (
                      <Pressable
                        key={preset.label}
                        onPress={() =>
                          updateReminderPrefs({
                            quietHoursStart: preset.start,
                            quietHoursEnd: preset.end,
                          })
                        }
                        accessibilityRole="button"
                        style={{
                          paddingHorizontal: 10,
                          paddingVertical: 5,
                          borderRadius: 999,
                          backgroundColor: active ? tokens.accentSoft : tokens.chipFill,
                          borderWidth: 1,
                          borderColor: active ? tokens.accentBorder : tokens.chipBorder,
                        }}
                      >
                        <Text
                          style={{
                            fontFamily: active ? fonts.bodyBold : fonts.bodyMedium,
                            fontSize: 11,
                            color: active ? tokens.accentText : tokens.inkSecondary,
                          }}
                        >
                          {preset.label}
                        </Text>
                      </Pressable>
                    );
                  })}
                </View>

                <View style={{ flexDirection: 'row', gap: 8 }}>
                  <Pressable
                    onPress={() => setTimePickerTarget('quietStart')}
                    accessibilityRole="button"
                    accessibilityLabel="Change quiet hours start time"
                    style={({ pressed }) => ({
                      flex: 1,
                      flexDirection: 'row',
                      alignItems: 'center',
                      justifyContent: 'space-between',
                      paddingHorizontal: 10,
                      paddingVertical: 7,
                      borderRadius: 10,
                      backgroundColor: tokens.inputFill,
                      borderWidth: 1,
                      borderColor: tokens.surfaceBorder,
                      opacity: pressed ? 0.78 : 1,
                    })}
                  >
                    <Text
                      style={{
                        fontFamily: fonts.bodyMedium,
                        fontSize: 11,
                        color: tokens.inkMuted,
                      }}
                    >
                      Start
                    </Text>
                    <Text
                      style={{
                        fontFamily: fonts.bodyBold,
                        fontSize: 11.5,
                        color: tokens.accentText,
                      }}
                    >
                      {formatHHMM12h(reminderPrefs.quietHoursStart, '11:00 PM')}
                    </Text>
                  </Pressable>

                  <Pressable
                    onPress={() => setTimePickerTarget('quietEnd')}
                    accessibilityRole="button"
                    accessibilityLabel="Change quiet hours end time"
                    style={({ pressed }) => ({
                      flex: 1,
                      flexDirection: 'row',
                      alignItems: 'center',
                      justifyContent: 'space-between',
                      paddingHorizontal: 10,
                      paddingVertical: 7,
                      borderRadius: 10,
                      backgroundColor: tokens.inputFill,
                      borderWidth: 1,
                      borderColor: tokens.surfaceBorder,
                      opacity: pressed ? 0.78 : 1,
                    })}
                  >
                    <Text
                      style={{
                        fontFamily: fonts.bodyMedium,
                        fontSize: 11,
                        color: tokens.inkMuted,
                      }}
                    >
                      End
                    </Text>
                    <Text
                      style={{
                        fontFamily: fonts.bodyBold,
                        fontSize: 11.5,
                        color: tokens.accentText,
                      }}
                    >
                      {formatHHMM12h(reminderPrefs.quietHoursEnd, '7:00 AM')}
                    </Text>
                  </Pressable>
                </View>
              </View>
            ) : null}
          </View>

          <View style={{ height: 1, backgroundColor: tokens.divider }} />

          {/* Morning Briefing (Daily Digest) */}
          <View style={{ gap: 8 }}>
            <View
              style={{
                flexDirection: 'row',
                alignItems: 'center',
                justifyContent: 'space-between',
                paddingVertical: 2,
              }}
            >
              <View style={{ flexDirection: 'row', alignItems: 'center', gap: 10, flex: 1 }}>
                <Sunrise size={15} color={tokens.status.dueSoon.text} />
                <View style={{ flex: 1 }}>
                  <Text
                    style={{
                      fontFamily: fonts.bodyMedium,
                      fontSize: 13.5,
                      color: tokens.inkPrimary,
                    }}
                  >
                    Morning Briefing
                  </Text>
                  <Text
                    style={{
                      fontFamily: fonts.bodyRegular,
                      fontSize: 11,
                      color: tokens.inkMuted,
                    }}
                  >
                    Daily summary at {formatHHMM12h(reminderPrefs.morningDigestTime, '8:00 AM')}
                  </Text>
                </View>
              </View>
              <View style={{ flexDirection: 'row', alignItems: 'center', gap: 8 }}>
                <Pressable
                  onPress={() => {
                    void sendMorningBriefingPreview();
                  }}
                  accessibilityRole="button"
                  accessibilityLabel="Preview morning briefing"
                  style={({ pressed }) => ({
                    paddingHorizontal: 9,
                    paddingVertical: 5,
                    borderRadius: 8,
                    backgroundColor: tokens.chipFill,
                    borderWidth: 1,
                    borderColor: tokens.chipBorder,
                    opacity: pressed ? 0.78 : 1,
                  })}
                >
                  <Text
                    style={{
                      fontFamily: fonts.bodyBold,
                      fontSize: 10.5,
                      color: tokens.inkPrimary,
                    }}
                  >
                    Preview
                  </Text>
                </Pressable>
                <Switch
                  value={reminderPrefs.morningDigestEnabled !== false}
                  onValueChange={() => toggleReminderPref('morningDigestEnabled')}
                  trackColor={{ false: tokens.chipFill, true: tokens.accentText }}
                  thumbColor="#FFFFFF"
                />
              </View>
            </View>

            {reminderPrefs.morningDigestEnabled !== false ? (
              <View style={{ flexDirection: 'row', flexWrap: 'wrap', gap: 6 }}>
                {DIGEST_PRESETS.map((preset) => {
                  const active = reminderPrefs.morningDigestTime === preset.hhmm;
                  return (
                    <Pressable
                      key={preset.hhmm}
                      onPress={() =>
                        updateReminderPrefs({ morningDigestTime: preset.hhmm })
                      }
                      accessibilityRole="button"
                      style={{
                        paddingHorizontal: 10,
                        paddingVertical: 5,
                        borderRadius: 999,
                        backgroundColor: active ? tokens.accentSoft : tokens.chipFill,
                        borderWidth: 1,
                        borderColor: active ? tokens.accentBorder : tokens.chipBorder,
                      }}
                    >
                      <Text
                        style={{
                          fontFamily: active ? fonts.bodyBold : fonts.bodyMedium,
                          fontSize: 11,
                          color: active ? tokens.accentText : tokens.inkSecondary,
                        }}
                      >
                        {preset.label}
                      </Text>
                    </Pressable>
                  );
                })}
                <Pressable
                  onPress={() => setTimePickerTarget('digest')}
                  accessibilityRole="button"
                  accessibilityLabel="Choose custom morning briefing time"
                  style={({ pressed }) => ({
                    flexDirection: 'row',
                    alignItems: 'center',
                    gap: 4,
                    paddingHorizontal: 10,
                    paddingVertical: 5,
                    borderRadius: 999,
                    backgroundColor: !DIGEST_PRESETS.some(
                      (p) => p.hhmm === reminderPrefs.morningDigestTime
                    )
                      ? tokens.accentSoft
                      : tokens.chipFill,
                    borderWidth: 1,
                    borderColor: !DIGEST_PRESETS.some(
                      (p) => p.hhmm === reminderPrefs.morningDigestTime
                    )
                      ? tokens.accentBorder
                      : tokens.chipBorder,
                    opacity: pressed ? 0.78 : 1,
                  })}
                >
                  <Clock size={11} color={tokens.accentText} />
                  <Text
                    style={{
                      fontFamily: fonts.bodyBold,
                      fontSize: 11,
                      color: tokens.accentText,
                    }}
                  >
                    {DIGEST_PRESETS.some(
                      (p) => p.hhmm === reminderPrefs.morningDigestTime
                    )
                      ? 'Custom'
                      : formatHHMM12h(reminderPrefs.morningDigestTime, '8:00 AM')}
                  </Text>
                </Pressable>
              </View>
            ) : null}
          </View>

          <View style={{ height: 1, backgroundColor: tokens.divider }} />

          {/* Notification Sound Selector */}
          <View style={{ gap: 8, paddingVertical: 8 }}>
            <View style={{ flexDirection: 'row', alignItems: 'center', gap: 10 }}>
              <View
                style={{
                  width: 30,
                  height: 30,
                  borderRadius: 9,
                  backgroundColor: tokens.accentSoft,
                  alignItems: 'center',
                  justifyContent: 'center',
                }}
              >
                <Volume2 size={14} color={tokens.accentText} strokeWidth={2.2} />
              </View>
              <View style={{ flex: 1 }}>
                <Text
                  style={{
                    fontFamily: fonts.bodyMedium,
                    fontSize: 13.5,
                    color: tokens.inkPrimary,
                  }}
                >
                  Notification Sound
                </Text>
                <Text
                  style={{
                    fontFamily: fonts.bodyRegular,
                    fontSize: 11,
                    color: tokens.inkMuted,
                  }}
                >
                  Tap to customize & preview alert tone
                </Text>
              </View>
            </View>
            <View
              style={{
                flexDirection: 'row',
                flexWrap: 'wrap',
                gap: 6,
                paddingLeft: 40,
              }}
            >
              {NOTIFICATION_SOUND_OPTIONS.map((opt) => {
                const active = reminderPrefs.notificationSound === opt.id;
                return (
                  <Pressable
                    key={opt.id}
                    onPress={() => {
                      if (active) {
                        void previewNotificationSound(opt.id);
                      } else {
                        updateReminderPrefs({ notificationSound: opt.id });
                      }
                    }}
                    accessibilityRole="button"
                    accessibilityLabel={`Select ${opt.label} notification sound`}
                    style={({ pressed }) => ({
                      paddingHorizontal: 10,
                      paddingVertical: 5,
                      borderRadius: 999,
                      backgroundColor: active
                        ? tokens.accentSoft
                        : tokens.chipFill,
                      borderWidth: 1,
                      borderColor: active
                        ? tokens.accentBorder
                        : tokens.chipBorder,
                      opacity: pressed ? 0.78 : 1,
                    })}
                  >
                    <Text
                      style={{
                        fontFamily: active ? fonts.bodyBold : fonts.bodyMedium,
                        fontSize: 11,
                        color: active ? tokens.accentText : tokens.inkSecondary,
                      }}
                    >
                      {opt.label}
                    </Text>
                  </Pressable>
                );
              })}
              {(() => {
                const customActive =
                  reminderPrefs.notificationSound === 'custom' &&
                  Boolean(reminderPrefs.customSoundUri);
                const handlePickCustomSound = async () => {
                  try {
                    const result = await DocumentPicker.getDocumentAsync({
                      type: 'audio/*',
                      copyToCacheDirectory: true,
                      multiple: false,
                    });
                    if (
                      result.canceled ||
                      !result.assets ||
                      result.assets.length === 0
                    ) {
                      return;
                    }
                    const picked = result.assets[0];
                    let savedUri = picked.uri;
                    if (Platform.OS !== 'web' && FileSystem.documentDirectory) {
                      const soundsDir = `${FileSystem.documentDirectory}vuhoo-sounds/`;
                      await FileSystem.makeDirectoryAsync(soundsDir, {
                        intermediates: true,
                      });
                      const existingFiles = await FileSystem.readDirectoryAsync(
                        soundsDir
                      ).catch(() => []);
                      for (const oldFile of existingFiles) {
                        if (oldFile.startsWith('custom-alert-')) {
                          await FileSystem.deleteAsync(
                            `${soundsDir}${oldFile}`,
                            { idempotent: true }
                          ).catch(() => {});
                        }
                      }
                      const extMatch = (picked.name || '').match(/\.[a-z0-9]{2,5}$/i);
                      const ext = extMatch ? extMatch[0].toLowerCase() : '.mp3';
                      const destUri = `${soundsDir}custom-alert-${Date.now()}${ext}`;
                      await FileSystem.copyAsync({
                        from: picked.uri,
                        to: destUri,
                      });
                      const copiedInfo = await FileSystem.getInfoAsync(destUri);
                      if (!copiedInfo.exists || (copiedInfo.size ?? 0) === 0) {
                        throw new Error(
                          'Unable to save the selected audio file to device storage.'
                        );
                      }
                      savedUri = destUri;
                    }
                    updateReminderPrefs({
                      notificationSound: 'custom',
                      customSoundUri: savedUri,
                      customSoundName: picked.name || 'Custom Audio',
                    });
                  } catch (err) {
                    showErrorPopup(
                      'Audio File Error',
                      err instanceof Error && err.message
                        ? err.message
                        : 'Unable to read the selected audio file.'
                    );
                  }
                };
                return (
                  <Pressable
                    onPress={handlePickCustomSound}
                    accessibilityRole="button"
                    accessibilityLabel="Choose custom notification audio file"
                    style={({ pressed }) => ({
                      paddingHorizontal: 10,
                      paddingVertical: 5,
                      borderRadius: 999,
                      backgroundColor: customActive
                        ? tokens.accentSoft
                        : tokens.chipFill,
                      borderWidth: 1,
                      borderColor: customActive
                        ? tokens.accentBorder
                        : tokens.chipBorder,
                      opacity: pressed ? 0.78 : 1,
                    })}
                  >
                    <Text
                      numberOfLines={1}
                      style={{
                        maxWidth: 150,
                        fontFamily: customActive ? fonts.bodyBold : fonts.bodyMedium,
                        fontSize: 11,
                        color: customActive ? tokens.accentText : tokens.inkSecondary,
                      }}
                    >
                      {customActive
                        ? `Custom: ${reminderPrefs.customSoundName || 'Audio'}`
                        : 'Custom Audio...'}
                    </Text>
                  </Pressable>
                );
              })()}
            </View>
          </View>

          <View style={{ height: 1, backgroundColor: tokens.divider }} />

          {/* Compact Notifications Action Row */}
          <View style={{ gap: 8, paddingTop: 2 }}>
            <View
              style={{
                flexDirection: 'row',
                alignItems: 'center',
                justifyContent: 'space-between',
                gap: 8,
              }}
            >
              <Text
                style={{
                  fontFamily: fonts.bodyMedium,
                  fontSize: 13.5,
                  color: tokens.inkPrimary,
                }}
              >
                Phone Alerts
              </Text>
              <View style={{ flexDirection: 'row', alignItems: 'center', gap: 6 }}>
                <View
                  style={{
                    backgroundColor: reliabilityStatus?.allCriticalAllowed
                      ? tokens.status.completed.bg
                      : tokens.status.urgent.bg,
                    borderRadius: 999,
                    paddingHorizontal: 8,
                    paddingVertical: 2,
                  }}
                >
                  <Text
                    style={{
                      fontFamily: fonts.bodyBold,
                      fontSize: 10,
                      color: reliabilityStatus?.allCriticalAllowed
                        ? tokens.status.completed.text
                        : tokens.status.urgent.text,
                    }}
                  >
                    {reliabilityStatus?.allCriticalAllowed ? 'Ready' : 'Setup'}
                  </Text>
                </View>
                <Pressable
                  onPress={() => {
                    void refreshReliabilityStatus(false);
                  }}
                  hitSlop={6}
                  accessibilityRole="button"
                  accessibilityLabel="Re-check alert permissions"
                  style={({ pressed }) => ({
                    flexDirection: 'row',
                    alignItems: 'center',
                    gap: 4,
                    paddingHorizontal: 8,
                    paddingVertical: 3,
                    borderRadius: 999,
                    backgroundColor: tokens.chipFill,
                    borderWidth: 1,
                    borderColor: tokens.chipBorder,
                    opacity: pressed ? 0.75 : 1,
                  })}
                >
                  <RefreshCw size={10} color={tokens.inkSecondary} />
                  <Text
                    style={{
                      fontFamily: fonts.bodyBold,
                      fontSize: 10,
                      color: tokens.inkSecondary,
                    }}
                  >
                    Re-check
                  </Text>
                </Pressable>
              </View>
            </View>

            <View style={{ flexDirection: 'row', gap: 8 }}>
              <Pressable
                onPress={() => {
                  void sendTestPhoneAlert();
                }}
                style={({ pressed }) => ({
                  flex: 1,
                  alignItems: 'center',
                  justifyContent: 'center',
                  paddingVertical: 9,
                  borderRadius: 9,
                  backgroundColor: tokens.chipFill,
                  borderWidth: 1,
                  borderColor: tokens.chipBorder,
                  opacity: pressed ? 0.78 : 1,
                })}
              >
                <Text
                  style={{
                    fontFamily: fonts.bodyBold,
                    fontSize: 11.5,
                    color: tokens.inkPrimary,
                  }}
                >
                  Test Alert
                </Text>
              </Pressable>
              <Pressable
                onPress={() => {
                  void openReliabilityPrompt();
                }}
                style={({ pressed }) => ({
                  flex: 1,
                  alignItems: 'center',
                  justifyContent: 'center',
                  paddingVertical: 9,
                  borderRadius: 9,
                  backgroundColor: tokens.accentSoft,
                  borderWidth: 1,
                  borderColor: tokens.accentBorder,
                  opacity: pressed ? 0.78 : 1,
                })}
              >
                <Text
                  style={{
                    fontFamily: fonts.bodyBold,
                    fontSize: 11.5,
                    color: tokens.accentText,
                  }}
                >
                  Permissions
                </Text>
              </Pressable>
              <Pressable
                onPress={() => {
                  void openBatteryWhitelistSettings();
                }}
                style={({ pressed }) => ({
                  paddingHorizontal: 12,
                  alignItems: 'center',
                  justifyContent: 'center',
                  paddingVertical: 9,
                  borderRadius: 9,
                  backgroundColor: tokens.chipFill,
                  borderWidth: 1,
                  borderColor: tokens.chipBorder,
                  opacity: pressed ? 0.78 : 1,
                })}
              >
                <Text
                  style={{
                    fontFamily: fonts.bodyBold,
                    fontSize: 11.5,
                    color: tokens.inkPrimary,
                  }}
                >
                  Settings
                </Text>
              </Pressable>
            </View>
          </View>

          <View style={{ height: 1, backgroundColor: tokens.divider }} />

          {/* Compact App Update Row */}
          <View
            style={{
              flexDirection: 'row',
              alignItems: 'center',
              justifyContent: 'space-between',
              gap: 10,
              paddingTop: 2,
            }}
          >
            <View style={{ flex: 1, gap: 2 }}>
              <View style={{ flexDirection: 'row', alignItems: 'center', gap: 8 }}>
                <Text
                  style={{
                    fontFamily: fonts.bodyMedium,
                    fontSize: 13.5,
                    color: tokens.inkPrimary,
                  }}
                >
                  App Updates
                </Text>
                <Text
                  style={{
                    fontFamily: fonts.bodyMedium,
                    fontSize: 11,
                    color: tokens.inkMuted,
                  }}
                >
                  APK v{installedAppVersion}
                </Text>
              </View>
              {installedOtaPatchLabel ? (
                <Text
                  numberOfLines={1}
                  style={{
                    fontFamily: fonts.bodyMedium,
                    fontSize: 10.5,
                    color: tokens.inkMuted,
                  }}
                >
                  Active OTA patch: {installedOtaPatchLabel}
                </Text>
              ) : null}
            </View>
            {pendingApkUpdate ? (
              <Pressable
                onPress={() => {
                  void startApkUpdateInstall(pendingApkUpdate);
                }}
                style={({ pressed }) => ({
                  paddingHorizontal: 11,
                  paddingVertical: 7,
                  borderRadius: 9,
                  backgroundColor: tokens.accent,
                  opacity: pressed ? 0.85 : 1,
                })}
              >
                <Text
                  style={{
                    fontFamily: fonts.bodyBold,
                    fontSize: 11.5,
                    color: tokens.accentInk,
                  }}
                >
                  Install {pendingApkUpdate.versionLabel}
                </Text>
              </Pressable>
            ) : (
              <Pressable
                disabled={checkingOtaPatch}
                onPress={() => {
                  void checkForOtaPatch(true);
                }}
                style={({ pressed }) => ({
                  paddingHorizontal: 11,
                  paddingVertical: 7,
                  borderRadius: 9,
                  backgroundColor: tokens.accentSoft,
                  borderWidth: 1,
                  borderColor: tokens.accentBorder,
                  opacity: checkingOtaPatch || pressed ? 0.72 : 1,
                })}
              >
                <Text
                  style={{
                    fontFamily: fonts.bodyBold,
                    fontSize: 11.5,
                    color: tokens.accentText,
                  }}
                >
                  {checkingOtaPatch ? 'Checking...' : 'Check Update'}
                </Text>
              </Pressable>
            )}
          </View>
        </View>

        {/* Course Notification Toggles */}
        <View
          style={{
            backgroundColor: tokens.surface,
            borderRadius: 16,
            borderWidth: 1,
            borderColor: tokens.surfaceBorder,
            padding: 14,
            gap: 10,
          }}
        >
          <View
            style={{
              flexDirection: 'row',
              alignItems: 'center',
              justifyContent: 'space-between',
              gap: 8,
            }}
          >
            <View style={{ flexDirection: 'row', alignItems: 'center', gap: 8 }}>
              <BookOpenCheck size={15} color={tokens.accentText} />
              <Text
                style={{
                  fontFamily: fonts.bodyBold,
                  fontSize: 14,
                  color: tokens.inkPrimary,
                }}
              >
                Course Alerts
              </Text>
            </View>
            {subjects.length > 0 && (
              <Pressable
                onPress={() => setAllCourseAlerts(!allCoursesEnabled)}
                accessibilityRole="button"
                accessibilityLabel={
                  allCoursesEnabled
                    ? 'Mute all course alerts'
                    : 'Enable all course alerts'
                }
                style={({ pressed }) => ({
                  paddingHorizontal: 10,
                  paddingVertical: 4,
                  borderRadius: 999,
                  backgroundColor: allCoursesEnabled
                    ? tokens.chipFill
                    : tokens.accentSoft,
                  borderWidth: 1,
                  borderColor: allCoursesEnabled
                    ? tokens.chipBorder
                    : tokens.accentBorder,
                  opacity: pressed ? 0.78 : 1,
                })}
              >
                <Text
                  style={{
                    fontFamily: fonts.bodyBold,
                    fontSize: 11,
                    color: allCoursesEnabled
                      ? tokens.inkSecondary
                      : tokens.accentText,
                  }}
                >
                  {allCoursesEnabled ? 'Mute All' : 'Enable All'}
                </Text>
              </Pressable>
            )}
          </View>

          {subjects.map((course, idx) => {
            const enabled = courseAlerts[course.code] !== false;
            return (
              <React.Fragment
                key={course.id || `${course.roomId ?? 'global'}-${course.code}`}
              >
                {idx > 0 && (
                  <View style={{ height: 1, backgroundColor: tokens.divider }} />
                )}
                <View
                  style={{
                    flexDirection: 'row',
                    alignItems: 'center',
                    justifyContent: 'space-between',
                    paddingVertical: 2,
                  }}
                >
                  <View
                    style={{
                      flex: 1,
                      flexDirection: 'row',
                      alignItems: 'center',
                      gap: 8,
                    }}
                  >
                    <View
                      style={{
                        backgroundColor: tokens.chipFill,
                        paddingHorizontal: 7,
                        paddingVertical: 2,
                        borderRadius: 6,
                      }}
                    >
                      <Text
                        style={{
                          fontFamily: fonts.bodyBold,
                          fontSize: 10,
                          color: tokens.inkPrimary,
                        }}
                      >
                        {course.code}
                      </Text>
                    </View>
                    <Text
                      numberOfLines={1}
                      style={{
                        flex: 1,
                        fontFamily: fonts.bodyMedium,
                        fontSize: 13,
                        color: tokens.inkPrimary,
                      }}
                    >
                      {course.subject}
                    </Text>
                  </View>

                  <Switch
                    value={enabled}
                    onValueChange={() => toggleCourseAlert(course.code)}
                    trackColor={{ false: tokens.chipFill, true: tokens.accentText }}
                    thumbColor="#FFFFFF"
                  />
                </View>
              </React.Fragment>
            );
          })}
        </View>
      </ScrollView>

      <ClockTimePickerModal
        visible={timePickerTarget !== null}
        title={
          timePickerTarget === 'quietStart'
            ? 'Quiet Hours Start'
            : timePickerTarget === 'quietEnd'
            ? 'Quiet Hours End'
            : 'Morning Briefing Time'
        }
        subtitle={
          timePickerTarget === 'quietStart'
            ? 'Silence non-urgent alerts starting at'
            : timePickerTarget === 'quietEnd'
            ? 'Resume normal notifications at'
            : 'Receive your daily deadline & file digest at'
        }
        valueHHMM={
          timePickerTarget === 'quietStart'
            ? reminderPrefs.quietHoursStart
            : timePickerTarget === 'quietEnd'
            ? reminderPrefs.quietHoursEnd
            : reminderPrefs.morningDigestTime
        }
        presets={
          timePickerTarget === 'quietStart'
            ? [
                { label: '9:30 PM', hhmm: '21:30' },
                { label: '10:00 PM', hhmm: '22:00' },
                { label: '11:00 PM', hhmm: '23:00' },
                { label: '12:00 AM', hhmm: '00:00' },
              ]
            : timePickerTarget === 'quietEnd'
            ? [
                { label: '6:00 AM', hhmm: '06:00' },
                { label: '6:30 AM', hhmm: '06:30' },
                { label: '7:00 AM', hhmm: '07:00' },
                { label: '8:00 AM', hhmm: '08:00' },
              ]
            : DIGEST_PRESETS
        }
        onClose={() => setTimePickerTarget(null)}
        onSave={(nextHHMM) => {
          if (timePickerTarget === 'quietStart') {
            updateReminderPrefs({ quietHoursStart: nextHHMM });
          } else if (timePickerTarget === 'quietEnd') {
            updateReminderPrefs({ quietHoursEnd: nextHHMM });
          } else if (timePickerTarget === 'digest') {
            updateReminderPrefs({ morningDigestTime: nextHHMM });
          }
          setTimePickerTarget(null);
        }}
      />
    </SafeAreaView>
  );
}
