import React, { memo, useCallback, useMemo, useRef, useState } from 'react';
import {
  AppState,
  FlatList,
  Platform,
  Pressable,
  RefreshControl,
  ScrollView,
  Text,
  TextInput,
  View,
} from 'react-native';
import { SafeAreaView } from 'react-native-safe-area-context';
import { router, useFocusEffect } from 'expo-router';
import {
  ChevronRight,
  GraduationCap,
  Info,
  KeyRound,
  MessageCircle,
  Search,
  ShieldCheck,
  Users,
  X,
} from 'lucide-react-native';
import { AppHeader } from '@/components/AppHeader';
import { RoomMember, UserRole } from '@/constants/mockData';
import { useApp, useThemeState } from '@/context/AppContext';
import { isDeviceOnline } from '@/lib/network';
import { triggerSelectionHaptic } from '@/utils/haptics';

type RoleFilter = 'all' | 'online' | 'cr_faculty' | 'student';

function getInitials(name: string): string {
  return (
    name
      .split(' ')
      .filter(Boolean)
      .slice(0, 2)
      .map((part) => part[0]?.toUpperCase() ?? '')
      .join('') || 'U'
  );
}

function getRoleRank(role: UserRole): number {
  if (role === 'admin') return 0;
  if (role === 'cr_faculty') return 1;
  return 2;
}

function resolveLatestLastSeenMs(
  memberLastSeenAt?: string,
  liveLastSeenAt?: string
): number | null {
  const memberMs = memberLastSeenAt ? Date.parse(memberLastSeenAt) : NaN;
  const liveMs = liveLastSeenAt ? Date.parse(liveLastSeenAt) : NaN;
  const hasMember = Number.isFinite(memberMs);
  const hasLive = Number.isFinite(liveMs);
  if (hasMember && hasLive) return Math.max(memberMs, liveMs);
  if (hasLive) return liveMs;
  if (hasMember) return memberMs;
  return null;
}

function formatPresenceLabel(
  isOnline: boolean,
  lastSeenMs: number | null,
  nowMs: number
): string {
  if (isOnline) return 'Online';
  if (lastSeenMs === null) return 'Offline';
  const diffMs = Math.max(0, nowMs - lastSeenMs);
  const diffMin = Math.floor(diffMs / 60_000);
  if (diffMin < 1) return 'Last seen just now';
  if (diffMin < 60) return `Last seen ${diffMin}m ago`;
  const diffHr = Math.floor(diffMin / 60);
  if (diffHr < 24) return `Last seen ${diffHr}h ago`;
  const diffDays = Math.floor(diffHr / 24);
  if (diffDays === 1) return 'Last seen yesterday';
  if (diffDays < 7) return `Last seen ${diffDays}d ago`;
  const formatted = new Date(lastSeenMs).toLocaleDateString(undefined, {
    month: 'short',
    day: 'numeric',
  });
  return `Last seen ${formatted}`;
}

const MemberCard = memo(function MemberCard({
  member,
  isSelf,
  isOnline,
  lastSeenMs,
  nowMs,
  fallbackRoomName,
  fallbackRoomCode,
}: {
  member: RoomMember;
  isSelf: boolean;
  isOnline: boolean;
  lastSeenMs: number | null;
  nowMs: number;
  fallbackRoomName?: string;
  fallbackRoomCode?: string;
}) {
  const { fonts, tokens } = useThemeState();
  const isAdminMember = member.role === 'admin';
  const isCrMember = member.role === 'cr_faculty';
  const initials = getInitials(member.fullName);

  const memberRoomName = member.roomName?.trim() || fallbackRoomName?.trim();
  const memberRoomCode = member.roomCode?.trim() || fallbackRoomCode?.trim();
  const roomSummary = [memberRoomName, memberRoomCode]
    .filter(Boolean)
    .join(' • ');
  const metaLine = [member.rollNumber, roomSummary || 'No Room Assigned']
    .filter(Boolean)
    .join(' • ');
  const presenceLabel = formatPresenceLabel(isOnline, lastSeenMs, nowMs);

  return (
    <View
      style={{
        backgroundColor: tokens.surface,
        borderRadius: 12,
        borderWidth: 1,
        borderColor: isSelf ? tokens.inkPrimary : tokens.surfaceBorder,
        paddingHorizontal: 14,
        paddingVertical: 12,
        flexDirection: 'row',
        alignItems: 'center',
        gap: 12,
      }}
    >
      {/* Initials Avatar with Live Status Dot */}
      <View style={{ position: 'relative' }}>
        <View
          style={{
            width: 40,
            height: 40,
            borderRadius: 10,
            backgroundColor: isAdminMember
              ? tokens.inkPrimary
              : isCrMember
              ? tokens.accentSoft
              : tokens.chipFill,
            borderWidth: 1,
            borderColor: isAdminMember
              ? tokens.inkPrimary
              : isCrMember
              ? tokens.accentBorder
              : tokens.chipBorder,
            alignItems: 'center',
            justifyContent: 'center',
          }}
        >
          <Text
            style={{
              fontFamily: fonts.bodyBold,
              fontSize: 14,
              color: isAdminMember
                ? tokens.canvas
                : isCrMember
                ? tokens.accentText
                : tokens.inkPrimary,
            }}
          >
            {initials}
          </Text>
        </View>
        <View
          style={{
            position: 'absolute',
            right: -2,
            bottom: -2,
            width: 12,
            height: 12,
            borderRadius: 6,
            backgroundColor: isOnline ? '#22C55E' : tokens.inkMuted,
            opacity: isOnline ? 1 : 0.45,
            borderWidth: 2,
            borderColor: tokens.surface,
          }}
        />
      </View>

      {/* Name, Roll Number & Presence */}
      <View style={{ flex: 1, gap: 2 }}>
        <View
          style={{
            flexDirection: 'row',
            alignItems: 'center',
            gap: 6,
          }}
        >
          <Text
            numberOfLines={1}
            style={{
              flexShrink: 1,
              fontFamily: fonts.bodyBold,
              fontSize: 14,
              color: tokens.inkPrimary,
            }}
          >
            {member.fullName}
          </Text>
          {isSelf && (
            <View
              style={{
                paddingHorizontal: 6,
                paddingVertical: 1.5,
                borderRadius: 999,
                backgroundColor: tokens.accentSoft,
                borderWidth: 1,
                borderColor: tokens.accentBorder,
              }}
            >
              <Text
                style={{
                  fontFamily: fonts.bodyBold,
                  fontSize: 9.5,
                  color: tokens.accentText,
                }}
              >
                You
              </Text>
            </View>
          )}
        </View>

        <Text
          numberOfLines={1}
          style={{
            fontFamily: fonts.bodyRegular,
            fontSize: 11.5,
            color: tokens.inkMuted,
          }}
        >
          {metaLine}
        </Text>

        <View
          style={{
            flexDirection: 'row',
            alignItems: 'center',
            gap: 5,
            marginTop: 1,
          }}
        >
          <View
            style={{
              width: 6,
              height: 6,
              borderRadius: 3,
              backgroundColor: isOnline
                ? tokens.status.completed.text
                : tokens.inkMuted,
              opacity: isOnline ? 1 : 0.65,
            }}
          />
          <Text
            numberOfLines={1}
            style={{
              fontFamily: isOnline ? fonts.bodyBold : fonts.bodyMedium,
              fontSize: 11,
              color: isOnline ? tokens.status.completed.text : tokens.inkMuted,
            }}
          >
            {presenceLabel}
          </Text>
        </View>
      </View>

      {/* Role Badge */}
      <View
        style={{
          flexDirection: 'row',
          alignItems: 'center',
          gap: 4,
          paddingHorizontal: 9,
          paddingVertical: 4,
          borderRadius: 999,
          backgroundColor: isAdminMember
            ? tokens.heroBg
            : isCrMember
            ? tokens.accentSoft
            : tokens.chipFill,
          borderWidth: 1,
          borderColor: isAdminMember
            ? tokens.heroBorder
            : isCrMember
            ? tokens.accentBorder
            : tokens.chipBorder,
        }}
      >
        {isAdminMember ? (
          <KeyRound size={11} color={tokens.heroText} strokeWidth={2.2} />
        ) : isCrMember ? (
          <ShieldCheck size={11.5} color={tokens.accentText} strokeWidth={2.2} />
        ) : (
          <GraduationCap
            size={11.5}
            color={tokens.inkSecondary}
            strokeWidth={2.1}
          />
        )}
        <Text
          style={{
            fontFamily: fonts.bodyBold,
            fontSize: 10,
            color: isAdminMember
              ? tokens.heroText
              : isCrMember
              ? tokens.accentText
              : tokens.inkSecondary,
          }}
        >
          {isAdminMember
            ? 'Admin'
            : isCrMember
            ? 'CR'
            : 'Student'}
        </Text>
      </View>
    </View>
  );
});

export default function MembersScreen() {
  const {
    fonts,
    tokens,
    role,
    isAuthenticated,
    profile,
    rooms,
    roomMembers,
    roomMembersUnavailable,
    onlineMemberIds,
    memberLastSeenMap,
    searchQuery,
    refreshRemoteData,
    refreshRoomMembers,
  } = useApp();

  const isAdmin = role === 'admin';
  const [localSearch, setLocalSearch] = useState('');
  const [roleFilter, setRoleFilter] = useState<RoleFilter>('all');
  const [refreshing, setRefreshing] = useState(false);
  const [nowMs, setNowMs] = useState(() => Date.now());
  const lastMemberRefreshRef = useRef(0);

  useFocusEffect(
    useCallback(() => {
      const now = Date.now();
      setNowMs(now);
      if (now - lastMemberRefreshRef.current > 30_000) {
        lastMemberRefreshRef.current = now;
        void refreshRoomMembers();
      }
      const ticker = setInterval(() => {
        if (Platform.OS === 'web' || AppState.currentState === 'active') {
          setNowMs(Date.now());
        }
      }, 60_000);
      return () => clearInterval(ticker);
    }, [refreshRoomMembers])
  );

  const handleRefresh = useCallback(async () => {
    setRefreshing(true);
    try {
      setNowMs(Date.now());
      await refreshRemoteData();
    } finally {
      setRefreshing(false);
    }
  }, [refreshRemoteData]);

  const isMemberOnline = useCallback(
    (memberId: string) => {
      if (memberId === profile.id) {
        return isAuthenticated && isDeviceOnline();
      }
      return Boolean(onlineMemberIds[memberId]);
    },
    [isAuthenticated, onlineMemberIds, profile.id]
  );

  // Strictly scope to the user's own assigned room
  const scopedMembers = useMemo(() => {
    if (!profile.roomId) return [];
    const base = roomMembers.filter((m) => m.roomId === profile.roomId);

    return [...base].sort((a, b) => {
      const rankDiff = getRoleRank(a.role) - getRoleRank(b.role);
      if (rankDiff !== 0) return rankDiff;
      const aOnline = isMemberOnline(a.id) ? 1 : 0;
      const bOnline = isMemberOnline(b.id) ? 1 : 0;
      if (aOnline !== bOnline) return bOnline - aOnline;
      const aLastSeen =
        resolveLatestLastSeenMs(a.lastSeenAt, memberLastSeenMap[a.id]) ?? 0;
      const bLastSeen =
        resolveLatestLastSeenMs(b.lastSeenAt, memberLastSeenMap[b.id]) ?? 0;
      if (aLastSeen !== bLastSeen) return bLastSeen - aLastSeen;
      return a.fullName.localeCompare(b.fullName);
    });
  }, [isMemberOnline, memberLastSeenMap, profile.roomId, roomMembers]);

  const summary = useMemo(() => {
    let crCount = 0;
    let studentCount = 0;
    let adminCount = 0;
    let onlineCount = 0;
    for (const m of scopedMembers) {
      if (isMemberOnline(m.id)) onlineCount += 1;
      if (m.role === 'cr_faculty') crCount += 1;
      else if (m.role === 'admin') adminCount += 1;
      else studentCount += 1;
    }
    return {
      total: scopedMembers.length,
      onlineCount,
      crCount,
      studentCount,
      adminCount,
    };
  }, [isMemberOnline, scopedMembers]);

  const myRoom = useMemo(
    () =>
      profile.roomId
        ? rooms.find((r) => r.id === profile.roomId) ?? null
        : null,
    [profile.roomId, rooms]
  );

  const resolvedRoomName =
    myRoom?.roomName ??
    scopedMembers.find((m) => m.roomName)?.roomName ??
    profile.roomName;

  const resolvedRoomCode =
    myRoom?.secretCode ??
    scopedMembers.find((m) => m.roomCode)?.roomCode ??
    profile.roomCode;

  const resolvedSemesterBadge =
    myRoom?.semesterBadge ??
    scopedMembers.find((m) => m.semesterBadge)?.semesterBadge ??
    profile.semesterBadge;

  const combinedSearch = (localSearch || searchQuery).trim().toLowerCase();

  const visibleMembers = useMemo(() => {
    return scopedMembers.filter((m) => {
      if (roleFilter === 'online' && !isMemberOnline(m.id)) return false;
      if (
        roleFilter !== 'all' &&
        roleFilter !== 'online' &&
        m.role !== roleFilter
      ) {
        return false;
      }
      if (!combinedSearch) return true;
      const memberRoomName = (m.roomName ?? resolvedRoomName ?? '').toLowerCase();
      const memberRoomCode = (m.roomCode ?? resolvedRoomCode ?? '').toLowerCase();
      return (
        m.fullName.toLowerCase().includes(combinedSearch) ||
        m.rollNumber.toLowerCase().includes(combinedSearch) ||
        memberRoomName.includes(combinedSearch) ||
        memberRoomCode.includes(combinedSearch)
      );
    });
  }, [
    combinedSearch,
    isMemberOnline,
    resolvedRoomCode,
    resolvedRoomName,
    roleFilter,
    scopedMembers,
  ]);

  const roomTitle =
    resolvedRoomName ??
    (profile.roomId ? 'Your Class Room' : 'No Room Assigned');

  const roomCodeBadge = resolvedRoomCode ?? 'UNASSIGNED';

  const keyExtractor = useCallback((member: RoomMember) => member.id, []);

  const renderMemberItem = useCallback(
    ({ item: member }: { item: RoomMember }) => (
      <View style={{ marginBottom: 9 }}>
        <MemberCard
          member={member}
          isSelf={member.id === profile.id}
          isOnline={isMemberOnline(member.id)}
          lastSeenMs={resolveLatestLastSeenMs(
            member.lastSeenAt,
            memberLastSeenMap[member.id]
          )}
          nowMs={nowMs}
          fallbackRoomName={resolvedRoomName}
          fallbackRoomCode={resolvedRoomCode}
        />
      </View>
    ),
    [
      isMemberOnline,
      memberLastSeenMap,
      nowMs,
      profile.id,
      resolvedRoomCode,
      resolvedRoomName,
    ]
  );

  const listHeader = (
    <View style={{ gap: 12 }}>
        {/* Room Summary Card */}
        <View
          style={{
            backgroundColor: tokens.surface,
            borderRadius: 18,
            borderWidth: 1,
            borderColor: tokens.surfaceBorder,
            padding: 14,
            gap: 12,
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
            <View style={{ flexDirection: 'row', alignItems: 'center', gap: 10, flex: 1 }}>
              <View
                style={{
                  width: 38,
                  height: 38,
                  borderRadius: 12,
                  backgroundColor: tokens.accentSoft,
                  borderWidth: 1,
                  borderColor: tokens.accentBorder,
                  alignItems: 'center',
                  justifyContent: 'center',
                }}
              >
                <Users size={18} color={tokens.accentText} strokeWidth={2.1} />
              </View>
              <View style={{ flex: 1, gap: 1 }}>
                <Text
                  numberOfLines={1}
                  style={{
                    fontFamily: fonts.bodyBold,
                    fontSize: 15,
                    color: tokens.inkPrimary,
                  }}
                >
                  {roomTitle}
                </Text>
                <Text
                  numberOfLines={1}
                  style={{
                    fontFamily: fonts.bodyRegular,
                    fontSize: 11.5,
                    color: tokens.inkMuted,
                  }}
                >
                  {resolvedSemesterBadge}
                </Text>
              </View>
            </View>

            <View
              style={{
                paddingHorizontal: 10,
                paddingVertical: 5,
                borderRadius: 999,
                backgroundColor: tokens.accentSoft,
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
                {roomCodeBadge}
              </Text>
            </View>
          </View>

          {/* Role Breakdown Strip */}
          <View style={{ flexDirection: 'row', flexWrap: 'wrap', gap: 8 }}>
            <View
              style={{
                flexDirection: 'row',
                alignItems: 'center',
                gap: 6,
                paddingHorizontal: 10,
                paddingVertical: 5,
                borderRadius: 10,
                backgroundColor: tokens.status.completed.bg,
                borderWidth: 1,
                borderColor: tokens.status.completed.border,
              }}
            >
              <View
                style={{
                  width: 7,
                  height: 7,
                  borderRadius: 3.5,
                  backgroundColor: '#22C55E',
                }}
              />
              <Text
                style={{
                  fontFamily: fonts.bodyMedium,
                  fontSize: 11.5,
                  color: tokens.status.completed.text,
                }}
              >
                Online:{' '}
                <Text style={{ fontFamily: fonts.bodyBold }}>
                  {summary.onlineCount}
                </Text>
              </Text>
            </View>

            <View
              style={{
                paddingHorizontal: 10,
                paddingVertical: 5,
                borderRadius: 10,
                backgroundColor: tokens.chipFill,
                borderWidth: 1,
                borderColor: tokens.chipBorder,
              }}
            >
              <Text
                style={{
                  fontFamily: fonts.bodyMedium,
                  fontSize: 11.5,
                  color: tokens.inkSecondary,
                }}
              >
                Total:{' '}
                <Text
                  style={{ fontFamily: fonts.bodyBold, color: tokens.inkPrimary }}
                >
                  {summary.total}
                </Text>
              </Text>
            </View>

            <View
              style={{
                paddingHorizontal: 10,
                paddingVertical: 5,
                borderRadius: 10,
                backgroundColor: tokens.accentSoft,
                borderWidth: 1,
                borderColor: tokens.accentBorder,
              }}
            >
              <Text
                style={{
                  fontFamily: fonts.bodyMedium,
                  fontSize: 11.5,
                  color: tokens.accentText,
                }}
              >
                CR:{' '}
                <Text style={{ fontFamily: fonts.bodyBold }}>
                  {summary.crCount}
                </Text>
              </Text>
            </View>

            <View
              style={{
                paddingHorizontal: 10,
                paddingVertical: 5,
                borderRadius: 10,
                backgroundColor: tokens.chipFill,
                borderWidth: 1,
                borderColor: tokens.chipBorder,
              }}
            >
              <Text
                style={{
                  fontFamily: fonts.bodyMedium,
                  fontSize: 11.5,
                  color: tokens.inkSecondary,
                }}
              >
                Students:{' '}
                <Text
                  style={{ fontFamily: fonts.bodyBold, color: tokens.inkPrimary }}
                >
                  {summary.studentCount}
                </Text>
              </Text>
            </View>

            {summary.adminCount > 0 && (
              <View
                style={{
                  paddingHorizontal: 10,
                  paddingVertical: 5,
                  borderRadius: 10,
                  backgroundColor: tokens.chipFill,
                  borderWidth: 1,
                  borderColor: tokens.chipBorder,
                }}
              >
                <Text
                  style={{
                    fontFamily: fonts.bodyMedium,
                    fontSize: 11.5,
                    color: tokens.inkSecondary,
                  }}
                >
                  Admin:{' '}
                  <Text
                    style={{
                      fontFamily: fonts.bodyBold,
                      color: tokens.inkPrimary,
                    }}
                  >
                    {summary.adminCount}
                  </Text>
                </Text>
              </View>
            )}
          </View>

          {/* Room Chat Entry */}
          <Pressable
            onPress={() => {
              triggerSelectionHaptic();
              router.push('/room-chat' as never);
            }}
            accessibilityRole="button"
            accessibilityLabel="Open room member chat"
            style={({ pressed }) => ({
              marginTop: 4,
              flexDirection: 'row',
              alignItems: 'center',
              justifyContent: 'space-between',
              paddingHorizontal: 12,
              paddingVertical: 10,
              borderRadius: 10,
              backgroundColor: tokens.inkPrimary,
              opacity: pressed ? 0.86 : 1,
            })}
          >
            <View style={{ flexDirection: 'row', alignItems: 'center', gap: 8 }}>
              <MessageCircle size={15} color={tokens.canvas} strokeWidth={2.1} />
              <Text
                style={{
                  fontFamily: fonts.bodyBold,
                  fontSize: 13,
                  color: tokens.canvas,
                }}
              >
                Room Chat
              </Text>
            </View>
            <ChevronRight size={15} color={tokens.canvas} />
          </Pressable>
        </View>

        {/* Notice if DB RPC hasn't been deployed yet for non-admin users */}
        {!isAdmin && roomMembersUnavailable && (
          <View
            style={{
              backgroundColor: tokens.accentSoft,
              borderRadius: 14,
              borderWidth: 1,
              borderColor: tokens.accentBorder,
              padding: 12,
              flexDirection: 'row',
              alignItems: 'flex-start',
              gap: 10,
            }}
          >
            <Info
              size={16}
              color={tokens.accentText}
              style={{ marginTop: 1 }}
            />
            <Text
              style={{
                flex: 1,
                fontFamily: fonts.bodyMedium,
                fontSize: 12,
                lineHeight: 17,
                color: tokens.inkPrimary,
              }}
            >
              Room directory sync needs the updated Supabase SQL function (
              <Text style={{ fontFamily: fonts.bodyBold }}>get_room_members</Text>
              ) before classmates appear here.
            </Text>
          </View>
        )}

        {/* Search Input */}
        <View
          style={{
            flexDirection: 'row',
            alignItems: 'center',
            backgroundColor: tokens.surface,
            borderRadius: 10,
            borderWidth: 1,
            borderColor: tokens.surfaceBorder,
            paddingHorizontal: 12,
            height: 40,
            gap: 8,
          }}
        >
          <Search size={15} color={tokens.inkMuted} />
          <TextInput
            value={localSearch}
            onChangeText={setLocalSearch}
            placeholder="Search members by name or roll number..."
            placeholderTextColor={tokens.inkMuted}
            style={{
              flex: 1,
              fontFamily: fonts.bodyRegular,
              fontSize: 13.5,
              color: tokens.inkPrimary,
              paddingVertical: 0,
            }}
          />
          {localSearch.length > 0 && (
            <Pressable
              onPress={() => setLocalSearch('')}
              hitSlop={8}
              accessibilityRole="button"
              accessibilityLabel="Clear search"
            >
              <X size={14} color={tokens.inkMuted} />
            </Pressable>
          )}
        </View>

        {/* Role Filter Pills */}
        <ScrollView
          horizontal
          showsHorizontalScrollIndicator={false}
          contentContainerStyle={{ gap: 8, paddingVertical: 2 }}
        >
          {(
            [
              { key: 'all', label: `All (${summary.total})` },
              { key: 'online', label: `Online (${summary.onlineCount})` },
              { key: 'cr_faculty', label: `CR (${summary.crCount})` },
              { key: 'student', label: `Students (${summary.studentCount})` },
            ] as { key: RoleFilter; label: string }[]
          ).map((item) => {
            const active = roleFilter === item.key;
            return (
              <Pressable
                key={item.key}
                onPress={() => {
                  triggerSelectionHaptic();
                  setRoleFilter(item.key);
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
                  {item.label}
                </Text>
              </Pressable>
            );
          })}
        </ScrollView>
    </View>
  );

  return (
    <SafeAreaView
      edges={['top']}
      style={{ flex: 1, backgroundColor: tokens.canvas }}
    >
      <AppHeader
        title="Members"
        subtitle={
          summary.total > 0
            ? `${summary.total} ${summary.total === 1 ? 'member' : 'members'} • ${summary.onlineCount} online`
            : '0 members'
        }
      />

      <FlatList
        data={visibleMembers}
        keyExtractor={keyExtractor}
        ListHeaderComponent={listHeader}
        ListHeaderComponentStyle={{ marginBottom: 12 }}
        showsVerticalScrollIndicator={false}
        initialNumToRender={12}
        maxToRenderPerBatch={10}
        windowSize={7}
        removeClippedSubviews
        contentContainerStyle={{
          padding: 16,
          paddingBottom: 112,
        }}
        refreshControl={
          <RefreshControl
            refreshing={refreshing}
            onRefresh={handleRefresh}
            tintColor={tokens.accentText}
          />
        }
        renderItem={renderMemberItem}
        ListEmptyComponent={
          <View
            style={{
              backgroundColor: tokens.surface,
              borderRadius: 18,
              borderWidth: 1,
              borderColor: tokens.surfaceBorder,
              padding: 24,
              alignItems: 'center',
              gap: 8,
            }}
          >
            <Users size={28} color={tokens.inkMuted} />
            <Text
              style={{
                fontFamily: fonts.displaySemiBold,
                fontSize: 14.5,
                color: tokens.inkPrimary,
              }}
            >
              {!profile.roomId ? 'No room assigned' : 'No matching members'}
            </Text>
            <Text
              style={{
                fontFamily: fonts.bodyRegular,
                fontSize: 12,
                color: tokens.inkMuted,
                textAlign: 'center',
              }}
            >
              {!profile.roomId
                ? 'Join or assign a class room to view its members.'
                : scopedMembers.length === 0
                ? 'Members registered in this class room will appear here.'
                : 'Try clearing the search query or switching the role filter.'}
            </Text>
            {(localSearch.length > 0 || roleFilter !== 'all') && (
              <Pressable
                onPress={() => {
                  triggerSelectionHaptic();
                  setLocalSearch('');
                  setRoleFilter('all');
                }}
                style={{
                  marginTop: 4,
                  paddingHorizontal: 14,
                  paddingVertical: 7,
                  borderRadius: 999,
                  backgroundColor: tokens.accentSoft,
                  borderWidth: 1,
                  borderColor: tokens.accentBorder,
                }}
              >
                <Text
                  style={{
                    fontFamily: fonts.bodyBold,
                    fontSize: 12,
                    color: tokens.accentText,
                  }}
                >
                  Reset filters
                </Text>
              </Pressable>
            )}
          </View>
        }
      />
    </SafeAreaView>
  );
}
