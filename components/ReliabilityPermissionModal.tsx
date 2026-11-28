import React from 'react';
import {
  ActivityIndicator,
  Modal,
  Pressable,
  ScrollView,
  Text,
  View,
} from 'react-native';
import {
  AlarmClock,
  BellRing,
  CheckCircle2,
  RefreshCw,
  ShieldAlert,
  ShieldCheck,
  X,
} from 'lucide-react-native';
import { useApp } from '@/context/AppContext';
import { fonts } from '@/theme/tokens';

interface PermissionRowProps {
  title: string;
  subtitle: string;
  statusLabel: string;
  state: 'allowed' | 'needed' | 'manual';
  actionLabel?: string;
  onAction?: () => void;
  icon: React.ReactNode;
}

function PermissionRow({
  title,
  subtitle,
  statusLabel,
  state,
  actionLabel,
  onAction,
  icon,
}: PermissionRowProps) {
  const { tokens } = useApp();

  const statusColor =
    state === 'allowed'
      ? tokens.status.completed.text
      : state === 'needed'
        ? tokens.status.urgent.text
        : tokens.status.dueSoon.text;
  const statusBg =
    state === 'allowed'
      ? tokens.status.completed.bg
      : state === 'needed'
        ? tokens.status.urgent.bg
        : tokens.status.dueSoon.bg;

  return (
    <View
      style={{
        backgroundColor: tokens.inputFill,
        borderRadius: 14,
        borderWidth: 1,
        borderColor:
          state === 'needed' ? tokens.status.urgent.border : tokens.surfaceBorder,
        padding: 12,
        gap: 8,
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
        <View
          style={{
            flexDirection: 'row',
            alignItems: 'center',
            gap: 10,
            flex: 1,
          }}
        >
          <View
            style={{
              width: 34,
              height: 34,
              borderRadius: 10,
              backgroundColor: tokens.surface,
              borderWidth: 1,
              borderColor: tokens.surfaceBorder,
              alignItems: 'center',
              justifyContent: 'center',
            }}
          >
            {icon}
          </View>
          <View style={{ flex: 1 }}>
            <Text
              style={{
                fontFamily: fonts.bodyBold,
                fontSize: 13.5,
                color: tokens.inkPrimary,
              }}
            >
              {title}
            </Text>
            <Text
              style={{
                fontFamily: fonts.bodyRegular,
                fontSize: 11.5,
                color: tokens.inkSecondary,
                marginTop: 1,
              }}
            >
              {subtitle}
            </Text>
          </View>
        </View>

        <View
          style={{
            flexDirection: 'row',
            alignItems: 'center',
            gap: 4,
            backgroundColor: statusBg,
            borderRadius: 999,
            paddingHorizontal: 8,
            paddingVertical: 4,
          }}
        >
          {state === 'allowed' ? (
            <CheckCircle2 size={12} color={statusColor} strokeWidth={2.4} />
          ) : (
            <ShieldAlert size={12} color={statusColor} strokeWidth={2.4} />
          )}
          <Text
            style={{
              fontFamily: fonts.bodyBold,
              fontSize: 10,
              color: statusColor,
            }}
          >
            {statusLabel}
          </Text>
        </View>
      </View>

      {actionLabel && onAction && state !== 'allowed' ? (
        <Pressable
          onPress={onAction}
          style={({ pressed }) => ({
            alignSelf: 'flex-end',
            paddingHorizontal: 12,
            paddingVertical: 7,
            borderRadius: 9,
            backgroundColor:
              state === 'needed' ? tokens.accent : tokens.chipFill,
            borderWidth: state === 'needed' ? 0 : 1,
            borderColor: tokens.chipBorder,
            opacity: pressed ? 0.8 : 1,
          })}
        >
          <Text
            style={{
              fontFamily: fonts.bodyBold,
              fontSize: 11.5,
              color: state === 'needed' ? tokens.accentInk : tokens.inkPrimary,
            }}
          >
            {actionLabel}
          </Text>
        </Pressable>
      ) : null}
    </View>
  );
}

export function ReliabilityPermissionModal() {
  const {
    tokens,
    reliabilityStatus,
    reliabilityPromptVisible,
    checkingReliability,
    refreshReliabilityStatus,
    requestBatteryAndAutoStartPermission,
    dismissReliabilityPrompt,
  } = useApp();

  if (!reliabilityPromptVisible) return null;

  const status = reliabilityStatus;
  const notificationsAllowed = status?.notificationsAllowed ?? false;
  const exactAlarmsAllowed = status?.exactAlarmsAllowed ?? true;
  const allCriticalAllowed = status?.allCriticalAllowed ?? false;

  return (
    <Modal
      visible={reliabilityPromptVisible}
      transparent
      animationType="fade"
      statusBarTranslucent
      onRequestClose={() => dismissReliabilityPrompt(allCriticalAllowed ? 0 : 24)}
    >
      <View
        style={{
          flex: 1,
          backgroundColor: 'rgba(0, 0, 0, 0.72)',
          alignItems: 'center',
          justifyContent: 'center',
          padding: 18,
        }}
      >
        <View
          accessibilityRole="alert"
          style={{
            width: '100%',
            maxWidth: 420,
            maxHeight: '88%',
            backgroundColor: tokens.surface,
            borderRadius: 22,
            borderWidth: 1,
            borderColor: allCriticalAllowed
              ? 'rgba(22, 163, 74, 0.5)'
              : tokens.accentBorder,
            padding: 18,
            gap: 14,
            shadowColor: '#000',
            shadowOffset: { width: 0, height: 12 },
            shadowOpacity: 0.28,
            shadowRadius: 24,
            elevation: 14,
          }}
        >
          {/* Header */}
          <View
            style={{
              flexDirection: 'row',
              alignItems: 'flex-start',
              justifyContent: 'space-between',
              gap: 12,
            }}
          >
            <View
              style={{
                flexDirection: 'row',
                alignItems: 'center',
                gap: 10,
                flex: 1,
              }}
            >
              <View
                style={{
                  width: 40,
                  height: 40,
                  borderRadius: 12,
                  backgroundColor: allCriticalAllowed
                    ? 'rgba(22, 163, 74, 0.14)'
                    : tokens.accentSoft,
                  borderWidth: 1,
                  borderColor: allCriticalAllowed
                    ? 'rgba(22, 163, 74, 0.4)'
                    : tokens.accentBorder,
                  alignItems: 'center',
                  justifyContent: 'center',
                }}
              >
                {allCriticalAllowed ? (
                  <ShieldCheck size={20} color="#16A34A" strokeWidth={2.2} />
                ) : (
                  <BellRing
                    size={20}
                    color={tokens.accent}
                    strokeWidth={2.2}
                  />
                )}
              </View>
              <View style={{ flex: 1 }}>
                <Text
                  style={{
                    fontFamily: fonts.bodyBold,
                    fontSize: 10,
                    letterSpacing: 0.5,
                    color: allCriticalAllowed ? '#16A34A' : tokens.accent,
                  }}
                >
                  {allCriticalAllowed
                    ? 'NOTIFICATIONS READY'
                    : 'ALERTS & REMINDERS SETUP'}
                </Text>
                <Text
                  style={{
                    fontFamily: fonts.displayBold,
                    fontSize: 16.5,
                    color: tokens.inkPrimary,
                    marginTop: 2,
                  }}
                >
                  Notification &amp; Alarm Check
                </Text>
              </View>
            </View>

            <Pressable
              onPress={() =>
                dismissReliabilityPrompt(allCriticalAllowed ? 0 : 24)
              }
              accessibilityLabel="Close permission check modal"
              style={({ pressed }) => ({
                width: 30,
                height: 30,
                borderRadius: 9,
                backgroundColor: tokens.chipFill,
                alignItems: 'center',
                justifyContent: 'center',
                opacity: pressed ? 0.75 : 1,
              })}
            >
              <X size={16} color={tokens.inkSecondary} strokeWidth={2.3} />
            </Pressable>
          </View>

          <Text
            style={{
              fontFamily: fonts.bodyMedium,
              fontSize: 13,
              lineHeight: 22,
              color: tokens.inkSecondary,
            }}
          >
            Allow phone notifications and exact alarms for deadline reminders without disabling battery saving.
          </Text>

          <ScrollView
            showsVerticalScrollIndicator={false}
            contentContainerStyle={{ gap: 10 }}
          >
            <PermissionRow
              title="Phone Notifications"
              subtitle="Displays Firebase push updates & deadline alerts in your shade."
              statusLabel={notificationsAllowed ? 'Allowed' : 'Blocked'}
              state={notificationsAllowed ? 'allowed' : 'needed'}
              actionLabel="Allow Notifications"
              onAction={() => {
                void requestBatteryAndAutoStartPermission('notifications');
              }}
              icon={
                <BellRing
                  size={17}
                  color={notificationsAllowed ? '#16A34A' : tokens.accent}
                />
              }
            />

            <PermissionRow
              title="Exact Deadline Alarms"
              subtitle="Triggers scheduled 2-hour and 15-minute reminders accurately."
              statusLabel={exactAlarmsAllowed ? 'Allowed' : 'Permission Needed'}
              state={exactAlarmsAllowed ? 'allowed' : 'needed'}
              actionLabel="Allow Exact Alarms"
              onAction={() => {
                void requestBatteryAndAutoStartPermission('exact-alarm');
              }}
              icon={
                <AlarmClock
                  size={17}
                  color={exactAlarmsAllowed ? '#16A34A' : tokens.accent}
                />
              }
            />
          </ScrollView>

          {/* Footer Actions */}
          <View style={{ gap: 8 }}>
            <Pressable
              onPress={() => {
                if (allCriticalAllowed) {
                  dismissReliabilityPrompt(0);
                } else {
                  void requestBatteryAndAutoStartPermission('next');
                }
              }}
              style={({ pressed }) => ({
                flexDirection: 'row',
                alignItems: 'center',
                justifyContent: 'center',
                gap: 8,
                backgroundColor: allCriticalAllowed ? '#16A34A' : tokens.accent,
                borderRadius: 13,
                paddingVertical: 13,
                opacity: pressed ? 0.85 : 1,
              })}
            >
              {allCriticalAllowed ? (
                <CheckCircle2 size={17} color="#FFFFFF" strokeWidth={2.3} />
              ) : (
                <BellRing size={17} color={tokens.accentInk} strokeWidth={2.3} />
              )}
              <Text
                style={{
                  fontFamily: fonts.bodyBold,
                  fontSize: 13.5,
                  color: allCriticalAllowed ? '#FFFFFF' : tokens.accentInk,
                }}
              >
                {allCriticalAllowed
                  ? 'All Critical Permissions Allowed'
                  : 'Allow Required Permissions'}
              </Text>
            </Pressable>

            <View style={{ flexDirection: 'row', gap: 8 }}>
              <Pressable
                onPress={() => {
                  void refreshReliabilityStatus(false);
                }}
                disabled={checkingReliability}
                style={({ pressed }) => ({
                  flex: 1,
                  flexDirection: 'row',
                  alignItems: 'center',
                  justifyContent: 'center',
                  gap: 6,
                  paddingVertical: 10,
                  borderRadius: 11,
                  backgroundColor: tokens.chipFill,
                  borderWidth: 1,
                  borderColor: tokens.chipBorder,
                  opacity: pressed ? 0.78 : 1,
                })}
              >
                {checkingReliability ? (
                  <ActivityIndicator size="small" color={tokens.accent} />
                ) : (
                  <RefreshCw
                    size={13.5}
                    color={tokens.inkPrimary}
                    strokeWidth={2.2}
                  />
                )}
                <Text
                  style={{
                    fontFamily: fonts.bodyBold,
                    fontSize: 12,
                    color: tokens.inkPrimary,
                  }}
                >
                  Re-Check Status
                </Text>
              </Pressable>

              {!allCriticalAllowed ? (
                <Pressable
                  onPress={() => dismissReliabilityPrompt(24)}
                  style={({ pressed }) => ({
                    flex: 1,
                    alignItems: 'center',
                    justifyContent: 'center',
                    paddingVertical: 10,
                    borderRadius: 11,
                    backgroundColor: tokens.inputFill,
                    borderWidth: 1,
                    borderColor: tokens.surfaceBorder,
                    opacity: pressed ? 0.78 : 1,
                  })}
                >
                  <Text
                    style={{
                      fontFamily: fonts.bodyMedium,
                      fontSize: 12,
                      color: tokens.inkSecondary,
                    }}
                  >
                    Remind Later
                  </Text>
                </Pressable>
              ) : null}
            </View>
          </View>
        </View>
      </View>
    </Modal>
  );
}
