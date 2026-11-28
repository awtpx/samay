import React, { useCallback, useEffect, useRef, useState } from 'react';
import { AppState, Platform, Pressable, Text, View } from 'react-native';
import * as Notifications from 'expo-notifications';
import { CheckCircle2, Pause, Play, RotateCcw, Timer } from 'lucide-react-native';
import { DeadlineItem } from '@/constants/mockData';
import { useApp } from '@/context/AppContext';
import {
  ActiveFocusSprint,
  readActiveFocusSprint,
  writeActiveFocusSprint,
} from '@/lib/focusStats';
import { DEADLINE_CHANNEL_ID, initializePhoneNotifications } from '@/lib/notifications';
import { fonts } from '@/theme/tokens';
import { triggerSelectionHaptic, triggerSuccessHaptic } from '@/utils/haptics';

const SPRINT_PRESETS = [15, 25, 45];

function formatTimerClock(totalSeconds: number): string {
  const safe = Math.max(0, Math.floor(totalSeconds));
  const mins = Math.floor(safe / 60);
  const secs = safe % 60;
  return `${String(mins).padStart(2, '0')}:${String(secs).padStart(2, '0')}`;
}

async function scheduleSprintCompleteAlert(
  deadlineTitle: string,
  seconds: number
): Promise<string | null> {
  if (Platform.OS === 'web' || seconds <= 5) return null;
  try {
    const granted = await initializePhoneNotifications(false);
    if (!granted) return null;
    const id = await Notifications.scheduleNotificationAsync({
      content: {
        title: 'Focus Sprint Complete!',
        body: `Great session on "${deadlineTitle}". Study minutes logged to your profile.`,
        sound: 'default',
        priority: Notifications.AndroidNotificationPriority.MAX,
        data: { kind: 'focus-sprint' },
      },
      trigger: {
        type: Notifications.SchedulableTriggerInputTypes.DATE,
        date: new Date(Date.now() + seconds * 1000),
        channelId: DEADLINE_CHANNEL_ID,
      },
    });
    return id;
  } catch {
    return null;
  }
}

async function cancelSprintAlert(notificationId?: string | null) {
  if (!notificationId || Platform.OS === 'web') return;
  try {
    await Notifications.cancelScheduledNotificationAsync(notificationId);
  } catch {
    // ignore missing scheduled notification
  }
}

export function FocusSprintWidget({ deadline }: { deadline: DeadlineItem }) {
  const { tokens, profile, focusMinutes, addFocusMinutes, showToast } = useApp();
  const userId = profile.id;

  const [durationMinutes, setDurationMinutes] = useState(25);
  const [remainingSeconds, setRemainingSeconds] = useState(25 * 60);
  const [running, setRunning] = useState(false);
  const [endsAtMs, setEndsAtMs] = useState<number | null>(null);
  const [hydrated, setHydrated] = useState(false);

  const notifIdRef = useRef<string | null>(null);
  const completedRef = useRef(false);

  useEffect(() => {
    let active = true;
    readActiveFocusSprint(userId).then((saved) => {
      if (!active) return;
      if (saved && saved.deadlineId === deadline.id) {
        setDurationMinutes(saved.durationMinutes);
        notifIdRef.current = saved.scheduledNotificationId ?? null;
        if (saved.running && saved.endsAtMs) {
          const left = Math.max(0, Math.ceil((saved.endsAtMs - Date.now()) / 1000));
          if (left > 0) {
            setRemainingSeconds(left);
            setEndsAtMs(saved.endsAtMs);
            setRunning(true);
          } else {
            // Finished while closed
            void addFocusMinutes(saved.durationMinutes);
            void writeActiveFocusSprint(userId, null);
            setRemainingSeconds(saved.durationMinutes * 60);
            setRunning(false);
            setEndsAtMs(null);
            showToast(`Logged ${saved.durationMinutes}m focus sprint for ${deadline.courseCode}.`);
          }
        } else {
          setRemainingSeconds(saved.remainingSeconds);
          setRunning(false);
          setEndsAtMs(null);
        }
      } else {
        setDurationMinutes(25);
        setRemainingSeconds(25 * 60);
        setRunning(false);
        setEndsAtMs(null);
      }
      setHydrated(true);
    });
    return () => {
      active = false;
    };
  }, [addFocusMinutes, deadline.courseCode, deadline.id, showToast, userId]);

  const persistState = useCallback(
    (next: ActiveFocusSprint | null) => {
      void writeActiveFocusSprint(userId, next);
    },
    [userId]
  );

  useEffect(() => {
    if (!hydrated || !running || !endsAtMs) return;
    completedRef.current = false;

    const syncTick = () => {
      const left = Math.max(0, Math.ceil((endsAtMs - Date.now()) / 1000));
      setRemainingSeconds(left);
      if (left <= 0 && !completedRef.current) {
        completedRef.current = true;
        setRunning(false);
        setEndsAtMs(null);
        setRemainingSeconds(durationMinutes * 60);
        notifIdRef.current = null;
        persistState(null);
        triggerSuccessHaptic();
        void addFocusMinutes(durationMinutes);
        showToast(
          `Sprint complete! +${durationMinutes}m logged on ${deadline.courseCode}.`
        );
      }
    };

    syncTick();
    const timer = setInterval(syncTick, 1000);
    const sub = AppState.addEventListener('change', (state) => {
      if (state === 'active') syncTick();
    });
    return () => {
      clearInterval(timer);
      sub.remove();
    };
  }, [
    addFocusMinutes,
    deadline.courseCode,
    durationMinutes,
    endsAtMs,
    hydrated,
    persistState,
    running,
    showToast,
  ]);

  const handleSelectPreset = async (mins: number) => {
    if (running) return;
    triggerSelectionHaptic();
    await cancelSprintAlert(notifIdRef.current);
    notifIdRef.current = null;
    setDurationMinutes(mins);
    setRemainingSeconds(mins * 60);
    setEndsAtMs(null);
    persistState(null);
  };

  const handleStartPause = async () => {
    triggerSelectionHaptic();
    if (running) {
      const left = endsAtMs
        ? Math.max(1, Math.ceil((endsAtMs - Date.now()) / 1000))
        : remainingSeconds;
      await cancelSprintAlert(notifIdRef.current);
      notifIdRef.current = null;
      setRunning(false);
      setEndsAtMs(null);
      setRemainingSeconds(left);
      persistState({
        deadlineId: deadline.id,
        deadlineTitle: deadline.title,
        durationMinutes,
        remainingSeconds: left,
        running: false,
        endsAtMs: null,
      });
      return;
    }

    const startSeconds = remainingSeconds > 0 ? remainingSeconds : durationMinutes * 60;
    const nextEndsAt = Date.now() + startSeconds * 1000;
    const schedId = await scheduleSprintCompleteAlert(deadline.title, startSeconds);
    notifIdRef.current = schedId;
    setEndsAtMs(nextEndsAt);
    setRunning(true);
    persistState({
      deadlineId: deadline.id,
      deadlineTitle: deadline.title,
      durationMinutes,
      remainingSeconds: startSeconds,
      running: true,
      endsAtMs: nextEndsAt,
      scheduledNotificationId: schedId,
    });
  };

  const handleReset = async () => {
    triggerSelectionHaptic();
    await cancelSprintAlert(notifIdRef.current);
    notifIdRef.current = null;
    setRunning(false);
    setEndsAtMs(null);
    setRemainingSeconds(durationMinutes * 60);
    persistState(null);
  };

  const handleFinishEarly = async () => {
    const elapsedSeconds = Math.max(0, durationMinutes * 60 - remainingSeconds);
    const loggedMins = Math.max(1, Math.round(elapsedSeconds / 60));
    await cancelSprintAlert(notifIdRef.current);
    notifIdRef.current = null;
    setRunning(false);
    setEndsAtMs(null);
    setRemainingSeconds(durationMinutes * 60);
    persistState(null);
    triggerSuccessHaptic();
    await addFocusMinutes(loggedMins);
    showToast(`Logged ${loggedMins}m focus time for ${deadline.courseCode}.`);
  };

  const totalSec = durationMinutes * 60;
  const elapsedSec = Math.max(0, totalSec - remainingSeconds);
  const progressPct = totalSec > 0 ? Math.min(100, (elapsedSec / totalSec) * 100) : 0;

  return (
    <View
      style={{
        backgroundColor: tokens.surface,
        borderRadius: tokens.mode === 'dark' ? 20 : 16,
        borderWidth: 1,
        borderColor: running ? tokens.accentBorder : tokens.surfaceBorder,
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
        <View style={{ flexDirection: 'row', alignItems: 'center', gap: 8, flex: 1 }}>
          <View
            style={{
              width: 30,
              height: 30,
              borderRadius: 10,
              backgroundColor: tokens.accentSoft,
              borderWidth: 1,
              borderColor: tokens.accentBorder,
              alignItems: 'center',
              justifyContent: 'center',
            }}
          >
            <Timer size={15} color={tokens.accentText} strokeWidth={2.2} />
          </View>
          <View style={{ flex: 1 }}>
            <Text
              numberOfLines={1}
              style={{
                fontFamily: fonts.bodyBold,
                fontSize: 12.5,
                color: tokens.inkPrimary,
              }}
            >
              Exam & Submission Sprint • {deadline.courseCode}
            </Text>
            <Text
              numberOfLines={1}
              style={{
                fontFamily: fonts.bodyRegular,
                fontSize: 11,
                color: tokens.inkMuted,
              }}
            >
              {durationMinutes}m sprint on {deadline.title}
            </Text>
          </View>
        </View>

        <View
          style={{
            backgroundColor: tokens.chipFill,
            borderRadius: 999,
            paddingHorizontal: 8,
            paddingVertical: 3,
            borderWidth: 1,
            borderColor: tokens.chipBorder,
          }}
        >
          <Text
            style={{
              fontFamily: fonts.bodyBold,
              fontSize: 10,
              color: tokens.inkSecondary,
            }}
          >
            {focusMinutes}m total
          </Text>
        </View>
      </View>

      {/* Progress Track */}
      <View
        style={{
          height: 5,
          borderRadius: 999,
          backgroundColor: tokens.chipFill,
          overflow: 'hidden',
        }}
      >
        <View
          style={{
            width: `${progressPct}%`,
            height: '100%',
            backgroundColor: tokens.accent,
            borderRadius: 999,
          }}
        />
      </View>

      <View
        style={{
          flexDirection: 'row',
          alignItems: 'center',
          justifyContent: 'space-between',
          gap: 10,
        }}
      >
        <Text
          style={{
            fontFamily: fonts.displayBold,
            fontSize: 24,
            letterSpacing: 0.5,
            color: running ? tokens.accentText : tokens.inkPrimary,
          }}
        >
          {formatTimerClock(remainingSeconds)}
        </Text>

        {/* Duration Presets */}
        <View style={{ flexDirection: 'row', alignItems: 'center', gap: 5 }}>
          {SPRINT_PRESETS.map((mins) => {
            const active = durationMinutes === mins;
            return (
              <Pressable
                key={mins}
                disabled={running}
                onPress={() => {
                  void handleSelectPreset(mins);
                }}
                accessibilityRole="button"
                accessibilityLabel={`Set ${mins} minute sprint`}
                style={{
                  paddingHorizontal: 8,
                  paddingVertical: 5,
                  borderRadius: 8,
                  backgroundColor: active ? tokens.accentSoft : tokens.chipFill,
                  borderWidth: 1,
                  borderColor: active ? tokens.accentBorder : tokens.chipBorder,
                  opacity: running && !active ? 0.45 : 1,
                }}
              >
                <Text
                  style={{
                    fontFamily: fonts.bodyBold,
                    fontSize: 11,
                    color: active ? tokens.accentText : tokens.inkSecondary,
                  }}
                >
                  {mins}m
                </Text>
              </Pressable>
            );
          })}
        </View>
      </View>

      {/* Controls */}
      <View style={{ flexDirection: 'row', alignItems: 'center', gap: 8 }}>
        <Pressable
          onPress={() => {
            void handleStartPause();
          }}
          accessibilityRole="button"
          accessibilityLabel={running ? 'Pause focus sprint' : 'Start focus sprint'}
          style={({ pressed }) => ({
            flex: 1,
            flexDirection: 'row',
            alignItems: 'center',
            justifyContent: 'center',
            gap: 6,
            paddingVertical: 9,
            borderRadius: 11,
            backgroundColor: tokens.accent,
            opacity: pressed ? 0.85 : 1,
          })}
        >
          {running ? (
            <Pause size={14} color={tokens.accentInk} strokeWidth={2.4} />
          ) : (
            <Play size={14} color={tokens.accentInk} strokeWidth={2.4} />
          )}
          <Text
            style={{
              fontFamily: fonts.bodyBold,
              fontSize: 12.5,
              color: tokens.accentInk,
            }}
          >
            {running
              ? 'Pause'
              : elapsedSec > 0
              ? 'Resume'
              : `Start ${durationMinutes}m`}
          </Text>
        </Pressable>

        {elapsedSec >= 60 && (
          <Pressable
            onPress={() => {
              void handleFinishEarly();
            }}
            accessibilityRole="button"
            accessibilityLabel="Finish sprint and log minutes"
            style={({ pressed }) => ({
              flexDirection: 'row',
              alignItems: 'center',
              justifyContent: 'center',
              gap: 5,
              paddingHorizontal: 11,
              paddingVertical: 9,
              borderRadius: 11,
              backgroundColor: tokens.status.completed.bg,
              borderWidth: 1,
              borderColor: tokens.status.completed.border,
              opacity: pressed ? 0.82 : 1,
            })}
          >
            <CheckCircle2 size={14} color={tokens.status.completed.text} />
            <Text
              style={{
                fontFamily: fonts.bodyBold,
                fontSize: 12,
                color: tokens.status.completed.text,
              }}
            >
              Log
            </Text>
          </Pressable>
        )}

        {(running || elapsedSec > 0) && (
          <Pressable
            onPress={() => {
              void handleReset();
            }}
            accessibilityRole="button"
            accessibilityLabel="Reset focus sprint"
            style={({ pressed }) => ({
              width: 36,
              height: 36,
              borderRadius: 11,
              backgroundColor: tokens.chipFill,
              borderWidth: 1,
              borderColor: tokens.chipBorder,
              alignItems: 'center',
              justifyContent: 'center',
              opacity: pressed ? 0.78 : 1,
            })}
          >
            <RotateCcw size={14} color={tokens.inkSecondary} />
          </Pressable>
        )}
      </View>
    </View>
  );
}
