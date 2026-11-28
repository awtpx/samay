import React from 'react';
import { Pressable, Text, View } from 'react-native';
import { CornerDownRight, Minus, Plus, RotateCcw } from 'lucide-react-native';
import { useApp } from '@/context/AppContext';
import {
  getSubjectJointAdvice,
  type GroupedSubjectAttendance,
  SUBJECT_ELIGIBILITY_THRESHOLD,
} from '@/lib/attendance';
import { fonts } from '@/theme/tokens';
import { triggerSelectionHaptic } from '@/utils/haptics';

interface SubjectAttendanceCardProps {
  group: GroupedSubjectAttendance;
  overallAttended: number;
  overallConducted: number;
  onSimulateAttend: (simKey: string, delta: number) => void;
  onSimulateMiss: (simKey: string, delta: number) => void;
  onResetGroupSim: (simKeys: string[]) => void;
}

export function SubjectAttendanceCard({
  group,
  overallAttended,
  overallConducted,
  onSimulateAttend,
  onSimulateMiss,
  onResetGroupSim,
}: SubjectAttendanceCardProps) {
  const { tokens } = useApp();

  const jointAdvice = getSubjectJointAdvice(
    group,
    overallAttended,
    overallConducted
  );

  const statusToken =
    jointAdvice.status === 'eligible'
      ? tokens.status.completed
      : jointAdvice.status === 'barred_subject'
      ? tokens.status.urgent
      : tokens.status.dueSoon;

  const barWidth = `${Math.min(100, Math.max(0, group.percentage))}%` as const;
  const targetMarkerLeft = `${SUBJECT_ELIGIBILITY_THRESHOLD}%` as const;
  const isMultiComponent = group.components.length > 1;

  return (
    <View
      style={{
        backgroundColor: tokens.surface,
        borderRadius: tokens.mode === 'dark' ? 20 : 16,
        borderWidth: 1,
        borderColor: group.hasSimulation
          ? tokens.accentBorder
          : tokens.surfaceBorder,
        padding: 14,
        gap: 10,
      }}
    >
      {/* Top Row: Code + Type + Eligibility + Percentage */}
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
            flexDirection: 'row',
            flexWrap: 'wrap',
            alignItems: 'center',
            gap: 6,
            flex: 1,
          }}
        >
          {group.codes.map((code) => (
            <View
              key={code}
              style={{
                backgroundColor: tokens.accentSoft,
                borderColor: tokens.accentBorder,
                borderWidth: 1,
                paddingHorizontal: 8,
                paddingVertical: 3,
                borderRadius: 7,
              }}
            >
              <Text
                style={{
                  fontFamily: fonts.bodyBold,
                  fontSize: 10.5,
                  color: tokens.accentText,
                }}
              >
                {code}
              </Text>
            </View>
          ))}

          {isMultiComponent && (
            <View
              style={{
                backgroundColor: tokens.chipFill,
                borderColor: tokens.chipBorder,
                borderWidth: 1,
                paddingHorizontal: 7,
                paddingVertical: 3,
                borderRadius: 7,
              }}
            >
              <Text
                style={{
                  fontFamily: fonts.bodyMedium,
                  fontSize: 10,
                  color: tokens.inkSecondary,
                }}
              >
                Theory + Practical
              </Text>
            </View>
          )}

          <View
            style={{
              backgroundColor: statusToken.bg,
              borderColor: statusToken.border,
              borderWidth: 1,
              paddingHorizontal: 7,
              paddingVertical: 3,
              borderRadius: 7,
            }}
          >
            <Text
              style={{
                fontFamily: fonts.bodyBold,
                fontSize: 10,
                color: statusToken.text,
              }}
            >
              {jointAdvice.badgeLabel}
            </Text>
          </View>
        </View>

        <View
          style={{
            backgroundColor: statusToken.bg,
            borderColor: statusToken.border,
            borderWidth: 1,
            paddingHorizontal: 10,
            paddingVertical: 4,
            borderRadius: 999,
          }}
        >
          <Text
            style={{
              fontFamily: fonts.bodyBold,
              fontSize: 12,
              color: statusToken.text,
            }}
          >
            {group.percentage.toFixed(1)}%
          </Text>
        </View>
      </View>

      {/* Course Title + Ratio */}
      <View
        style={{
          flexDirection: 'row',
          alignItems: 'center',
          justifyContent: 'space-between',
          gap: 10,
        }}
      >
        <Text
          numberOfLines={2}
          style={{
            flex: 1,
            fontFamily: fonts.bodyBold,
            fontSize: 14,
            lineHeight: 19,
            color: tokens.inkPrimary,
          }}
        >
          {group.displayName}
        </Text>
        <Text
          style={{
            fontFamily: fonts.bodyBold,
            fontSize: 12.5,
            color: tokens.inkSecondary,
          }}
        >
          {group.attended}/{group.conducted}
        </Text>
      </View>

      {/* Progress Bar with 75% Threshold Marker */}
      <View
        style={{
          height: 7,
          borderRadius: 999,
          backgroundColor: tokens.chipFill,
          overflow: 'visible',
          position: 'relative',
          justifyContent: 'center',
        }}
      >
        <View
          style={{
            width: barWidth,
            height: 7,
            borderRadius: 999,
            backgroundColor: statusToken.text,
          }}
        />
        <View
          style={{
            position: 'absolute',
            left: targetMarkerLeft,
            width: 2,
            height: 11,
            borderRadius: 1,
            backgroundColor: tokens.inkPrimary,
            opacity: 0.4,
          }}
        />
      </View>

      {/* Nested Theory & Practical Container (Direct Attend/Skip per Component) */}
      {isMultiComponent ? (
        <View
          style={{
            backgroundColor: tokens.chipFill,
            borderRadius: 12,
            borderWidth: 1,
            borderColor: tokens.chipBorder,
            overflow: 'hidden',
          }}
        >
          {group.components.map((comp, index) => {
            const compColor =
              comp.percentage >= SUBJECT_ELIGIBILITY_THRESHOLD
                ? tokens.status.completed.text
                : tokens.status.dueSoon.text;

            return (
              <View
                key={comp.simKey}
                style={{
                  paddingHorizontal: 10,
                  paddingVertical: 8,
                  borderTopWidth: index > 0 ? 1 : 0,
                  borderTopColor: tokens.divider,
                  flexDirection: 'row',
                  alignItems: 'center',
                  justifyContent: 'space-between',
                  gap: 8,
                }}
              >
                <View style={{ flexDirection: 'row', alignItems: 'center', gap: 6, flex: 1 }}>
                  <CornerDownRight size={12} color={tokens.inkMuted} />
                  <View style={{ flex: 1 }}>
                    <Text
                      style={{
                        fontFamily: fonts.bodyBold,
                        fontSize: 12,
                        color: tokens.inkPrimary,
                      }}
                    >
                      {comp.label}
                    </Text>
                    <Text
                      style={{
                        fontFamily: fonts.bodyMedium,
                        fontSize: 11,
                        color: compColor,
                      }}
                    >
                      {comp.effectiveAttended}/{comp.effectiveConducted} •{' '}
                      {comp.percentage.toFixed(0)}%
                    </Text>
                  </View>
                </View>

                <View style={{ flexDirection: 'row', alignItems: 'center', gap: 6 }}>
                  <Pressable
                    onPress={() => {
                      triggerSelectionHaptic();
                      onSimulateAttend(comp.simKey, 1);
                    }}
                    style={({ pressed }) => ({
                      flexDirection: 'row',
                      alignItems: 'center',
                      gap: 3,
                      paddingHorizontal: 8,
                      paddingVertical: 5,
                      borderRadius: 8,
                      backgroundColor: tokens.status.completed.bg,
                      borderWidth: 1,
                      borderColor: tokens.status.completed.border,
                      opacity: pressed ? 0.8 : 1,
                    })}
                  >
                    <Plus size={10} color={tokens.status.completed.text} strokeWidth={2.6} />
                    <Text
                      style={{
                        fontFamily: fonts.bodyBold,
                        fontSize: 10.5,
                        color: tokens.status.completed.text,
                      }}
                    >
                      Attend{comp.simAttendDelta > 0 ? ` ${comp.simAttendDelta}` : ''}
                    </Text>
                  </Pressable>

                  <Pressable
                    onPress={() => {
                      triggerSelectionHaptic();
                      onSimulateMiss(comp.simKey, 1);
                    }}
                    style={({ pressed }) => ({
                      flexDirection: 'row',
                      alignItems: 'center',
                      gap: 3,
                      paddingHorizontal: 8,
                      paddingVertical: 5,
                      borderRadius: 8,
                      backgroundColor: tokens.status.urgent.bg,
                      borderWidth: 1,
                      borderColor: tokens.status.urgent.border,
                      opacity: pressed ? 0.8 : 1,
                    })}
                  >
                    <Minus size={10} color={tokens.status.urgent.text} strokeWidth={2.6} />
                    <Text
                      style={{
                        fontFamily: fonts.bodyBold,
                        fontSize: 10.5,
                        color: tokens.status.urgent.text,
                      }}
                    >
                      Skip{comp.simMissDelta > 0 ? ` ${comp.simMissDelta}` : ''}
                    </Text>
                  </Pressable>
                </View>
              </View>
            );
          })}
        </View>
      ) : null}

      {/* Footer Row: Minimal Advice + Direct Attend/Skip (Single Course) / Reset */}
      <View
        style={{
          flexDirection: 'row',
          alignItems: 'center',
          justifyContent: 'space-between',
          paddingTop: 8,
          borderTopWidth: 1,
          borderTopColor: tokens.divider,
          gap: 8,
        }}
      >
        <View style={{ flexDirection: 'row', alignItems: 'center', gap: 6, flex: 1 }}>
          <View
            style={{
              backgroundColor: statusToken.bg,
              borderColor: statusToken.border,
              borderWidth: 1,
              paddingHorizontal: 9,
              paddingVertical: 4,
              borderRadius: 999,
            }}
          >
            <Text
              numberOfLines={1}
              style={{
                fontFamily: fonts.bodyBold,
                fontSize: 11,
                color: statusToken.text,
              }}
            >
              {jointAdvice.message}
            </Text>
          </View>

          {group.hasSimulation && (
            <Pressable
              onPress={() => {
                triggerSelectionHaptic();
                onResetGroupSim(group.components.map((c) => c.simKey));
              }}
              accessibilityLabel={`Reset ${group.displayName}`}
              hitSlop={6}
              style={({ pressed }) => ({
                width: 26,
                height: 26,
                borderRadius: 8,
                backgroundColor: tokens.chipFill,
                borderWidth: 1,
                borderColor: tokens.chipBorder,
                alignItems: 'center',
                justifyContent: 'center',
                opacity: pressed ? 0.75 : 1,
              })}
            >
              <RotateCcw size={12} color={tokens.inkSecondary} />
            </Pressable>
          )}
        </View>

        {!isMultiComponent && group.components[0] && (
          <View style={{ flexDirection: 'row', alignItems: 'center', gap: 6 }}>
            <Pressable
              onPress={() => {
                triggerSelectionHaptic();
                onSimulateAttend(group.components[0].simKey, 1);
              }}
              style={({ pressed }) => ({
                flexDirection: 'row',
                alignItems: 'center',
                gap: 3,
                paddingHorizontal: 9,
                paddingVertical: 5,
                borderRadius: 8,
                backgroundColor: tokens.status.completed.bg,
                borderWidth: 1,
                borderColor: tokens.status.completed.border,
                opacity: pressed ? 0.8 : 1,
              })}
            >
              <Plus size={11} color={tokens.status.completed.text} strokeWidth={2.6} />
              <Text
                style={{
                  fontFamily: fonts.bodyBold,
                  fontSize: 11,
                  color: tokens.status.completed.text,
                }}
              >
                Attend{group.components[0].simAttendDelta > 0 ? ` ${group.components[0].simAttendDelta}` : ''}
              </Text>
            </Pressable>

            <Pressable
              onPress={() => {
                triggerSelectionHaptic();
                onSimulateMiss(group.components[0].simKey, 1);
              }}
              style={({ pressed }) => ({
                flexDirection: 'row',
                alignItems: 'center',
                gap: 3,
                paddingHorizontal: 9,
                paddingVertical: 5,
                borderRadius: 8,
                backgroundColor: tokens.status.urgent.bg,
                borderWidth: 1,
                borderColor: tokens.status.urgent.border,
                opacity: pressed ? 0.8 : 1,
              })}
            >
              <Minus size={11} color={tokens.status.urgent.text} strokeWidth={2.6} />
              <Text
                style={{
                  fontFamily: fonts.bodyBold,
                  fontSize: 11,
                  color: tokens.status.urgent.text,
                }}
              >
                Skip{group.components[0].simMissDelta > 0 ? ` ${group.components[0].simMissDelta}` : ''}
              </Text>
            </Pressable>
          </View>
        )}
      </View>
    </View>
  );
}
