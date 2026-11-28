import React from 'react';
import { Pressable, Text, View } from 'react-native';
import Svg, { Circle } from 'react-native-svg';
import {
  AlertTriangle,
  CheckCircle2,
  RefreshCw,
  RotateCcw,
} from 'lucide-react-native';
import { useApp } from '@/context/AppContext';
import {
  type ExamEligibilitySummary,
  OVERALL_ELIGIBILITY_THRESHOLD,
  SUBJECT_ELIGIBILITY_THRESHOLD,
} from '@/lib/attendance';
import { fonts } from '@/theme/tokens';
import { triggerSelectionHaptic } from '@/utils/haptics';

interface AttendanceHeroCardProps {
  overallAttended: number;
  overallConducted: number;
  overallPercentage: number;
  eligibility: ExamEligibilitySummary;
  fetchedAt: number;
  semesterLabel?: string;
  hasSimulation: boolean;
  syncing: boolean;
  onSyncPress: () => void;
  onResetSimulation: () => void;
}

function formatRelativeSyncTime(timestampMs: number): string {
  const diffMin = Math.max(0, Math.floor((Date.now() - timestampMs) / 60_000));
  if (diffMin < 1) return 'Just now';
  if (diffMin < 60) return `${diffMin}m ago`;
  const diffHours = Math.floor(diffMin / 60);
  if (diffHours < 24) return `${diffHours}h ago`;
  const diffDays = Math.floor(diffHours / 24);
  return `${diffDays}d ago`;
}

export function AttendanceHeroCard({
  overallAttended,
  overallConducted,
  overallPercentage,
  eligibility,
  fetchedAt,
  semesterLabel,
  hasSimulation,
  syncing,
  onSyncPress,
  onResetSimulation,
}: AttendanceHeroCardProps) {
  const { tokens } = useApp();

  const size = 92;
  const strokeWidth = 9;
  const radius = (size - strokeWidth) / 2;
  const circumference = 2 * Math.PI * radius;
  const clampedRatio = Math.max(0, Math.min(1, overallPercentage / 100));
  const strokeLength = circumference * clampedRatio;
  const absentHours = Math.max(0, overallConducted - overallAttended);

  const ringColor = !eligibility.overallEligible
    ? '#FB7185'
    : eligibility.allSubjectsEligible
    ? '#34D399'
    : '#FBBF24';

  return (
    <View
      style={{
        backgroundColor: tokens.heroBg,
        borderRadius: tokens.mode === 'dark' ? 24 : 20,
        borderWidth: 1,
        borderColor: tokens.heroBorder,
        padding: 16,
        gap: 14,
        overflow: 'hidden',
      }}
    >
      {/* Signature Vuhoo Dark-Mode Decorative Circles */}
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
              borderColor: 'rgba(255, 255, 255, 0.25)',
              backgroundColor: 'rgba(255, 255, 255, 0.07)',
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
              borderColor: 'rgba(255, 255, 255, 0.20)',
              backgroundColor: 'rgba(255, 255, 255, 0.05)',
            }}
          />
        </>
      )}

      {/* Top Chip & Action Buttons */}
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
            paddingHorizontal: 10,
            paddingVertical: 4,
            borderRadius: 8,
          }}
        >
          <Text
            numberOfLines={1}
            style={{
              fontFamily: fonts.bodyBold,
              fontSize: 10,
              letterSpacing: 0.4,
              color: tokens.heroText,
            }}
          >
            {(semesterLabel || 'OVERALL').toUpperCase()} •{' '}
            {hasSimulation ? 'PREVIEW' : formatRelativeSyncTime(fetchedAt).toUpperCase()}
          </Text>
        </View>

        <View style={{ flexDirection: 'row', alignItems: 'center', gap: 6 }}>
          {hasSimulation && (
            <Pressable
              onPress={() => {
                triggerSelectionHaptic();
                onResetSimulation();
              }}
              style={({ pressed }) => ({
                flexDirection: 'row',
                alignItems: 'center',
                gap: 4,
                backgroundColor: tokens.heroChipBg,
                paddingHorizontal: 9,
                paddingVertical: 5,
                borderRadius: 999,
                opacity: pressed ? 0.8 : 1,
              })}
            >
              <RotateCcw size={11} color={tokens.heroText} />
              <Text
                style={{
                  fontFamily: fonts.bodyBold,
                  fontSize: 11,
                  color: tokens.heroText,
                }}
              >
                Reset
              </Text>
            </Pressable>
          )}

          <Pressable
            onPress={() => {
              triggerSelectionHaptic();
              onSyncPress();
            }}
            disabled={syncing}
            style={({ pressed }) => ({
              flexDirection: 'row',
              alignItems: 'center',
              gap: 5,
              backgroundColor: tokens.heroText,
              paddingHorizontal: 11,
              paddingVertical: 5,
              borderRadius: 999,
              opacity: syncing || pressed ? 0.85 : 1,
            })}
          >
            <RefreshCw size={11} color={tokens.heroBg} strokeWidth={2.5} />
            <Text
              style={{
                fontFamily: fonts.bodyBold,
                fontSize: 11,
                color: tokens.heroBg,
              }}
            >
              {syncing ? 'Syncing' : 'Sync'}
            </Text>
          </Pressable>
        </View>
      </View>

      {/* Ring + Core Stats */}
      <View style={{ flexDirection: 'row', alignItems: 'center', gap: 16 }}>
        <View
          style={{
            width: size,
            height: size,
            alignItems: 'center',
            justifyContent: 'center',
          }}
        >
          <View style={{ transform: [{ rotate: '-90deg' }] }}>
            <Svg width={size} height={size}>
              <Circle
                cx={size / 2}
                cy={size / 2}
                r={radius}
                stroke="rgba(255,255,255,0.18)"
                strokeWidth={strokeWidth}
                fill="none"
              />
              <Circle
                cx={size / 2}
                cy={size / 2}
                r={radius}
                stroke={ringColor}
                strokeWidth={strokeWidth}
                strokeDasharray={`${strokeLength} ${circumference}`}
                strokeLinecap="round"
                fill="none"
              />
            </Svg>
          </View>
          <View
            style={{
              position: 'absolute',
              alignItems: 'center',
              justifyContent: 'center',
            }}
          >
            <Text
              style={{
                fontFamily: fonts.bodyBold,
                fontSize: 17.5,
                color: tokens.heroText,
              }}
            >
              {overallPercentage.toFixed(1)}%
            </Text>
          </View>
        </View>

        <View style={{ flex: 1, gap: 6 }}>
          <View style={{ flexDirection: 'row', alignItems: 'center', gap: 6 }}>
            {eligibility.overallEligible && eligibility.allSubjectsEligible ? (
              <CheckCircle2 size={15} color={ringColor} />
            ) : (
              <AlertTriangle size={15} color={ringColor} />
            )}
            <Text
              numberOfLines={1}
              style={{
                fontFamily: fonts.bodyBold,
                fontSize: 14.5,
                color: ringColor,
              }}
            >
              {eligibility.statusHeadline}
            </Text>
          </View>

          <Text
            style={{
              fontFamily: fonts.bodyBold,
              fontSize: 16,
              color: tokens.heroText,
            }}
          >
            {overallAttended} / {overallConducted} hrs
            <Text
              style={{
                fontFamily: fonts.bodyMedium,
                fontSize: 12,
                color: tokens.heroSubtext,
              }}
            >
              {' '}
              • {absentHours} absent
            </Text>
          </Text>

          <Text
            numberOfLines={1}
            style={{
              fontFamily: fonts.bodyMedium,
              fontSize: 12,
              color: tokens.heroSubtext,
            }}
          >
            {eligibility.overallAdvice.message}
          </Text>
        </View>
      </View>

      {/* Rule Status Bar */}
      <View
        style={{
          flexDirection: 'row',
          alignItems: 'center',
          gap: 8,
          paddingTop: 10,
          borderTopWidth: 1,
          borderTopColor: tokens.heroBorder,
        }}
      >
        <View
          style={{
            flex: 1,
            flexDirection: 'row',
            alignItems: 'center',
            justifyContent: 'center',
            gap: 5,
            backgroundColor: tokens.heroChipBg,
            paddingVertical: 6,
            borderRadius: 999,
          }}
        >
          {eligibility.overallEligible ? (
            <CheckCircle2 size={12} color="#34D399" />
          ) : (
            <AlertTriangle size={12} color="#FB7185" />
          )}
          <Text
            style={{
              fontFamily: fonts.bodyBold,
              fontSize: 11,
              color: tokens.heroText,
            }}
          >
            Overall &gt;={OVERALL_ELIGIBILITY_THRESHOLD}%
          </Text>
        </View>

        <View
          style={{
            flex: 1,
            flexDirection: 'row',
            alignItems: 'center',
            justifyContent: 'center',
            gap: 5,
            backgroundColor: tokens.heroChipBg,
            paddingVertical: 6,
            borderRadius: 999,
          }}
        >
          {eligibility.allSubjectsEligible ? (
            <CheckCircle2 size={12} color="#34D399" />
          ) : (
            <AlertTriangle size={12} color="#FBBF24" />
          )}
          <Text
            style={{
              fontFamily: fonts.bodyBold,
              fontSize: 11,
              color: tokens.heroText,
            }}
          >
            Subject &gt;={SUBJECT_ELIGIBILITY_THRESHOLD}%
          </Text>
        </View>
      </View>
    </View>
  );
}
