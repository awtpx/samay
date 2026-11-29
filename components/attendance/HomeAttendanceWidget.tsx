import React, { useCallback, useState } from 'react';
import { Pressable, Text, View } from 'react-native';
import { router, useFocusEffect } from 'expo-router';
import { ChevronRight, GraduationCap } from 'lucide-react-native';
import { useApp } from '@/context/AppContext';
import { TABULAR_NUMS } from '@/theme/tokens';
import {
  type AttendanceSnapshot,
  evaluateExamEligibility,
  groupSubjectsIntoAggregates,
} from '@/lib/attendance';
import { readAttendanceSnapshot } from '@/lib/attendanceCache';
import { triggerSelectionHaptic } from '@/utils/haptics';

export function HomeAttendanceWidget() {
  const { fonts, tokens, profile, session } = useApp();
  const userId = profile.id || session?.user?.id || 'local-student';
  const [snapshot, setSnapshot] = useState<AttendanceSnapshot | null>(null);

  useFocusEffect(
    useCallback(() => {
      let active = true;
      void (async () => {
        const cached = await readAttendanceSnapshot(userId);
        if (!active) return;
        setSnapshot(cached);
      })();
      return () => {
        active = false;
      };
    }, [userId])
  );

  const eligibility = snapshot
    ? evaluateExamEligibility(
        groupSubjectsIntoAggregates(snapshot.subjects),
        snapshot.overallAttended,
        snapshot.overallConducted
      )
    : null;

  const badgeColors = !eligibility
    ? {
        text: tokens.accentText,
        bg: tokens.accentSoft,
        border: tokens.accentBorder,
      }
    : !eligibility.overallEligible
    ? tokens.status.urgent
    : eligibility.allSubjectsEligible
    ? tokens.status.completed
    : tokens.status.dueSoon;

  return (
    <Pressable
      onPress={() => {
        triggerSelectionHaptic();
        router.push('/attendance' as never);
      }}
      accessibilityRole="button"
      accessibilityLabel="Open CUE Attendance tracker"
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
        opacity: pressed ? 0.84 : 1,
      })}
    >
      <View style={{ flexDirection: 'row', alignItems: 'center', gap: 11, flex: 1 }}>
        <View
          style={{
            width: 34,
            height: 34,
            borderRadius: 9,
            backgroundColor: badgeColors.bg,
            borderWidth: 1,
            borderColor: badgeColors.border,
            alignItems: 'center',
            justifyContent: 'center',
          }}
        >
          <GraduationCap size={17} color={badgeColors.text} strokeWidth={2} />
        </View>

        <View style={{ flex: 1, gap: 2 }}>
          <Text
            style={{
              fontFamily: fonts.displaySemiBold,
              fontSize: 13.5,
              letterSpacing: -0.2,
              color: tokens.inkPrimary,
            }}
          >
            {snapshot ? 'Attendance' : 'Connect Attendance'}
          </Text>
          <Text
            numberOfLines={1}
            style={{
              fontFamily: fonts.bodyRegular,
              fontSize: 11.5,
              color: tokens.inkMuted,
            }}
          >
            {snapshot && eligibility
              ? `${snapshot.overallAttended}/${snapshot.overallConducted} hrs • ${eligibility.statusHeadline}`
              : 'Sync from cue.christuniversity.in'}
          </Text>
        </View>
      </View>

      <View style={{ flexDirection: 'row', alignItems: 'center', gap: 6 }}>
        <View
          style={{
            backgroundColor: badgeColors.bg,
            borderColor: badgeColors.border,
            borderWidth: 1,
            paddingHorizontal: 9,
            paddingVertical: 4,
            borderRadius: 999,
          }}
        >
          <Text
            style={{
              fontFamily: fonts.monoMedium,
              fontSize: 11,
              color: badgeColors.text,
              ...TABULAR_NUMS,
            }}
          >
            {snapshot ? `${snapshot.overallPercentage.toFixed(1)}%` : 'Connect'}
          </Text>
        </View>
        <ChevronRight size={16} color={tokens.inkMuted} />
      </View>
    </Pressable>
  );
}
