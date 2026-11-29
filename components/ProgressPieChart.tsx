import React from 'react';
import { Text, View } from 'react-native';
import Svg, { Circle } from 'react-native-svg';
import { useApp } from '@/context/AppContext';
import { TABULAR_NUMS } from '@/theme/tokens';

interface ProgressPieChartProps {
  completedCount: number;
  urgentCount: number;
  totalCount: number;
}

export function ProgressPieChart({
  completedCount,
  urgentCount,
  totalCount,
}: ProgressPieChartProps) {
  const { fonts, tokens } = useApp();

  const size = 80;
  const strokeWidth = 8;
  const radius = (size - strokeWidth) / 2;
  const circumference = 2 * Math.PI * radius;

  const completedRatio = totalCount > 0 ? completedCount / totalCount : 0;
  const urgentRatio = totalCount > 0 ? urgentCount / totalCount : 0;
  const percentage = Math.round(completedRatio * 100);

  const completedLength = circumference * completedRatio;
  const urgentLength = circumference * urgentRatio;
  const remainingCount = Math.max(0, totalCount - completedCount);

  return (
    <View
      style={{
        backgroundColor: tokens.surface,
        borderRadius: 12,
        borderWidth: 1,
        borderColor: tokens.surfaceBorder,
        padding: 14,
        flexDirection: 'row',
        alignItems: 'center',
        gap: 14,
      }}
    >
      {/* SVG Progress Pie Graph */}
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
            {/* Base Track (Upcoming) */}
            <Circle
              cx={size / 2}
              cy={size / 2}
              r={radius}
              stroke={tokens.mode === 'dark' ? '#262626' : tokens.chipFill}
              strokeWidth={strokeWidth}
              fill="none"
            />
            {/* Urgent (<24h) Segment */}
            {urgentRatio > 0 && (
              <Circle
                cx={size / 2}
                cy={size / 2}
                r={radius}
                stroke={tokens.status.urgent.text}
                strokeWidth={strokeWidth}
                strokeDasharray={`${urgentLength} ${circumference}`}
                strokeDashoffset={-completedLength}
                strokeLinecap="butt"
                fill="none"
              />
            )}
            {/* Completed Segment */}
            {completedRatio > 0 && (
              <Circle
                cx={size / 2}
                cy={size / 2}
                r={radius}
                stroke={tokens.accentText}
                strokeWidth={strokeWidth}
                strokeDasharray={`${completedLength} ${circumference}`}
                strokeLinecap="round"
                fill="none"
              />
            )}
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
              fontFamily: fonts.monoMedium,
              fontSize: 14.5,
              color: tokens.inkPrimary,
              ...TABULAR_NUMS,
            }}
          >
            {percentage}%
          </Text>
        </View>
      </View>

      {/* Minimal Task Summary */}
      <View style={{ flex: 1, gap: 6 }}>
        <View
          style={{
            flexDirection: 'row',
            alignItems: 'baseline',
            justifyContent: 'space-between',
          }}
        >
          <Text
            style={{
              fontFamily: fonts.displaySemiBold,
              fontSize: 14,
              letterSpacing: -0.2,
              color: tokens.inkPrimary,
            }}
          >
            Progress
          </Text>
          <Text
            style={{
              fontFamily: fonts.monoMedium,
              fontSize: 12,
              color: tokens.accentText,
              ...TABULAR_NUMS,
            }}
          >
            {completedCount}/{totalCount} done
          </Text>
        </View>

        <View style={{ flexDirection: 'row', flexWrap: 'wrap', gap: 10 }}>
          <View style={{ flexDirection: 'row', alignItems: 'center', gap: 5 }}>
            <View
              style={{
                width: 7,
                height: 7,
                borderRadius: 4,
                backgroundColor: tokens.accentText,
              }}
            />
            <Text
              style={{
                fontFamily: fonts.bodyMedium,
                fontSize: 11.5,
                color: tokens.inkSecondary,
              }}
            >
              {completedCount} Done
            </Text>
          </View>

          <View style={{ flexDirection: 'row', alignItems: 'center', gap: 5 }}>
            <View
              style={{
                width: 7,
                height: 7,
                borderRadius: 4,
                backgroundColor: tokens.status.urgent.text,
              }}
            />
            <Text
              style={{
                fontFamily: fonts.bodyMedium,
                fontSize: 11.5,
                color: tokens.inkSecondary,
              }}
            >
              {urgentCount} Urgent
            </Text>
          </View>

          <View style={{ flexDirection: 'row', alignItems: 'center', gap: 5 }}>
            <View
              style={{
                width: 7,
                height: 7,
                borderRadius: 4,
                backgroundColor: tokens.inkMuted,
              }}
            />
            <Text
              style={{
                fontFamily: fonts.bodyMedium,
                fontSize: 11.5,
                color: tokens.inkSecondary,
              }}
            >
              {remainingCount} Left
            </Text>
          </View>
        </View>
      </View>
    </View>
  );
}
