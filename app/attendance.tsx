import React, { useCallback, useEffect, useMemo, useRef, useState } from 'react';
import {
  Platform,
  Pressable,
  RefreshControl,
  ScrollView,
  Text,
  TextInput,
  View,
} from 'react-native';
import { SafeAreaView } from 'react-native-safe-area-context';
import {
  ArrowLeft,
  GraduationCap,
  Lock,
  RefreshCw,
  Search,
  ShieldCheck,
  Trash2,
  X,
} from 'lucide-react-native';
import { AttendanceHeroCard } from '@/components/attendance/AttendanceHeroCard';
import { CuePortalWebView } from '@/components/attendance/CuePortalWebView';
import { CueSyncModal } from '@/components/attendance/CueSyncModal';
import { SubjectAttendanceCard } from '@/components/attendance/SubjectAttendanceCard';
import { useApp } from '@/context/AppContext';
import {
  type AttendanceSnapshot,
  calculatePercentage,
  evaluateExamEligibility,
  getThresholdMetrics,
  groupSubjectsIntoAggregates,
  SUBJECT_ELIGIBILITY_THRESHOLD,
  type SubjectSimDelta,
} from '@/lib/attendance';
import {
  clearAttendanceSnapshot,
  clearCueCredentials,
  type CueCredentials,
  readAttendanceSnapshot,
  readCueCredentials,
  writeAttendanceSnapshot,
  writeCueCredentials,
} from '@/lib/attendanceCache';
import { CUE_ATTENDANCE_URL } from '@/lib/cueExtractor';
import { isDeviceOnline } from '@/lib/network';
import { fonts } from '@/theme/tokens';
import { triggerSelectionHaptic } from '@/utils/haptics';
import { safeGoBack } from '@/utils/navigation';

type SubjectFilterTab = 'all' | 'short' | 'safe';

export default function AttendanceScreen() {
  const { tokens, profile, session, showToast } = useApp();
  const userId = profile.id || session?.user?.id || 'local-student';

  const [snapshot, setSnapshot] = useState<AttendanceSnapshot | null>(null);
  const [cueCreds, setCueCreds] = useState<CueCredentials | null>(null);
  const [loadingCache, setLoadingCache] = useState(true);
  const [syncModalVisible, setSyncModalVisible] = useState(false);
  const [silentSyncUrl, setSilentSyncUrl] = useState<string | null>(null);
  const [refreshing, setRefreshing] = useState(false);
  const [filterTab, setFilterTab] = useState<SubjectFilterTab>('all');
  const [query, setQuery] = useState('');
  const [simMap, setSimMap] = useState<Record<string, SubjectSimDelta>>({});

  const silentTimeoutRef = useRef<ReturnType<typeof setTimeout> | null>(null);
  const modalOpenTimerRef = useRef<ReturnType<typeof setTimeout> | null>(null);
  const didAutoSyncOnOpenRef = useRef(false);
  const mountedRef = useRef(true);
  const hasSavedCredsRef = useRef(false);
  const hasCachedSnapshotRef = useRef(false);

  const clearSilentTimer = useCallback(() => {
    if (silentTimeoutRef.current) {
      clearTimeout(silentTimeoutRef.current);
      silentTimeoutRef.current = null;
    }
    if (modalOpenTimerRef.current) {
      clearTimeout(modalOpenTimerRef.current);
      modalOpenTimerRef.current = null;
    }
  }, []);

  const openModalAfterSilentTearDown = useCallback(
    (toastMessage?: string) => {
      clearSilentTimer();
      setSilentSyncUrl(null);
      setRefreshing(false);
      if (toastMessage) {
        showToast(toastMessage);
      }
      // Defer Modal WebView mount until after offscreen WebView has unmounted in Fabric
      modalOpenTimerRef.current = setTimeout(() => {
        modalOpenTimerRef.current = null;
        if (mountedRef.current) {
          setSyncModalVisible(true);
        }
      }, 90);
    },
    [clearSilentTimer, showToast]
  );

  const handleSaveCapturedCreds = useCallback(
    async (captured: { username: string; password: string }) => {
      if (!captured.username.trim() || !captured.password) return;
      const next: CueCredentials = {
        username: captured.username.trim(),
        password: captured.password,
        savedAt: Date.now(),
      };
      hasSavedCredsRef.current = true;
      if (mountedRef.current) {
        setCueCreds(next);
      }
      await writeCueCredentials(userId, next);
    },
    [userId]
  );

  const hasSavedCreds = Boolean(cueCreds?.username && cueCreds?.password);
  const hasCachedSnapshot = Boolean(snapshot);

  useEffect(() => {
    hasSavedCredsRef.current = hasSavedCreds;
    hasCachedSnapshotRef.current = hasCachedSnapshot;
  }, [hasCachedSnapshot, hasSavedCreds]);

  const handleTriggerSync = useCallback(
    (preferSilent: boolean, overrideCanSilent?: boolean) => {
      const canRunSilent =
        overrideCanSilent !== undefined
          ? overrideCanSilent
          : hasCachedSnapshotRef.current || hasSavedCredsRef.current;
      if (preferSilent && Platform.OS !== 'web' && canRunSilent) {
        if (!isDeviceOnline()) {
          showToast('Offline — showing saved attendance.');
          return;
        }
        clearSilentTimer();
        setRefreshing(true);
        setSilentSyncUrl(CUE_ATTENDANCE_URL);
        const waitMs =
          hasSavedCredsRef.current || overrideCanSilent ? 22_000 : 10_000;
        silentTimeoutRef.current = setTimeout(() => {
          openModalAfterSilentTearDown('Portal sign-in needed — please sign in.');
        }, waitMs);
        return;
      }
      setSyncModalVisible(true);
    },
    [clearSilentTimer, openModalAfterSilentTearDown, showToast]
  );

  useEffect(() => {
    mountedRef.current = true;
    let active = true;
    didAutoSyncOnOpenRef.current = false;
    void (async () => {
      try {
        const [cached, creds] = await Promise.all([
          readAttendanceSnapshot(userId),
          readCueCredentials(userId),
        ]);
        if (!active || !mountedRef.current) return;
        hasCachedSnapshotRef.current = Boolean(cached);
        hasSavedCredsRef.current = Boolean(creds?.username && creds?.password);
        setSnapshot(cached);
        setCueCreds(creds);

        const canSilent = Boolean(cached || (creds?.username && creds?.password));
        if (
          !didAutoSyncOnOpenRef.current &&
          Platform.OS !== 'web' &&
          canSilent &&
          isDeviceOnline()
        ) {
          didAutoSyncOnOpenRef.current = true;
          handleTriggerSync(true, canSilent);
        }
      } finally {
        if (active && mountedRef.current) setLoadingCache(false);
      }
    })();

    return () => {
      active = false;
      mountedRef.current = false;
      clearSilentTimer();
    };
  }, [clearSilentTimer, handleTriggerSync, userId]);

  const handleSaveSnapshot = useCallback(
    async (next: AttendanceSnapshot, _silentSuccess = false) => {
      clearSilentTimer();
      setSilentSyncUrl(null);
      setRefreshing(false);
      setSyncModalVisible(false);
      setSimMap({});
      hasCachedSnapshotRef.current = true;
      setSnapshot(next);
      await writeAttendanceSnapshot(next);
      if (mountedRef.current) {
        showToast(`Synced ${next.subjects.length} courses.`);
      }
    },
    [clearSilentTimer, showToast]
  );

  const handleClearCache = useCallback(async () => {
    triggerSelectionHaptic();
    await Promise.all([
      clearAttendanceSnapshot(userId),
      clearCueCredentials(userId),
    ]);
    hasCachedSnapshotRef.current = false;
    hasSavedCredsRef.current = false;
    setSnapshot(null);
    setCueCreds(null);
    setSimMap({});
    showToast('Cleared attendance & saved portal login.');
  }, [showToast, userId]);

  const hasSimulation = useMemo(
    () => Object.values(simMap).some((d) => d.attend !== 0 || d.miss !== 0),
    [simMap]
  );

  const groupedSubjects = useMemo(() => {
    if (!snapshot) return [];
    return groupSubjectsIntoAggregates(snapshot.subjects, simMap);
  }, [simMap, snapshot]);

  const aggregateStats = useMemo(() => {
    if (!snapshot) {
      return {
        attended: 0,
        conducted: 0,
        percentage: 0,
      };
    }

    if (!hasSimulation) {
      return {
        attended: snapshot.overallAttended,
        conducted: snapshot.overallConducted,
        percentage: snapshot.overallPercentage,
      };
    }

    let deltaAttended = 0;
    let deltaConducted = 0;
    for (const sim of Object.values(simMap)) {
      deltaAttended += sim.attend;
      deltaConducted += sim.attend + sim.miss;
    }

    const attended = Math.max(0, snapshot.overallAttended + deltaAttended);
    const conducted = Math.max(0, snapshot.overallConducted + deltaConducted);
    return {
      attended,
      conducted,
      percentage: calculatePercentage(attended, conducted),
    };
  }, [hasSimulation, simMap, snapshot]);

  const eligibility = useMemo(
    () =>
      evaluateExamEligibility(
        groupedSubjects,
        aggregateStats.attended,
        aggregateStats.conducted
      ),
    [aggregateStats.attended, aggregateStats.conducted, groupedSubjects]
  );

  const filteredGroups = useMemo(() => {
    const q = query.trim().toLowerCase();
    return groupedSubjects.filter((group) => {
      const matchesSearch =
        !q ||
        group.displayName.toLowerCase().includes(q) ||
        group.codes.some((c) => c.toLowerCase().includes(q));
      if (!matchesSearch) return false;

      if (filterTab === 'all') return true;
      const meetsSubject = getThresholdMetrics(
        group.attended,
        group.conducted,
        SUBJECT_ELIGIBILITY_THRESHOLD
      ).eligible;
      return filterTab === 'short' ? !meetsSubject : meetsSubject;
    });
  }, [filterTab, groupedSubjects, query]);

  const updateSubjectSim = useCallback(
    (simKey: string, field: 'attend' | 'miss', delta: number) => {
      setSimMap((prev) => {
        const current = prev[simKey] ?? { attend: 0, miss: 0 };
        const nextVal = Math.max(0, current[field] + delta);
        return {
          ...prev,
          [simKey]: {
            ...current,
            [field]: nextVal,
          },
        };
      });
    },
    []
  );

  const resetGroupSim = useCallback((simKeys: string[]) => {
    setSimMap((prev) => {
      const next = { ...prev };
      for (const key of simKeys) {
        delete next[key];
      }
      return next;
    });
  }, []);

  return (
    <SafeAreaView
      edges={['top']}
      style={{ flex: 1, backgroundColor: tokens.canvas }}
    >
      {/* Top Bar */}
      <View
        style={{
          flexDirection: 'row',
          alignItems: 'center',
          justifyContent: 'space-between',
          paddingHorizontal: 16,
          paddingVertical: 12,
          borderBottomWidth: 1,
          borderBottomColor: tokens.divider,
          backgroundColor: tokens.canvas,
        }}
      >
        <View style={{ flexDirection: 'row', alignItems: 'center', gap: 10 }}>
          <Pressable
            onPress={() => {
              triggerSelectionHaptic();
              safeGoBack('/(tabs)');
            }}
            accessibilityRole="button"
            accessibilityLabel="Back to Deadlines"
            style={({ pressed }) => ({
              width: 36,
              height: 36,
              borderRadius: 12,
              backgroundColor: tokens.surface,
              borderWidth: 1,
              borderColor: tokens.surfaceBorder,
              alignItems: 'center',
              justifyContent: 'center',
              opacity: pressed ? 0.8 : 1,
            })}
          >
            <ArrowLeft size={18} color={tokens.inkPrimary} />
          </Pressable>

          <View>
            <Text
              style={{
                fontFamily: fonts.displayBold,
                fontSize: 18,
                color: tokens.inkPrimary,
              }}
            >
              Attendance
            </Text>
            <Text
              style={{
                fontFamily: fonts.bodyRegular,
                fontSize: 11.5,
                color: tokens.inkMuted,
              }}
            >
              cue.christuniversity.in
            </Text>
          </View>
        </View>

        <View style={{ flexDirection: 'row', alignItems: 'center', gap: 8 }}>
          {snapshot && (
            <Pressable
              onPress={() => {
                void handleClearCache();
              }}
              accessibilityLabel="Clear cached attendance"
              style={({ pressed }) => ({
                width: 34,
                height: 34,
                borderRadius: 11,
                backgroundColor: tokens.status.urgent.bg,
                borderWidth: 1,
                borderColor: tokens.status.urgent.border,
                alignItems: 'center',
                justifyContent: 'center',
                opacity: pressed ? 0.8 : 1,
              })}
            >
              <Trash2 size={15} color={tokens.status.urgent.text} />
            </Pressable>
          )}

          <Pressable
            onPress={() => {
              triggerSelectionHaptic();
              handleTriggerSync(hasCachedSnapshot || hasSavedCreds);
            }}
            style={({ pressed }) => ({
              flexDirection: 'row',
              alignItems: 'center',
              gap: 6,
              backgroundColor: tokens.accent,
              paddingHorizontal: 12,
              paddingVertical: 8,
              borderRadius: 12,
              opacity: pressed ? 0.85 : 1,
            })}
          >
            <RefreshCw size={14} color={tokens.accentInk} strokeWidth={2.4} />
            <Text
              style={{
                fontFamily: fonts.bodyBold,
                fontSize: 12,
                color: tokens.accentInk,
              }}
            >
              {snapshot ? 'Sync' : 'Connect'}
            </Text>
          </Pressable>
        </View>
      </View>

      <ScrollView
        showsVerticalScrollIndicator={false}
        contentContainerStyle={{
          padding: 16,
          paddingBottom: 40,
          gap: 14,
        }}
        refreshControl={
          <RefreshControl
            refreshing={refreshing}
            onRefresh={() => handleTriggerSync(true)}
            tintColor={tokens.accentText}
          />
        }
      >
        {snapshot ? (
          <>
            <AttendanceHeroCard
              overallAttended={aggregateStats.attended}
              overallConducted={aggregateStats.conducted}
              overallPercentage={aggregateStats.percentage}
              eligibility={eligibility}
              fetchedAt={snapshot.fetchedAt}
              semesterLabel={snapshot.semesterLabel}
              hasSimulation={hasSimulation}
              syncing={refreshing}
              onSyncPress={() => handleTriggerSync(true)}
              onResetSimulation={() => setSimMap({})}
            />

            {/* Search & Filter Row */}
            <View style={{ gap: 10 }}>
              <View
                style={{
                  flexDirection: 'row',
                  alignItems: 'center',
                  gap: 8,
                  backgroundColor: tokens.surface,
                  borderWidth: 1,
                  borderColor: tokens.surfaceBorder,
                  borderRadius: 12,
                  paddingHorizontal: 12,
                  paddingVertical: 9,
                }}
              >
                <Search size={15} color={tokens.inkMuted} />
                <TextInput
                  value={query}
                  onChangeText={setQuery}
                  placeholder="Search courses..."
                  placeholderTextColor={tokens.inkMuted}
                  style={{
                    flex: 1,
                    fontFamily: fonts.bodyRegular,
                    fontSize: 13,
                    color: tokens.inkPrimary,
                    paddingVertical: 0,
                  }}
                />
                {query.length > 0 && (
                  <Pressable onPress={() => setQuery('')} hitSlop={8}>
                    <X size={15} color={tokens.inkMuted} />
                  </Pressable>
                )}
              </View>

              <View style={{ flexDirection: 'row', gap: 8 }}>
                {(
                  [
                    { key: 'all', label: `All (${groupedSubjects.length})` },
                    {
                      key: 'short',
                      label: `<75% (${eligibility.barredSubjects.length})`,
                    },
                    { key: 'safe', label: '>=75%' },
                  ] as const
                ).map((tab) => {
                  const active = filterTab === tab.key;
                  return (
                    <Pressable
                      key={tab.key}
                      onPress={() => {
                        triggerSelectionHaptic();
                        setFilterTab(tab.key);
                      }}
                      style={({ pressed }) => ({
                        paddingHorizontal: 13,
                        paddingVertical: 6,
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
                        {tab.label}
                      </Text>
                    </Pressable>
                  );
                })}
              </View>
            </View>

            {/* Section Header (Matches Vuhoo Deadlines Section Layout) */}
            <View
              style={{
                flexDirection: 'row',
                alignItems: 'center',
                justifyContent: 'space-between',
                paddingTop: 2,
              }}
            >
              <Text
                style={{
                  fontFamily: fonts.bodyBold,
                  fontSize: 14.5,
                  color: tokens.inkPrimary,
                }}
              >
                Courses
              </Text>
              <Text
                style={{
                  fontFamily: fonts.bodyMedium,
                  fontSize: 11.5,
                  color: eligibility.overallEligible
                    ? tokens.status.completed.text
                    : tokens.status.urgent.text,
                }}
              >
                {eligibility.eligibleCount}/{eligibility.totalCount} eligible
              </Text>
            </View>

            {/* Course List */}
            {filteredGroups.length > 0 ? (
              <View style={{ gap: 12 }}>
                {filteredGroups.map((group) => (
                  <SubjectAttendanceCard
                    key={group.groupKey}
                    group={group}
                    overallAttended={aggregateStats.attended}
                    overallConducted={aggregateStats.conducted}
                    onSimulateAttend={(simKey, delta) =>
                      updateSubjectSim(simKey, 'attend', delta)
                    }
                    onSimulateMiss={(simKey, delta) =>
                      updateSubjectSim(simKey, 'miss', delta)
                    }
                    onResetGroupSim={resetGroupSim}
                  />
                ))}
              </View>
            ) : (
              <View
                style={{
                  backgroundColor: tokens.surface,
                  borderRadius: 16,
                  borderWidth: 1,
                  borderColor: tokens.surfaceBorder,
                  padding: 20,
                  alignItems: 'center',
                  gap: 4,
                }}
              >
                <Text
                  style={{
                    fontFamily: fonts.bodyBold,
                    fontSize: 14,
                    color: tokens.inkPrimary,
                  }}
                >
                  No matching courses
                </Text>
                <Text
                  style={{
                    fontFamily: fonts.bodyRegular,
                    fontSize: 12,
                    color: tokens.inkMuted,
                  }}
                >
                  Clear search or switch filter above.
                </Text>
              </View>
            )}
          </>
        ) : loadingCache ? (
          <View
            style={{
              backgroundColor: tokens.surface,
              borderRadius: 18,
              borderWidth: 1,
              borderColor: tokens.surfaceBorder,
              padding: 24,
              alignItems: 'center',
            }}
          >
            <Text
              style={{
                fontFamily: fonts.bodyMedium,
                fontSize: 13,
                color: tokens.inkMuted,
              }}
            >
              Loading attendance...
            </Text>
          </View>
        ) : (
          /* Minimal First-Time Onboarding Card */
          <View
            style={{
              backgroundColor: tokens.surface,
              borderRadius: 20,
              borderWidth: 1,
              borderColor: tokens.surfaceBorder,
              padding: 20,
              gap: 14,
            }}
          >
            <View style={{ flexDirection: 'row', alignItems: 'center', gap: 12 }}>
              <View
                style={{
                  width: 44,
                  height: 44,
                  borderRadius: 14,
                  backgroundColor: tokens.accentSoft,
                  borderWidth: 1,
                  borderColor: tokens.accentBorder,
                  alignItems: 'center',
                  justifyContent: 'center',
                }}
              >
                <GraduationCap size={22} color={tokens.accentText} />
              </View>
              <View style={{ flex: 1 }}>
                <Text
                  style={{
                    fontFamily: fonts.displayBold,
                    fontSize: 16,
                    color: tokens.inkPrimary,
                  }}
                >
                  Connect CUE Portal
                </Text>
                <Text
                  style={{
                    fontFamily: fonts.bodyRegular,
                    fontSize: 12,
                    color: tokens.inkMuted,
                  }}
                >
                  &gt;=85% overall • &gt;=75% per subject
                </Text>
              </View>
            </View>

            <View style={{ gap: 8 }}>
              <View style={{ flexDirection: 'row', alignItems: 'center', gap: 8 }}>
                <ShieldCheck size={15} color={tokens.status.completed.text} />
                <Text
                  style={{
                    flex: 1,
                    fontFamily: fonts.bodyRegular,
                    fontSize: 12.5,
                    color: tokens.inkSecondary,
                  }}
                >
                  Log in on CUE — attendance syncs automatically.
                </Text>
              </View>
              <View style={{ flexDirection: 'row', alignItems: 'center', gap: 8 }}>
                <Lock size={15} color={tokens.accentText} />
                <Text
                  style={{
                    flex: 1,
                    fontFamily: fonts.bodyRegular,
                    fontSize: 12.5,
                    color: tokens.inkSecondary,
                  }}
                >
                  Credentials stay strictly on your device.
                </Text>
              </View>
            </View>

            <Pressable
              onPress={() => {
                triggerSelectionHaptic();
                setSyncModalVisible(true);
              }}
              style={({ pressed }) => ({
                backgroundColor: tokens.accent,
                borderRadius: 14,
                paddingVertical: 13,
                alignItems: 'center',
                opacity: pressed ? 0.85 : 1,
              })}
            >
              <Text
                style={{
                  fontFamily: fonts.bodyBold,
                  fontSize: 14,
                  color: tokens.accentInk,
                }}
              >
                Connect & Sync
              </Text>
            </Pressable>
          </View>
        )}
      </ScrollView>

      {silentSyncUrl && Platform.OS !== 'web' ? (
        <CuePortalWebView
          url={silentSyncUrl}
          silent
          userId={userId}
          savedCredentials={cueCreds}
          onCredentialsCaptured={(captured) => {
            void handleSaveCapturedCreds(captured);
          }}
          onAutoLoginFailed={() => {
            openModalAfterSilentTearDown(
              'Portal sign-in needed — please verify below.'
            );
          }}
          onStatusChange={(nextStatus) => {
            if (
              nextStatus === 'cloudflare_check' ||
              (nextStatus === 'auth_required' && !hasSavedCredsRef.current)
            ) {
              openModalAfterSilentTearDown(
                nextStatus === 'cloudflare_check' && hasSavedCredsRef.current
                  ? 'Verify Cloudflare and tap Sign In below.'
                  : undefined
              );
            }
          }}
          onLoadError={() => {
            openModalAfterSilentTearDown();
          }}
          onAttendanceExtracted={(next) => {
            void handleSaveSnapshot(next, true);
          }}
        />
      ) : null}

      <CueSyncModal
        visible={syncModalVisible}
        userId={userId}
        initialUrl={CUE_ATTENDANCE_URL}
        savedCredentials={cueCreds}
        onCredentialsCaptured={(captured) => {
          void handleSaveCapturedCreds(captured);
        }}
        onClose={() => setSyncModalVisible(false)}
        onSynced={(next) => {
          void handleSaveSnapshot(next, false);
        }}
      />
    </SafeAreaView>
  );
}
