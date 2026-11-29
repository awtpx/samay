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
  HardDriveDownload,
  KeyRound,
  LogOut,
  Moon,
  Palette,
  RefreshCw,
  Sparkles,
  Type,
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
import { FONT_PRESETS } from '@/theme/tokens';

export default function ProfileScreen() {
  const {
    tokens,
    fonts,
    fontPreset,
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
    profile,
    rooms,
    roomMembers,
    signOut,
    showErrorPopup,
  } = useApp();

  const completedDeadlines = deadlines.filter((d) => d.completed).length;
  const activeFontMeta =
    FONT_PRESETS.find((item) => item.id === fontPreset) ?? FONT_PRESETS[0];
  const totalAssetMb = assets.reduce((sum, a) => sum + a.sizeMb, 0);
  const allCoursesEnabled =
    subjects.length > 0 &&
    subjects.every((course) => courseAlerts[course.code] !== false);
  const QUIET_PRESETS = [
    { label: '10 PM – 6 AM', start: '22:00', end: '06:00' },
    { label: '11 PM – 7 AM', start: '23:00', end: '07:00' },
    { label: '12 AM – 7 AM', start: '00:00', end: '07:00' },
  ];
  const [timePickerTarget, setTimePickerTarget] = useState<
    'quietStart' | 'quietEnd' | null
  >(null);
  const isAdmin = role === 'admin';
  const isCrFaculty = role === 'cr_faculty';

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
          paddingBottom: 128,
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
              borderRadius: 12,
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
                  width: 34,
                  height: 34,
                  borderRadius: 9,
                  backgroundColor: tokens.heroChipBg,
                  alignItems: 'center',
                  justifyContent: 'center',
                }}
              >
                <KeyRound size={16} color={tokens.heroText} />
              </View>
              <Text
                style={{
                  flex: 1,
                  fontFamily: fonts.displaySemiBold,
                  fontSize: 14.5,
                  color: tokens.heroText,
                }}
              >
                {isAdmin ? 'Admin Console' : 'CR Dashboard'}
              </Text>
            </View>
            <ChevronRight size={17} color={tokens.heroText} />
          </Pressable>
        )}

        {/* Student Identity Card */}
        <View
          style={{
            backgroundColor: tokens.surface,
            borderRadius: 12,
            borderWidth: 1,
            borderColor: tokens.surfaceBorder,
            padding: 16,
            gap: 14,
          }}
        >
          <View style={{ flexDirection: 'row', alignItems: 'center', gap: 12 }}>
            <View
              style={{
                width: 48,
                height: 48,
                borderRadius: 12,
                backgroundColor: tokens.inkPrimary,
                alignItems: 'center',
                justifyContent: 'center',
              }}
            >
              <Text
                style={{
                  fontFamily: fonts.displayBold,
                  fontSize: 17,
                  color: tokens.canvas,
                }}
              >
                {initials}
              </Text>
            </View>

            <View style={{ flex: 1, minWidth: 0, gap: 2 }}>
              <View style={{ flexDirection: 'row', alignItems: 'center', gap: 8 }}>
                <Text
                  numberOfLines={2}
                  style={{
                    flexShrink: 1,
                    fontFamily: fonts.displayBold,
                    fontSize: 17,
                    letterSpacing: -0.3,
                    color: tokens.inkPrimary,
                  }}
                >
                  {profile.fullName}
                </Text>
                <View
                  style={{
                    flexShrink: 0,
                    backgroundColor: isAdmin
                      ? tokens.inkPrimary
                      : isCrFaculty
                      ? tokens.accentSoft
                      : tokens.chipFill,
                    borderWidth: 1,
                    borderColor: isAdmin
                      ? tokens.inkPrimary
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
                        ? tokens.canvas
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
                borderWidth: 1,
                borderColor: tokens.chipBorder,
                borderRadius: 10,
                padding: 10,
                gap: 2,
              }}
            >
              <Text
                style={{
                  fontFamily: fonts.monoMedium,
                  fontSize: 15.5,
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
                borderWidth: 1,
                borderColor: tokens.status.completed.border,
                borderRadius: 10,
                padding: 10,
                gap: 2,
              }}
            >
              <Text
                style={{
                  fontFamily: fonts.monoMedium,
                  fontSize: 15.5,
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
          </View>
        </View>

        {/* Theme & Colors Customization Entry */}
        <Pressable
          onPress={() => router.push('/theme-customizer')}
          accessibilityRole="button"
          style={({ pressed }) => ({
            backgroundColor: tokens.surface,
            borderRadius: 12,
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
                width: 34,
                height: 34,
                borderRadius: 9,
                backgroundColor: tokens.accentSoft,
                borderWidth: 1,
                borderColor: tokens.accentBorder,
                alignItems: 'center',
                justifyContent: 'center',
              }}
            >
              <Palette size={16} color={tokens.accentText} strokeWidth={2} />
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

        {/* App Font Customization Entry */}
        <Pressable
          testID="open-font-customizer"
          onPress={() => router.push('/font-customizer' as never)}
          accessibilityRole="button"
          accessibilityLabel="Customize app font style"
          style={({ pressed }) => ({
            backgroundColor: tokens.surface,
            borderRadius: 12,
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
                width: 34,
                height: 34,
                borderRadius: 9,
                backgroundColor: tokens.accentSoft,
                borderWidth: 1,
                borderColor: tokens.accentBorder,
                alignItems: 'center',
                justifyContent: 'center',
              }}
            >
              <Type size={16} color={tokens.accentText} strokeWidth={2} />
            </View>
            <View style={{ flex: 1 }}>
              <Text
                style={{
                  fontFamily: fonts.bodyBold,
                  fontSize: 14,
                  color: tokens.inkPrimary,
                }}
              >
                Font Style
              </Text>
              <Text
                numberOfLines={1}
                style={{
                  fontFamily: fonts.bodyRegular,
                  fontSize: 11.5,
                  color: tokens.inkMuted,
                }}
              >
                {activeFontMeta.label}
              </Text>
            </View>
          </View>
          <ChevronRight size={17} color={tokens.inkMuted} />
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
                      const soundsDir = `${FileSystem.documentDirectory}samay-sounds/`;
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
        <Pressable
          testID="profile-sign-out-button"
          onPress={async () => {
            await signOut();
          }}
          accessibilityRole="button"
          accessibilityLabel="Sign out"
          style={({ pressed }) => ({
            backgroundColor: tokens.status.urgent.bg,
            borderRadius: 12,
            borderWidth: 1,
            borderColor: tokens.status.urgent.border,
            paddingHorizontal: 16,
            paddingVertical: 13,
            flexDirection: 'row',
            alignItems: 'center',
            justifyContent: 'center',
            gap: 8,
            opacity: pressed ? 0.85 : 1,
          })}
        >
          <LogOut size={16} color={tokens.status.urgent.text} />
          <Text
            style={{
              fontFamily: fonts.bodyBold,
              fontSize: 14,
              color: tokens.status.urgent.text,
            }}
          >
            Sign Out
          </Text>
        </Pressable>
      </ScrollView>

      <ClockTimePickerModal
        visible={timePickerTarget !== null}
        title={
          timePickerTarget === 'quietStart'
            ? 'Quiet Hours Start'
            : 'Quiet Hours End'
        }
        subtitle={
          timePickerTarget === 'quietStart'
            ? 'Silence non-urgent alerts starting at'
            : 'Resume normal notifications at'
        }
        valueHHMM={
          timePickerTarget === 'quietStart'
            ? reminderPrefs.quietHoursStart
            : reminderPrefs.quietHoursEnd
        }
        presets={
          timePickerTarget === 'quietStart'
            ? [
                { label: '9:30 PM', hhmm: '21:30' },
                { label: '10:00 PM', hhmm: '22:00' },
                { label: '11:00 PM', hhmm: '23:00' },
                { label: '12:00 AM', hhmm: '00:00' },
              ]
            : [
                { label: '6:00 AM', hhmm: '06:00' },
                { label: '6:30 AM', hhmm: '06:30' },
                { label: '7:00 AM', hhmm: '07:00' },
                { label: '8:00 AM', hhmm: '08:00' },
              ]
        }
        onClose={() => setTimePickerTarget(null)}
        onSave={(nextHHMM) => {
          if (timePickerTarget === 'quietStart') {
            updateReminderPrefs({ quietHoursStart: nextHHMM });
          } else if (timePickerTarget === 'quietEnd') {
            updateReminderPrefs({ quietHoursEnd: nextHHMM });
          }
          setTimePickerTarget(null);
        }}
      />
    </SafeAreaView>
  );
}
