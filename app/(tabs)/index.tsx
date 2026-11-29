import React, { memo, useCallback, useEffect, useMemo, useState } from 'react';
import {
  AppState,
  Pressable,
  RefreshControl,
  ScrollView,
  SectionList,
  Text,
  View,
} from 'react-native';
import { SafeAreaView } from 'react-native-safe-area-context';
import { AlarmClock, CalendarPlus, Check, Trash2 } from 'lucide-react-native';
import { AppHeader } from '@/components/AppHeader';
import { HomeAttendanceWidget } from '@/components/attendance/HomeAttendanceWidget';
import { ProgressPieChart } from '@/components/ProgressPieChart';
import {
  CartoonBooksBuddy,
  CartoonStudyOwl,
} from '@/components/StudyIllustrations';
import {
  DeadlineItem,
  SubjectFilter,
} from '@/constants/mockData';
import { useApp, useThemeState } from '@/context/AppContext';
import {
  contrastRatio,
  getContrastingTextColor,
  TABULAR_NUMS,
} from '@/theme/tokens';
import { triggerSelectionHaptic } from '@/utils/haptics';
import { exportDeadlinesToCalendar } from '@/utils/icsExport';
import {
  formatCountdown,
  formatDueTimestamp,
  getDeadlineUrgency,
} from '@/utils/time';

const MinimalDeadlineRow = memo(function MinimalDeadlineRow({
  item,
  now,
  onToggle,
  onDelete,
}: {
  item: DeadlineItem;
  now: number;
  onToggle: (id: string) => void;
  onDelete?: (id: string) => void;
}) {
  const { tokens, fonts } = useThemeState();
  const urgency = getDeadlineUrgency(item.dueAt, item.completed, now);
  const countdownText = formatCountdown(item.dueAt, now);
  const dueTimestamp = formatDueTimestamp(item.dueAt, now);

  const statusStyle =
    urgency === 'completed'
      ? tokens.status.completed
      : urgency === 'urgent'
      ? tokens.status.urgent
      : urgency === 'dueSoon'
      ? tokens.status.dueSoon
      : {
          text: tokens.accentText,
          bg: tokens.accentSoft,
          border: tokens.accentBorder,
        };

  return (
    <View
      style={{
        backgroundColor: tokens.surface,
        borderRadius: 12,
        borderWidth: 1,
        borderColor: tokens.surfaceBorder,
        paddingHorizontal: 14,
        paddingVertical: 12,
        flexDirection: 'row',
        alignItems: 'center',
        gap: 12,
        opacity: item.completed ? 0.65 : 1,
      }}
    >
      <Pressable
        onPress={() => onToggle(item.id)}
        accessibilityRole="checkbox"
        accessibilityState={{ checked: item.completed }}
        hitSlop={10}
        style={({ pressed }) => ({
          width: 22,
          height: 22,
          borderRadius: 6,
          alignItems: 'center',
          justifyContent: 'center',
          backgroundColor: item.completed
            ? tokens.status.completed.text
            : 'transparent',
          borderWidth: item.completed ? 0 : 1.75,
          borderColor:
            urgency === 'urgent'
              ? tokens.status.urgent.text
              : tokens.inkMuted,
          transform: [{ scale: pressed ? 0.9 : 1 }],
        })}
      >
        {item.completed && <Check size={13} color={tokens.accentInk} strokeWidth={3} />}
      </Pressable>

      <View style={{ flex: 1, gap: 3 }}>
        <Text
          numberOfLines={1}
          style={{
            fontFamily: fonts.bodyBold,
            fontSize: 14.5,
            lineHeight: 20,
            letterSpacing: -0.2,
            color: tokens.inkPrimary,
            textDecorationLine: item.completed ? 'line-through' : 'none',
          }}
        >
          {item.title}
        </Text>
        <Text
          style={{
            fontFamily: fonts.bodyMedium,
            fontSize: 12,
            lineHeight: 16,
            color: tokens.inkMuted,
            ...TABULAR_NUMS,
          }}
        >
          {item.courseCode} • {dueTimestamp}
        </Text>
      </View>

      <View
        style={{
          backgroundColor: statusStyle.bg,
          borderColor: statusStyle.border,
          borderWidth: 1,
          paddingHorizontal: 9,
          paddingVertical: 4,
          borderRadius: 999,
        }}
      >
        <Text
          style={{
            fontFamily: fonts.monoMedium,
            fontSize: 10.5,
            lineHeight: 14,
            color: statusStyle.text,
            ...TABULAR_NUMS,
          }}
        >
          {item.completed ? 'Done' : countdownText}
        </Text>
      </View>

      {onDelete && (
        <Pressable
          onPress={() => onDelete(item.id)}
          accessibilityLabel={`Delete ${item.title}`}
          hitSlop={8}
          style={({ pressed }) => ({
            width: 28,
            height: 28,
            borderRadius: 8,
            backgroundColor: tokens.status.urgent.bg,
            borderWidth: 1,
            borderColor: tokens.status.urgent.border,
            alignItems: 'center',
            justifyContent: 'center',
            opacity: pressed ? 0.75 : 1,
          })}
        >
          <Trash2 size={13} color={tokens.status.urgent.text} />
        </Pressable>
      )}
    </View>
  );
});

export default function DeadlinesScreen() {
  const {
    tokens,
    fonts,
    role,
    searchQuery,
    deadlines,
    classSubjects: subjects,
    toggleDeadlineComplete,
    deleteDeadline,
    refreshRemoteData,
    profile,
    showToast,
    showErrorPopup,
  } = useApp();
  const isAdmin = role === 'admin';
  const [refreshing, setRefreshing] = useState(false);
  const [exportingIcs, setExportingIcs] = useState(false);

  const subjectFilters = useMemo<SubjectFilter[]>(() => {
    const names = ['All', ...subjects.map((s) => s.subject)];
    if (deadlines.some((d) => d.subject === 'General') && !names.includes('General')) {
      names.push('General');
    }
    return names;
  }, [deadlines, subjects]);

  const [selectedSubject, setSelectedSubject] = useState<SubjectFilter>('All');
  const [now, setNow] = useState(() => Date.now());

  useEffect(() => {
    const timer = setInterval(() => {
      if (AppState.currentState === 'active') {
        setNow(Date.now());
      }
    }, 60_000);
    const sub = AppState.addEventListener('change', (state) => {
      if (state === 'active') {
        setNow(Date.now());
      }
    });
    return () => {
      clearInterval(timer);
      sub.remove();
    };
  }, []);

  const filteredDeadlines = useMemo(() => {
    const q = searchQuery.trim().toLowerCase();
    return deadlines.filter((d) => {
      if (d.dueAt <= now) return false;
      const matchSubject =
        selectedSubject === 'All' || d.subject === selectedSubject;
      const matchSearch =
        !q ||
        d.title.toLowerCase().includes(q) ||
        d.subject.toLowerCase().includes(q) ||
        d.courseCode.toLowerCase().includes(q);
      return matchSubject && matchSearch;
    });
  }, [deadlines, now, selectedSubject, searchQuery]);

  // Nearest deadlines sorted strictly first (ascending by dueAt)
  const upcomingSorted = useMemo(
    () =>
      [...filteredDeadlines]
        .filter((d) => !d.completed)
        .sort((a, b) => a.dueAt - b.dueAt),
    [filteredDeadlines]
  );

  const completedList = useMemo(
    () =>
      [...filteredDeadlines]
        .filter((d) => d.completed)
        .sort((a, b) => b.dueAt - a.dueAt),
    [filteredDeadlines]
  );

  const heroDeadline = upcomingSorted[0] ?? null;
  const totalCount = filteredDeadlines.length;
  const completedCount = completedList.length;
  const urgentCount = useMemo(
    () =>
      upcomingSorted.filter(
        (d) => getDeadlineUrgency(d.dueAt, false, now) === 'urgent'
      ).length,
    [upcomingSorted, now]
  );

  const heroUrgency = heroDeadline
    ? getDeadlineUrgency(heroDeadline.dueAt, heroDeadline.completed, now)
    : 'completed';

  const handleRefresh = useCallback(async () => {
    setRefreshing(true);
    try {
      setNow(Date.now());
      await refreshRemoteData();
    } finally {
      setRefreshing(false);
    }
  }, [refreshRemoteData]);

  const handleExportCalendar = useCallback(async () => {
    if (exportingIcs) return;
    triggerSelectionHaptic();
    setExportingIcs(true);
    try {
      const res = await exportDeadlinesToCalendar(
        filteredDeadlines,
        profile.roomName
      );
      if (res.error) {
        showErrorPopup('Calendar Export', res.error);
      } else {
        showToast(
          `Exported ${res.exportedCount} upcoming ${
            res.exportedCount === 1 ? 'deadline' : 'deadlines'
          } (.ics).`
        );
      }
    } finally {
      setExportingIcs(false);
    }
  }, [exportingIcs, filteredDeadlines, profile.roomName, showErrorPopup, showToast]);

  const sections = useMemo(() => {
    const list: { key: 'upcoming' | 'completed'; title: string; countLabel?: string; data: DeadlineItem[] }[] = [];
    if (upcomingSorted.length > 0) {
      list.push({
        key: 'upcoming',
        title: 'Upcoming',
        data: upcomingSorted,
      });
    }
    if (completedList.length > 0) {
      list.push({
        key: 'completed',
        title: 'Completed',
        countLabel: `${completedList.length} done`,
        data: completedList,
      });
    }
    return list;
  }, [completedList, upcomingSorted]);

  const heroDoneBg = useMemo(
    () =>
      contrastRatio(tokens.heroBg, tokens.accent) >= 2.2
        ? tokens.accent
        : tokens.heroText,
    [tokens.accent, tokens.heroBg, tokens.heroText]
  );

  const heroDoneInk = useMemo(
    () => getContrastingTextColor(heroDoneBg),
    [heroDoneBg]
  );

  const heroCountdownStyle =
    heroUrgency === 'urgent' ? tokens.status.urgent : tokens.status.dueSoon;

  const listHeader = useMemo(
    () => (
    <View style={{ paddingBottom: 6 }}>
      {/* Minimal Subject Filter Pills */}
      <ScrollView
        horizontal
        showsHorizontalScrollIndicator={false}
        contentContainerStyle={{
          paddingHorizontal: 16,
          paddingTop: 12,
          paddingBottom: 8,
          gap: 8,
        }}
      >
        {subjectFilters.map((subject) => {
          const active = selectedSubject === subject;
          return (
            <Pressable
              key={subject}
              onPress={() => {
                triggerSelectionHaptic();
                setSelectedSubject(subject);
              }}
              style={({ pressed }) => ({
                height: 30,
                paddingHorizontal: 12,
                alignItems: 'center',
                justifyContent: 'center',
                borderRadius: 999,
                backgroundColor: active ? tokens.inkPrimary : tokens.surface,
                borderWidth: 1,
                borderColor: active ? tokens.inkPrimary : tokens.surfaceBorder,
                opacity: pressed ? 0.85 : 1,
              })}
            >
              <Text
                style={{
                  fontFamily: active ? fonts.bodyBold : fonts.bodyMedium,
                  fontSize: 12,
                  color: active ? tokens.canvas : tokens.inkSecondary,
                }}
              >
                {subject}
              </Text>
            </Pressable>
          );
        })}
      </ScrollView>

      <View style={{ paddingHorizontal: 16, gap: 12, marginTop: 4 }}>
          {/* Vercel Geist Hero "Next Up" Card */}
          <View
            style={{
              backgroundColor: tokens.heroBg,
              borderRadius: 12,
              borderWidth: 1,
              borderColor: tokens.heroBorder,
              padding: 16,
              paddingLeft: 18,
              gap: 12,
              overflow: 'hidden',
            }}
          >
            {/* 3px Left Accent Indicator Bar */}
            <View
              pointerEvents="none"
              style={{
                position: 'absolute',
                left: 0,
                top: 0,
                bottom: 0,
                width: 3,
                backgroundColor:
                  heroUrgency === 'urgent'
                    ? tokens.status.urgent.text
                    : tokens.accentText,
              }}
            />
            {heroDeadline ? (
              <>
                <View
                  style={{
                    flexDirection: 'row',
                    alignItems: 'center',
                    justifyContent: 'space-between',
                    gap: 8,
                  }}
                >
                  <View
                    style={{
                      flexShrink: 1,
                      backgroundColor: tokens.heroChipBg,
                      paddingHorizontal: 8,
                      paddingVertical: 4,
                      borderRadius: 6,
                    }}
                  >
                    <Text
                      numberOfLines={1}
                      style={{
                        fontFamily: fonts.monoMedium,
                        fontSize: 10.5,
                        lineHeight: 14,
                        letterSpacing: 0.5,
                        color: tokens.heroText,
                      }}
                    >
                      NEXT UP • {heroDeadline.courseCode}
                    </Text>
                  </View>

                  <View
                    style={{
                      flexDirection: 'row',
                      alignItems: 'center',
                      gap: 5,
                      backgroundColor: heroCountdownStyle.bg,
                      borderColor: heroCountdownStyle.border,
                      borderWidth: 1,
                      paddingHorizontal: 9,
                      paddingVertical: 4,
                      borderRadius: 999,
                    }}
                  >
                    <AlarmClock
                      size={12}
                      color={heroCountdownStyle.text}
                    />
                    <Text
                      style={{
                        fontFamily: fonts.monoMedium,
                        fontSize: 11.5,
                        lineHeight: 14,
                        color: heroCountdownStyle.text,
                        ...TABULAR_NUMS,
                      }}
                    >
                      {formatCountdown(heroDeadline.dueAt, now)}
                    </Text>
                  </View>
                </View>

                <Text
                  numberOfLines={2}
                  style={{
                    fontFamily: fonts.displayBold,
                    fontSize: 19,
                    lineHeight: 25,
                    letterSpacing: -0.45,
                    color: tokens.heroText,
                  }}
                >
                  {heroDeadline.title}
                </Text>

                <View
                  style={{
                    flexDirection: 'row',
                    alignItems: 'center',
                    justifyContent: 'space-between',
                    gap: 8,
                    paddingTop: 10,
                    borderTopWidth: 1,
                    borderTopColor: tokens.heroBorder,
                  }}
                >
                  <Text
                    numberOfLines={1}
                    style={{
                      flex: 1,
                      flexShrink: 1,
                      fontFamily: fonts.bodyMedium,
                      fontSize: 12,
                      color: tokens.heroSubtext,
                      ...TABULAR_NUMS,
                    }}
                  >
                    Due {formatDueTimestamp(heroDeadline.dueAt, now)}
                  </Text>

                  <View style={{ flexDirection: 'row', alignItems: 'center', gap: 8 }}>
                    {(isAdmin ||
                      (role === 'cr_faculty' &&
                        Boolean(
                          heroDeadline.roomId &&
                            heroDeadline.roomId === profile.roomId
                        ))) && (
                      <Pressable
                        onPress={() => deleteDeadline(heroDeadline.id)}
                        accessibilityLabel={`Delete ${heroDeadline.title}`}
                        style={({ pressed }) => ({
                          width: 30,
                          height: 30,
                          borderRadius: 8,
                          backgroundColor: tokens.status.urgent.bg,
                          borderWidth: 1,
                          borderColor: tokens.status.urgent.border,
                          alignItems: 'center',
                          justifyContent: 'center',
                          opacity: pressed ? 0.8 : 1,
                        })}
                      >
                        <Trash2 size={13.5} color={tokens.status.urgent.text} />
                      </Pressable>
                    )}

                    <Pressable
                      onPress={() => toggleDeadlineComplete(heroDeadline.id)}
                      style={({ pressed }) => ({
                        flexDirection: 'row',
                        alignItems: 'center',
                        gap: 5,
                        backgroundColor: heroDoneBg,
                        borderWidth: 1,
                        borderColor:
                          heroDoneInk === '#090D0A'
                            ? 'rgba(9, 13, 10, 0.14)'
                            : 'rgba(255, 255, 255, 0.18)',
                        paddingHorizontal: 13,
                        paddingVertical: 7,
                        borderRadius: 999,
                        opacity: pressed ? 0.85 : 1,
                      })}
                    >
                      <Check
                        size={13}
                        color={heroDoneInk}
                        strokeWidth={2.6}
                      />
                      <Text
                        style={{
                          fontFamily: fonts.bodyBold,
                          fontSize: 12,
                          color: heroDoneInk,
                        }}
                      >
                        Done
                      </Text>
                    </Pressable>
                  </View>
                </View>
              </>
            ) : (
              <View style={{ alignItems: 'center', paddingVertical: 8, gap: 6 }}>
                <CartoonStudyOwl size={80} invertedOnHero />
                <Text
                  style={{
                    fontFamily: fonts.displaySemiBold,
                    fontSize: 17,
                    lineHeight: 22,
                    letterSpacing: -0.35,
                    color: tokens.heroText,
                  }}
                >
                  All Caught Up
                </Text>
              </View>
            )}
          </View>

          {/* Progress Pie Graph */}
          <ProgressPieChart
            completedCount={completedCount}
            urgentCount={urgentCount}
            totalCount={totalCount}
          />

          {/* CUE Attendance Snapshot */}
          <HomeAttendanceWidget />

          {/* One-Tap Calendar Export (.ics) */}
          {upcomingSorted.length > 0 && (
            <Pressable
              onPress={() => {
                void handleExportCalendar();
              }}
              disabled={exportingIcs}
              accessibilityRole="button"
              accessibilityLabel="Export upcoming deadlines to calendar"
              style={({ pressed }) => ({
                backgroundColor: tokens.surface,
                borderRadius: 12,
                borderWidth: 1,
                borderColor: tokens.surfaceBorder,
                paddingHorizontal: 14,
                paddingVertical: 11,
                flexDirection: 'row',
                alignItems: 'center',
                justifyContent: 'space-between',
                gap: 10,
                opacity: exportingIcs || pressed ? 0.8 : 1,
              })}
            >
              <View style={{ flexDirection: 'row', alignItems: 'center', gap: 10, flex: 1 }}>
                <View
                  style={{
                    width: 32,
                    height: 32,
                    borderRadius: 8,
                    backgroundColor: tokens.accentSoft,
                    borderWidth: 1,
                    borderColor: tokens.accentBorder,
                    alignItems: 'center',
                    justifyContent: 'center',
                  }}
                >
                  <CalendarPlus size={15} color={tokens.accentText} strokeWidth={2} />
                </View>
                <View style={{ flex: 1 }}>
                  <Text
                    style={{
                      fontFamily: fonts.displaySemiBold,
                      fontSize: 13.5,
                      lineHeight: 18,
                      letterSpacing: -0.15,
                      color: tokens.inkPrimary,
                    }}
                  >
                    Sync to Calendar (.ics)
                  </Text>
                  <Text
                    numberOfLines={1}
                    style={{
                      fontFamily: fonts.bodyRegular,
                      fontSize: 11.5,
                      lineHeight: 16,
                      color: tokens.inkMuted,
                    }}
                  >
                    Export {upcomingSorted.length} upcoming{' '}
                    {upcomingSorted.length === 1 ? 'deadline' : 'deadlines'} with 2h reminders
                  </Text>
                </View>
              </View>
              <View
                style={{
                  backgroundColor: tokens.chipFill,
                  borderRadius: 999,
                  paddingHorizontal: 10,
                  paddingVertical: 5,
                  borderWidth: 1,
                  borderColor: tokens.chipBorder,
                }}
              >
                <Text
                  style={{
                    fontFamily: fonts.bodyBold,
                    fontSize: 11,
                    color: tokens.inkPrimary,
                  }}
                >
                  {exportingIcs ? 'Exporting...' : 'Export'}
                </Text>
              </View>
            </Pressable>
          )}
      </View>
    </View>
    ),
    [
      completedCount,
      deleteDeadline,
      exportingIcs,
      fonts,
      handleExportCalendar,
      heroCountdownStyle,
      heroDeadline,
      heroDoneBg,
      heroDoneInk,
      heroUrgency,
      isAdmin,
      now,
      profile.roomId,
      role,
      selectedSubject,
      subjectFilters,
      toggleDeadlineComplete,
      tokens,
      totalCount,
      upcomingSorted.length,
      urgentCount,
    ]
  );

  const keyExtractor = useCallback((item: DeadlineItem) => item.id, []);

  const renderSectionHeader = useCallback(
    ({
      section,
    }: {
      section: { title: string; countLabel?: string };
    }) => (
      <View
        style={{
          paddingHorizontal: 16,
          paddingTop: 10,
          paddingBottom: 8,
          flexDirection: 'row',
          alignItems: 'center',
          justifyContent: 'space-between',
        }}
      >
        <Text
          style={{
            fontFamily: fonts.displaySemiBold,
            fontSize: 15,
            lineHeight: 20,
            letterSpacing: -0.25,
            color: tokens.inkPrimary,
          }}
        >
          {section.title}
        </Text>
        {section.countLabel ? (
          <Text
            style={{
              fontFamily: fonts.monoRegular,
              fontSize: 11.5,
              color: tokens.status.completed.text,
              ...TABULAR_NUMS,
            }}
          >
            {section.countLabel}
          </Text>
        ) : null}
      </View>
    ),
    [fonts.displaySemiBold, fonts.monoRegular, tokens.inkPrimary, tokens.status.completed.text]
  );

  const renderDeadlineItem = useCallback(
    ({ item }: { item: DeadlineItem }) => {
      const canDeleteItem =
        isAdmin ||
        (role === 'cr_faculty' &&
          Boolean(item.roomId && item.roomId === profile.roomId));
      return (
        <View style={{ paddingHorizontal: 16, marginBottom: 8 }}>
          <MinimalDeadlineRow
            item={item}
            now={now}
            onToggle={toggleDeadlineComplete}
            onDelete={canDeleteItem ? deleteDeadline : undefined}
          />
        </View>
      );
    },
    [deleteDeadline, isAdmin, now, profile.roomId, role, toggleDeadlineComplete]
  );

  return (
    <SafeAreaView
      edges={['top']}
      style={{ flex: 1, backgroundColor: tokens.canvas }}
    >
      <AppHeader title="Deadlines" />

      <SectionList
        sections={sections}
        keyExtractor={keyExtractor}
        ListHeaderComponent={listHeader}
        stickySectionHeadersEnabled={false}
        showsVerticalScrollIndicator={false}
        initialNumToRender={10}
        maxToRenderPerBatch={10}
        windowSize={7}
        removeClippedSubviews
        contentContainerStyle={{
          paddingBottom: 112,
        }}
        refreshControl={
          <RefreshControl
            refreshing={refreshing}
            onRefresh={handleRefresh}
            tintColor={tokens.accentText}
          />
        }
        renderSectionHeader={renderSectionHeader}
        renderItem={renderDeadlineItem}
        ListEmptyComponent={
          <View style={{ paddingHorizontal: 16, marginTop: 8 }}>
            <View
              style={{
                backgroundColor: tokens.surface,
                borderRadius: 12,
                borderWidth: 1,
                borderColor: tokens.surfaceBorder,
                padding: 20,
                alignItems: 'center',
                gap: 8,
              }}
            >
              <CartoonBooksBuddy size={76} />
              <Text
                style={{
                  fontFamily: fonts.displayBold,
                  fontSize: 14.5,
                  color: tokens.inkPrimary,
                }}
              >
                No Deadlines
              </Text>
            </View>
          </View>
        }
      />
    </SafeAreaView>
  );
}
