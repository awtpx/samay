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
import { AlarmClock, CalendarPlus, Check, Clock3, Trash2 } from 'lucide-react-native';
import { AppHeader } from '@/components/AppHeader';
import { HomeAttendanceWidget } from '@/components/attendance/HomeAttendanceWidget';
import { FocusSprintWidget } from '@/components/FocusSprintWidget';
import { ProgressPieChart } from '@/components/ProgressPieChart';
import {
  CartoonBooksBuddy,
  CartoonStudyOwl,
} from '@/components/StudyIllustrations';
import {
  DeadlineItem,
  SubjectFilter,
} from '@/constants/mockData';
import { useApp } from '@/context/AppContext';
import { contrastRatio, fonts, getContrastingTextColor } from '@/theme/tokens';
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
  const { tokens } = useApp();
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
        borderRadius: tokens.mode === 'dark' ? 20 : 14,
        borderWidth: 1,
        borderColor: tokens.surfaceBorder,
        paddingHorizontal: 14,
        paddingVertical: tokens.mode === 'dark' ? 13 : 12,
        flexDirection: 'row',
        alignItems: 'center',
        gap: 12,
        opacity: item.completed ? 0.68 : 1,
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
          borderRadius: tokens.mode === 'dark' ? 8 : 7,
          alignItems: 'center',
          justifyContent: 'center',
          backgroundColor: item.completed
            ? tokens.status.completed.text
            : 'transparent',
          borderWidth: item.completed ? 0 : 1.8,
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
            color: tokens.inkPrimary,
            textDecorationLine: item.completed ? 'line-through' : 'none',
          }}
        >
          {item.title}
        </Text>
        <Text
          style={{
            fontFamily: fonts.bodyMedium,
            fontSize: 11.5,
            color: tokens.inkMuted,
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
            fontFamily: fonts.bodyBold,
            fontSize: 10,
            color: statusStyle.text,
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
            width: 30,
            height: 30,
            borderRadius: 9,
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
    role,
    searchQuery,
    deadlines,
    classSubjects: subjects,
    pendingCompletionCount,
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
    }, 30_000);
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

  const isHeroUnder24h = Boolean(
    heroDeadline && heroDeadline.dueAt - now <= 24 * 60 * 60 * 1000
  );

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

  const listHeader = (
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
                paddingHorizontal: 13,
                paddingVertical: 7,
                borderRadius: 999,
                backgroundColor: active ? tokens.accent : tokens.chipFill,
                borderWidth: 1,
                borderColor: active ? tokens.accent : tokens.chipBorder,
                opacity: pressed ? 0.85 : 1,
              })}
            >
              <Text
                style={{
                  fontFamily: active ? fonts.bodyBold : fonts.bodyMedium,
                  fontSize: 12,
                  color: active ? tokens.accentInk : tokens.inkSecondary,
                }}
              >
                {subject}
              </Text>
            </Pressable>
          );
        })}
      </ScrollView>

      <View style={{ paddingHorizontal: 16, gap: 14, marginTop: 4 }}>
        {pendingCompletionCount > 0 ? (
          <View
            style={{
              backgroundColor: tokens.status.dueSoon.bg,
              borderRadius: 12,
              borderWidth: 1,
              borderColor: tokens.status.dueSoon.border,
                paddingHorizontal: 12,
                paddingVertical: 8,
                flexDirection: 'row',
                alignItems: 'center',
                gap: 8,
              }}
            >
              <Clock3 size={14} color={tokens.status.dueSoon.text} />
              <Text
                style={{
                  flex: 1,
                  fontFamily: fonts.bodyMedium,
                  fontSize: 12,
                  color: tokens.status.dueSoon.text,
                }}
              >
                {pendingCompletionCount} offline completion{' '}
                {pendingCompletionCount === 1 ? 'change' : 'changes'} cached — syncing automatically once internet is available.
              </Text>
            </View>
          ) : null}

          {/* Minimal Hero "Next Up" Card */}
          <View
            style={{
              backgroundColor: tokens.heroBg,
              borderRadius: tokens.mode === 'dark' ? 24 : 20,
              borderWidth: 1,
              borderColor: tokens.heroBorder,
              padding: 16,
              gap: 12,
              overflow: 'hidden',
            }}
          >
            {tokens.mode === 'dark' && (
              <>
                <View
                  pointerEvents="none"
                  style={{
                    position: 'absolute',
                    left: -26,
                    top: -22,
                    width: 104,
                    height: 104,
                    borderRadius: 52,
                    borderWidth: 1.5,
                    borderColor: 'rgba(255, 255, 255, 0.30)',
                    backgroundColor: 'rgba(255, 255, 255, 0.08)',
                  }}
                />
                <View
                  pointerEvents="none"
                  style={{
                    position: 'absolute',
                    right: -28,
                    bottom: -36,
                    width: 96,
                    height: 96,
                    borderRadius: 48,
                    borderWidth: 1.5,
                    borderColor: 'rgba(255, 255, 255, 0.24)',
                    backgroundColor: 'rgba(255, 255, 255, 0.06)',
                  }}
                />
              </>
            )}
            {heroDeadline ? (
              <>
                <View
                  style={{
                    flexDirection: 'row',
                    alignItems: 'center',
                    justifyContent: 'space-between',
                  }}
                >
                  <View
                    style={{
                      backgroundColor: tokens.heroChipBg,
                      paddingHorizontal: 9,
                      paddingVertical: 4,
                      borderRadius: 8,
                    }}
                  >
                    <Text
                      style={{
                        fontFamily: fonts.bodyBold,
                        fontSize: 10,
                        letterSpacing: 0.4,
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
                      backgroundColor:
                        tokens.mode === 'dark'
                          ? '#0C0F0AE8'
                          : heroUrgency === 'urgent'
                          ? '#DC262638'
                          : '#B4530938',
                      borderColor:
                        heroUrgency === 'urgent' ? '#F8717166' : '#FBBF2466',
                      borderWidth: 1,
                      paddingHorizontal: 9,
                      paddingVertical: 4,
                      borderRadius: 999,
                    }}
                  >
                    <AlarmClock
                      size={12}
                      color={heroUrgency === 'urgent' ? '#FCA5A5' : '#FCD34D'}
                    />
                    <Text
                      style={{
                        fontFamily: fonts.bodyBold,
                        fontSize: 11.5,
                        color:
                          heroUrgency === 'urgent' ? '#FECACA' : '#FDE68A',
                      }}
                    >
                      {formatCountdown(heroDeadline.dueAt, now)}
                    </Text>
                  </View>
                </View>

                <Text
                  numberOfLines={2}
                  style={{
                    fontFamily: fonts.bodyBold,
                    fontSize: 18,
                    lineHeight: 26,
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
                    paddingTop: 10,
                    borderTopWidth: 1,
                    borderTopColor: tokens.heroBorder,
                  }}
                >
                  <Text
                    style={{
                      fontFamily: fonts.bodyMedium,
                      fontSize: 12,
                      color: tokens.heroSubtext,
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
                          width: 32,
                          height: 32,
                          borderRadius: 16,
                          backgroundColor:
                            tokens.mode === 'dark' ? '#111214E8' : '#DC262638',
                          borderWidth: 1,
                          borderColor: '#F8717166',
                          alignItems: 'center',
                          justifyContent: 'center',
                          opacity: pressed ? 0.8 : 1,
                        })}
                      >
                        <Trash2 size={14} color="#FECACA" />
                      </Pressable>
                    )}

                    {(() => {
                      const heroDoneBg =
                        contrastRatio(tokens.heroBg, tokens.accent) >= 2.2
                          ? tokens.accent
                          : tokens.heroText;
                      const heroDoneInk = getContrastingTextColor(heroDoneBg);
                      return (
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
                      );
                    })()}
                  </View>
                </View>
              </>
            ) : (
              <View style={{ alignItems: 'center', paddingVertical: 8, gap: 6 }}>
                <CartoonStudyOwl size={82} invertedOnHero />
                <Text
                  style={{
                    fontFamily: fonts.bodyBold,
                    fontSize: 16,
                    color: tokens.heroText,
                  }}
                >
                  All Caught Up
                </Text>
              </View>
            )}
          </View>

          {/* Focus Sprint Widget (when nearest deadline is under 24h) */}
          {isHeroUnder24h && heroDeadline ? (
            <FocusSprintWidget deadline={heroDeadline} />
          ) : null}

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
                borderRadius: 14,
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
                    width: 30,
                    height: 30,
                    borderRadius: 9,
                    backgroundColor: tokens.accentSoft,
                    borderWidth: 1,
                    borderColor: tokens.accentBorder,
                    alignItems: 'center',
                    justifyContent: 'center',
                  }}
                >
                  <CalendarPlus size={15} color={tokens.accentText} strokeWidth={2.1} />
                </View>
                <View style={{ flex: 1 }}>
                  <Text
                    style={{
                      fontFamily: fonts.bodyBold,
                      fontSize: 13,
                      color: tokens.inkPrimary,
                    }}
                  >
                    Sync to Calendar (.ics)
                  </Text>
                  <Text
                    numberOfLines={1}
                    style={{
                      fontFamily: fonts.bodyRegular,
                      fontSize: 11,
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
                  backgroundColor: tokens.accentSoft,
                  borderRadius: 999,
                  paddingHorizontal: 10,
                  paddingVertical: 5,
                  borderWidth: 1,
                  borderColor: tokens.accentBorder,
                }}
              >
                <Text
                  style={{
                    fontFamily: fonts.bodyBold,
                    fontSize: 11,
                    color: tokens.accentText,
                  }}
                >
                  {exportingIcs ? 'Exporting...' : 'Export'}
                </Text>
              </View>
            </Pressable>
          )}
      </View>
    </View>
  );

  return (
    <SafeAreaView
      edges={['top']}
      style={{ flex: 1, backgroundColor: tokens.canvas }}
    >
      <AppHeader title="Deadlines" />

      <SectionList
        sections={sections}
        keyExtractor={(item) => item.id}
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
        renderSectionHeader={({ section }) => (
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
                fontFamily: fonts.bodyBold,
                fontSize: 14.5,
                color: tokens.inkPrimary,
              }}
            >
              {section.title}
            </Text>
            {section.countLabel ? (
              <Text
                style={{
                  fontFamily: fonts.bodyMedium,
                  fontSize: 11.5,
                  color: tokens.status.completed.text,
                }}
              >
                {section.countLabel}
              </Text>
            ) : null}
          </View>
        )}
        renderItem={({ item }) => (
          <View style={{ paddingHorizontal: 16, marginBottom: 8 }}>
            <MinimalDeadlineRow
              item={item}
              now={now}
              onToggle={toggleDeadlineComplete}
              onDelete={
                isAdmin ||
                (role === 'cr_faculty' &&
                  Boolean(item.roomId && item.roomId === profile.roomId))
                  ? deleteDeadline
                  : undefined
              }
            />
          </View>
        )}
        ListEmptyComponent={
          <View style={{ paddingHorizontal: 16, marginTop: 8 }}>
            <View
              style={{
                backgroundColor: tokens.surface,
                borderRadius: 18,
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
