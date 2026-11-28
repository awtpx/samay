import React, { useEffect, useMemo, useState } from 'react';
import {
  ActivityIndicator,
  Pressable,
  ScrollView,
  Text,
  TextInput,
  View,
} from 'react-native';
import {
  ArrowRightLeft,
  Check,
  Pencil,
  Search,
  Shield,
  Trash2,
  UserCheck,
  Users,
  X,
} from 'lucide-react-native';
import { ClassRoom, RoomParticipant, UserRole } from '@/constants/mockData';
import { useApp } from '@/context/AppContext';
import { fonts } from '@/theme/tokens';
import { triggerSelectionHaptic } from '@/utils/haptics';

type RoleFilter = 'all' | 'cr_faculty' | 'student';

interface DashboardPeoplePanelProps {
  selectedRoomId: string;
  onSelectRoom: (roomId: string) => void;
  isDesktop: boolean;
  onFeedback: (fb: { type: 'error' | 'ok'; text: string } | null) => void;
}

function getRoleBadgeMeta(role: UserRole) {
  if (role === 'admin') return 'ADMIN';
  if (role === 'cr_faculty') return 'CR';
  return 'STUDENT';
}

export function DashboardPeoplePanel({
  selectedRoomId,
  onSelectRoom,
  isDesktop,
  onFeedback,
}: DashboardPeoplePanelProps) {
  const {
    tokens,
    rooms,
    participants,
    updateParticipantRole,
    assignParticipantRoom,
    updateParticipantDetails,
    removeParticipant,
  } = useApp();

  const [roomScope, setRoomScope] = useState<string>(selectedRoomId || 'ALL');
  const [roleFilter, setRoleFilter] = useState<RoleFilter>('all');
  const [query, setQuery] = useState('');
  const [busyId, setBusyId] = useState<string | null>(null);
  const [movingUserId, setMovingUserId] = useState<string | null>(null);
  const [editingUserId, setEditingUserId] = useState<string | null>(null);
  const [confirmDeleteUserId, setConfirmDeleteUserId] = useState<string | null>(
    null
  );
  const [editFullName, setEditFullName] = useState('');
  const [editRollNumber, setEditRollNumber] = useState('');
  const [editEmail, setEditEmail] = useState('');
  const [editPassword, setEditPassword] = useState('');
  const [editRoomId, setEditRoomId] = useState('');

  useEffect(() => {
    if (selectedRoomId && rooms.some((r) => r.id === selectedRoomId)) {
      setRoomScope(selectedRoomId);
    } else if (roomScope !== 'ALL' && roomScope !== 'UNASSIGNED') {
      setRoomScope(rooms[0]?.id ?? 'ALL');
    }
  }, [selectedRoomId, rooms]);

  const roomById = useMemo(() => {
    const map = new Map<string, ClassRoom>();
    for (const r of rooms) {
      map.set(r.id, r);
    }
    return map;
  }, [rooms]);

  const roomStats = useMemo(() => {
    const counts = new Map<string, { total: number; cr: number; students: number }>();
    let unassigned = 0;
    for (const p of participants) {
      if (!p.roomId || !roomById.has(p.roomId)) {
        unassigned += 1;
        continue;
      }
      const current = counts.get(p.roomId) ?? { total: 0, cr: 0, students: 0 };
      current.total += 1;
      if (p.role === 'cr_faculty') current.cr += 1;
      if (p.role === 'student') current.students += 1;
      counts.set(p.roomId, current);
    }
    return { counts, unassigned };
  }, [participants, roomById]);

  const scopedParticipants = useMemo(() => {
    return participants.filter((p) => {
      if (roomScope === 'ALL') return true;
      if (roomScope === 'UNASSIGNED') {
        return !p.roomId || !roomById.has(p.roomId);
      }
      return p.roomId === roomScope;
    });
  }, [participants, roomById, roomScope]);

  const scopeSummary = useMemo(() => {
    let crCount = 0;
    let studentCount = 0;
    let adminCount = 0;
    for (const p of scopedParticipants) {
      if (p.role === 'cr_faculty') crCount += 1;
      else if (p.role === 'student') studentCount += 1;
      else adminCount += 1;
    }
    return {
      total: scopedParticipants.length,
      crCount,
      studentCount,
      adminCount,
    };
  }, [scopedParticipants]);

  const visibleParticipants = useMemo(() => {
    const needle = query.trim().toLowerCase();
    return scopedParticipants.filter((p) => {
      if (roleFilter !== 'all' && p.role !== roleFilter) return false;
      if (!needle) return true;
      return (
        p.fullName.toLowerCase().includes(needle) ||
        p.rollNumber.toLowerCase().includes(needle) ||
        p.email.toLowerCase().includes(needle)
      );
    });
  }, [query, roleFilter, scopedParticipants]);

  const activeRoom =
    roomScope !== 'ALL' && roomScope !== 'UNASSIGNED'
      ? roomById.get(roomScope) ?? null
      : null;

  const handleSelectRoomScope = (nextScope: string) => {
    triggerSelectionHaptic();
    setRoomScope(nextScope);
    if (nextScope !== 'ALL' && nextScope !== 'UNASSIGNED') {
      onSelectRoom(nextScope);
    }
  };

  const handleToggleRole = async (participant: RoomParticipant) => {
    if (participant.role === 'admin' || busyId) return;
    triggerSelectionHaptic();
    onFeedback(null);
    const nextRole: UserRole =
      participant.role === 'student' ? 'cr_faculty' : 'student';
    setBusyId(participant.id);
    const res = await updateParticipantRole(participant.id, nextRole);
    setBusyId(null);
    if (res.error) {
      onFeedback({ type: 'error', text: res.error });
    } else {
      onFeedback({
        type: 'ok',
        text: `${participant.fullName} is now ${nextRole === 'cr_faculty' ? 'CR' : 'Student'}.`,
      });
    }
  };

  const handleAssignRoom = async (
    participant: RoomParticipant,
    targetRoom: ClassRoom
  ) => {
    if (busyId || participant.roomId === targetRoom.id) return;
    triggerSelectionHaptic();
    onFeedback(null);
    setBusyId(participant.id);
    const res = await assignParticipantRoom(participant.id, targetRoom.id);
    setBusyId(null);
    if (res.error) {
      onFeedback({ type: 'error', text: res.error });
    } else {
      setMovingUserId(null);
      onFeedback({
        type: 'ok',
        text: `Moved ${participant.fullName} to ${targetRoom.roomName}.`,
      });
    }
  };

  const handleDeleteUser = async (participant: RoomParticipant) => {
    if (participant.role === 'admin' || busyId) return;
    triggerSelectionHaptic();
    onFeedback(null);
    setBusyId(participant.id);
    const res = await removeParticipant(participant.id);
    setBusyId(null);
    setConfirmDeleteUserId(null);
    if (res.error) {
      onFeedback({ type: 'error', text: res.error });
    } else {
      if (movingUserId === participant.id) setMovingUserId(null);
      if (editingUserId === participant.id) setEditingUserId(null);
      onFeedback({
        type: 'ok',
        text: `${participant.fullName} was permanently deleted from the database.`,
      });
    }
  };

  const handleStartEditUser = (participant: RoomParticipant) => {
    if (editingUserId === participant.id) {
      setEditingUserId(null);
      return;
    }
    setMovingUserId(null);
    setConfirmDeleteUserId(null);
    setEditingUserId(participant.id);
    setEditFullName(participant.fullName);
    setEditRollNumber(participant.rollNumber);
    setEditEmail(participant.email);
    setEditPassword('');
    setEditRoomId(participant.roomId || '');
  };

  const handleSaveUserEdit = async (participant: RoomParticipant) => {
    if (busyId) return;
    onFeedback(null);
    setBusyId(participant.id);
    const res = await updateParticipantDetails(participant.id, {
      fullName: editFullName,
      rollNumber: editRollNumber,
      email: editEmail,
      password: editPassword,
      roomId: editRoomId || undefined,
      role: participant.role,
    });
    setBusyId(null);
    if (res.error) {
      onFeedback({ type: 'error', text: res.error });
    } else {
      setEditingUserId(null);
      setEditPassword('');
      onFeedback({
        type: 'ok',
        text: `Updated account details for ${editFullName.trim()}.`,
      });
    }
  };

  return (
    <View
      style={{
        backgroundColor: tokens.surface,
        borderRadius: 18,
        borderWidth: 1,
        borderColor: tokens.surfaceBorder,
        padding: 16,
        gap: 14,
      }}
    >
      {/* Card Header */}
      <View
        style={{
          flexDirection: isDesktop ? 'row' : 'column',
          alignItems: isDesktop ? 'center' : 'flex-start',
          justifyContent: 'space-between',
          gap: 10,
        }}
      >
        <View style={{ flexDirection: 'row', alignItems: 'center', gap: 8 }}>
          <Users size={17} color={tokens.accent} />
          <View>
            <Text
              style={{
                fontFamily: fonts.bodyBold,
                fontSize: 15.5,
                color: tokens.inkPrimary,
              }}
            >
              Manage CR & Users by Room
            </Text>
            <Text
              style={{
                fontFamily: fonts.bodyRegular,
                fontSize: 12,
                color: tokens.inkMuted,
              }}
            >
              Assign rooms, promote or demote CRs, and manage room access.
            </Text>
          </View>
        </View>

        {activeRoom ? (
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
                fontSize: 11.5,
                color: tokens.accent,
              }}
            >
              {activeRoom.roomName} · {activeRoom.secretCode}
            </Text>
          </View>
        ) : (
          <View
            style={{
              paddingHorizontal: 10,
              paddingVertical: 5,
              borderRadius: 999,
              backgroundColor: tokens.chipFill,
              borderWidth: 1,
              borderColor: tokens.surfaceBorder,
            }}
          >
            <Text
              style={{
                fontFamily: fonts.bodyBold,
                fontSize: 11.5,
                color: tokens.inkSecondary,
              }}
            >
              {roomScope === 'UNASSIGNED' ? 'Unassigned Users' : 'All Class Rooms'}
            </Text>
          </View>
        )}
      </View>

      {/* Room Selector Pills */}
      <View style={{ gap: 6 }}>
        <Text
          style={{
            fontFamily: fonts.displayBold,
            fontSize: 10,
            letterSpacing: 0.7,
            color: tokens.inkMuted,
          }}
        >
          SELECT ROOM
        </Text>
        <ScrollView
          horizontal
          showsHorizontalScrollIndicator={false}
          contentContainerStyle={{ gap: 8, paddingVertical: 2 }}
        >
          <Pressable
            onPress={() => handleSelectRoomScope('ALL')}
            style={{
              paddingHorizontal: 12,
              paddingVertical: 7,
              borderRadius: 999,
              borderWidth: 1,
              borderColor:
                roomScope === 'ALL' ? tokens.accent : tokens.surfaceBorder,
              backgroundColor:
                roomScope === 'ALL' ? tokens.accent : tokens.chipFill,
            }}
          >
            <Text
              style={{
                fontFamily: fonts.bodyBold,
                fontSize: 12,
                color: roomScope === 'ALL' ? tokens.accentInk : tokens.inkPrimary,
              }}
            >
              All Rooms ({participants.length})
            </Text>
          </Pressable>

          {rooms.map((room) => {
            const active = roomScope === room.id;
            const stats = roomStats.counts.get(room.id) ?? {
              total: 0,
              cr: 0,
              students: 0,
            };
            return (
              <Pressable
                key={room.id}
                onPress={() => handleSelectRoomScope(room.id)}
                style={{
                  paddingHorizontal: 12,
                  paddingVertical: 7,
                  borderRadius: 999,
                  borderWidth: 1,
                  borderColor: active ? tokens.accent : tokens.surfaceBorder,
                  backgroundColor: active ? tokens.accent : tokens.chipFill,
                }}
              >
                <Text
                  style={{
                    fontFamily: fonts.bodyBold,
                    fontSize: 12,
                    color: active ? tokens.accentInk : tokens.inkPrimary,
                  }}
                >
                  {room.roomName} ({stats.total}
                  {stats.cr > 0 ? ` · ${stats.cr} CR` : ''})
                </Text>
              </Pressable>
            );
          })}

          <Pressable
            onPress={() => handleSelectRoomScope('UNASSIGNED')}
            style={{
              paddingHorizontal: 12,
              paddingVertical: 7,
              borderRadius: 999,
              borderWidth: 1,
              borderColor:
                roomScope === 'UNASSIGNED'
                  ? tokens.accent
                  : tokens.surfaceBorder,
              backgroundColor:
                roomScope === 'UNASSIGNED' ? tokens.accent : tokens.chipFill,
            }}
          >
            <Text
              style={{
                fontFamily: fonts.bodyBold,
                fontSize: 12,
                color:
                  roomScope === 'UNASSIGNED'
                    ? tokens.accentInk
                    : tokens.inkPrimary,
              }}
            >
              Unassigned ({roomStats.unassigned})
            </Text>
          </Pressable>
        </ScrollView>
      </View>

      {/* Summary Counts for Selected Scope */}
      <View style={{ flexDirection: 'row', flexWrap: 'wrap', gap: 8 }}>
        <View
          style={{
            paddingHorizontal: 10,
            paddingVertical: 5,
            borderRadius: 10,
            backgroundColor: tokens.chipFill,
            borderWidth: 1,
            borderColor: tokens.surfaceBorder,
          }}
        >
          <Text
            style={{
              fontFamily: fonts.bodyMedium,
              fontSize: 11.5,
              color: tokens.inkSecondary,
            }}
          >
            Total: <Text style={{ fontFamily: fonts.bodyBold, color: tokens.inkPrimary }}>{scopeSummary.total}</Text>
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
              color: tokens.accent,
            }}
          >
            CR: <Text style={{ fontFamily: fonts.bodyBold }}>{scopeSummary.crCount}</Text>
          </Text>
        </View>
        <View
          style={{
            paddingHorizontal: 10,
            paddingVertical: 5,
            borderRadius: 10,
            backgroundColor: tokens.chipFill,
            borderWidth: 1,
            borderColor: tokens.surfaceBorder,
          }}
        >
          <Text
            style={{
              fontFamily: fonts.bodyMedium,
              fontSize: 11.5,
              color: tokens.inkSecondary,
            }}
          >
            Students: <Text style={{ fontFamily: fonts.bodyBold, color: tokens.inkPrimary }}>{scopeSummary.studentCount}</Text>
          </Text>
        </View>
      </View>

      {/* Search + Role Filters */}
      <View
        style={{
          flexDirection: isDesktop ? 'row' : 'column',
          alignItems: isDesktop ? 'center' : 'stretch',
          gap: 10,
        }}
      >
        <View
          style={{
            flex: 1,
            flexDirection: 'row',
            alignItems: 'center',
            gap: 8,
            backgroundColor: tokens.inputFill,
            borderWidth: 1,
            borderColor: tokens.surfaceBorder,
            borderRadius: 12,
            paddingHorizontal: 11,
            paddingVertical: 7,
          }}
        >
          <Search size={14} color={tokens.inkMuted} />
          <TextInput
            value={query}
            onChangeText={setQuery}
            placeholder="Search by name, roll number, or email..."
            placeholderTextColor={tokens.inkMuted}
            style={{
              flex: 1,
              fontFamily: fonts.bodyRegular,
              fontSize: 13,
              color: tokens.inkPrimary,
              paddingVertical: 2,
            }}
          />
          {query.length > 0 && (
            <Pressable onPress={() => setQuery('')} hitSlop={6}>
              <X size={14} color={tokens.inkMuted} />
            </Pressable>
          )}
        </View>

        <View style={{ flexDirection: 'row', flexWrap: 'wrap', gap: 6 }}>
          {(
            [
              { key: 'all', label: 'All Roles' },
              { key: 'cr_faculty', label: 'CR' },
              { key: 'student', label: 'Students' },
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
                style={{
                  paddingHorizontal: 11,
                  paddingVertical: 7,
                  borderRadius: 10,
                  borderWidth: 1,
                  borderColor: active ? tokens.accent : tokens.surfaceBorder,
                  backgroundColor: active ? tokens.accentSoft : tokens.chipFill,
                }}
              >
                <Text
                  style={{
                    fontFamily: fonts.bodyBold,
                    fontSize: 11.5,
                    color: active ? tokens.accent : tokens.inkSecondary,
                  }}
                >
                  {item.label}
                </Text>
              </Pressable>
            );
          })}
        </View>
      </View>

      {/* Participant List */}
      {visibleParticipants.length === 0 ? (
        <View
          style={{
            paddingVertical: 20,
            paddingHorizontal: 12,
            borderRadius: 12,
            borderWidth: 1,
            borderColor: tokens.divider,
            backgroundColor: tokens.canvas,
            alignItems: 'center',
            gap: 4,
          }}
        >
          <Text
            style={{
              fontFamily: fonts.bodyBold,
              fontSize: 13,
              color: tokens.inkPrimary,
            }}
          >
            No matching users found
          </Text>
          <Text
            style={{
              fontFamily: fonts.bodyRegular,
              fontSize: 12,
              color: tokens.inkMuted,
              textAlign: 'center',
            }}
          >
            {participants.length === 0
              ? 'Registered students and CRs will appear here.'
              : 'Try another room pill, role filter, or search query.'}
          </Text>
        </View>
      ) : (
        <View>
          {visibleParticipants.map((p) => {
            const assignedRoom = p.roomId ? roomById.get(p.roomId) : undefined;
            const isAdminRow = p.role === 'admin';
            const isCr = p.role === 'cr_faculty';
            const isBusy = busyId === p.id;
            const isMoving = movingUserId === p.id;

            return (
              <View
                key={p.id}
                style={{
                  paddingVertical: 11,
                  borderTopWidth: 1,
                  borderTopColor: tokens.divider,
                  gap: 10,
                }}
              >
                <View
                  style={{
                    flexDirection: isDesktop ? 'row' : 'column',
                    alignItems: isDesktop ? 'center' : 'stretch',
                    justifyContent: 'space-between',
                    gap: 10,
                  }}
                >
                  {/* Identity + Room Info */}
                  <View style={{ flex: 1, gap: 3 }}>
                    <View
                      style={{
                        flexDirection: 'row',
                        alignItems: 'center',
                        flexWrap: 'wrap',
                        gap: 6,
                      }}
                    >
                      <Text
                        style={{
                          fontFamily: fonts.bodyBold,
                          fontSize: 13.5,
                          color: tokens.inkPrimary,
                        }}
                      >
                        {p.fullName}
                      </Text>

                      <View
                        style={{
                          paddingHorizontal: 7,
                          paddingVertical: 2,
                          borderRadius: 999,
                          backgroundColor: isAdminRow
                            ? tokens.accentSoft
                            : isCr
                            ? tokens.accentSoft
                            : tokens.chipFill,
                          borderWidth: 1,
                          borderColor:
                            isAdminRow || isCr
                              ? tokens.accentBorder
                              : tokens.surfaceBorder,
                        }}
                      >
                        <Text
                          style={{
                            fontFamily: fonts.displayBold,
                            fontSize: 10,
                            letterSpacing: 0.4,
                            color:
                              isAdminRow || isCr
                                ? tokens.accent
                                : tokens.inkSecondary,
                          }}
                        >
                          {getRoleBadgeMeta(p.role)}
                        </Text>
                      </View>

                      <View
                        style={{
                          paddingHorizontal: 7,
                          paddingVertical: 2,
                          borderRadius: 999,
                          backgroundColor: assignedRoom
                            ? tokens.chipFill
                            : tokens.canvas,
                          borderWidth: 1,
                          borderColor: tokens.surfaceBorder,
                        }}
                      >
                        <Text
                          style={{
                            fontFamily: fonts.bodyMedium,
                            fontSize: 10,
                            color: assignedRoom
                              ? tokens.inkSecondary
                              : tokens.inkMuted,
                          }}
                        >
                          {assignedRoom
                            ? `${assignedRoom.roomName} · ${assignedRoom.secretCode}`
                            : 'Unassigned'}
                        </Text>
                      </View>
                    </View>

                    <Text
                      numberOfLines={1}
                      style={{
                        fontFamily: fonts.bodyRegular,
                        fontSize: 11.5,
                        color: tokens.inkMuted,
                      }}
                    >
                      {p.rollNumber} • {p.email}
                    </Text>
                  </View>

                  {/* Action Controls */}
                  {isAdminRow ? (
                    <View
                      style={{
                        flexDirection: 'row',
                        alignItems: 'center',
                        gap: 5,
                        paddingHorizontal: 10,
                        paddingVertical: 6,
                        borderRadius: 10,
                        backgroundColor: tokens.accentSoft,
                      }}
                    >
                      <Shield size={13} color={tokens.accent} />
                      <Text
                        style={{
                          fontFamily: fonts.bodyBold,
                          fontSize: 11,
                          color: tokens.accent,
                        }}
                      >
                        Admin Protected
                      </Text>
                    </View>
                  ) : (
                    <View
                      style={{
                        flexDirection: 'row',
                        flexWrap: 'wrap',
                        alignItems: 'center',
                        gap: 6,
                      }}
                    >
                      <Pressable
                        disabled={isBusy}
                        onPress={() => handleToggleRole(p)}
                        style={{
                          flexDirection: 'row',
                          alignItems: 'center',
                          gap: 5,
                          paddingHorizontal: 10,
                          paddingVertical: 6,
                          borderRadius: 10,
                          borderWidth: 1,
                          borderColor: isCr
                            ? tokens.surfaceBorder
                            : tokens.accentBorder,
                          backgroundColor: isCr
                            ? tokens.chipFill
                            : tokens.accentSoft,
                          opacity: isBusy ? 0.6 : 1,
                        }}
                      >
                        {isBusy ? (
                          <ActivityIndicator
                            size="small"
                            color={tokens.accent}
                          />
                        ) : (
                          <UserCheck
                            size={13}
                            color={isCr ? tokens.inkSecondary : tokens.accent}
                          />
                        )}
                        <Text
                          style={{
                            fontFamily: fonts.bodyBold,
                            fontSize: 11.5,
                            color: isCr ? tokens.inkPrimary : tokens.accent,
                          }}
                        >
                          {isCr ? 'Set Student' : 'Make CR'}
                        </Text>
                      </Pressable>

                      {rooms.length > 0 && (
                        <Pressable
                          disabled={isBusy}
                          onPress={() => {
                            triggerSelectionHaptic();
                            setEditingUserId(null);
                            setConfirmDeleteUserId(null);
                            setMovingUserId(isMoving ? null : p.id);
                          }}
                          style={{
                            flexDirection: 'row',
                            alignItems: 'center',
                            gap: 5,
                            paddingHorizontal: 10,
                            paddingVertical: 6,
                            borderRadius: 10,
                            borderWidth: 1,
                            borderColor: isMoving
                              ? tokens.accent
                              : tokens.surfaceBorder,
                            backgroundColor: isMoving
                              ? tokens.accentSoft
                              : tokens.chipFill,
                            opacity: isBusy ? 0.6 : 1,
                          }}
                        >
                          <ArrowRightLeft
                            size={12}
                            color={
                              isMoving ? tokens.accent : tokens.inkSecondary
                            }
                          />
                          <Text
                            style={{
                              fontFamily: fonts.bodyBold,
                              fontSize: 11.5,
                              color: isMoving
                                ? tokens.accent
                                : tokens.inkPrimary,
                            }}
                          >
                            {assignedRoom ? 'Move Room' : 'Assign Room'}
                          </Text>
                        </Pressable>
                      )}

                      <Pressable
                        disabled={isBusy}
                        onPress={() => handleStartEditUser(p)}
                        accessibilityLabel={`Edit ${p.fullName}`}
                        style={{
                          flexDirection: 'row',
                          alignItems: 'center',
                          gap: 5,
                          paddingHorizontal: 10,
                          paddingVertical: 6,
                          borderRadius: 10,
                          borderWidth: 1,
                          borderColor:
                            editingUserId === p.id
                              ? tokens.accent
                              : tokens.surfaceBorder,
                          backgroundColor:
                            editingUserId === p.id
                              ? tokens.accentSoft
                              : tokens.chipFill,
                          opacity: isBusy ? 0.6 : 1,
                        }}
                      >
                        <Pencil
                          size={12}
                          color={
                            editingUserId === p.id
                              ? tokens.accent
                              : tokens.inkSecondary
                          }
                        />
                        <Text
                          style={{
                            fontFamily: fonts.bodyBold,
                            fontSize: 11.5,
                            color:
                              editingUserId === p.id
                                ? tokens.accent
                                : tokens.inkPrimary,
                          }}
                        >
                          Edit
                        </Text>
                      </Pressable>

                      {confirmDeleteUserId === p.id ? (
                        <View style={{ flexDirection: 'row', gap: 5 }}>
                          <Pressable
                            disabled={isBusy}
                            onPress={() => handleDeleteUser(p)}
                            style={{
                              paddingHorizontal: 9,
                              paddingVertical: 6,
                              borderRadius: 10,
                              backgroundColor: tokens.status.urgent.text,
                              opacity: isBusy ? 0.6 : 1,
                            }}
                          >
                            <Text
                              style={{
                                fontFamily: fonts.bodyBold,
                                fontSize: 11,
                                color:
                                  tokens.mode === 'dark'
                                    ? tokens.accentInk
                                    : '#FFFFFF',
                              }}
                            >
                              Confirm Delete
                            </Text>
                          </Pressable>
                          <Pressable
                            disabled={isBusy}
                            onPress={() => setConfirmDeleteUserId(null)}
                            style={{
                              paddingHorizontal: 8,
                              paddingVertical: 6,
                              borderRadius: 10,
                              backgroundColor: tokens.chipFill,
                              borderWidth: 1,
                              borderColor: tokens.surfaceBorder,
                            }}
                          >
                            <Text
                              style={{
                                fontFamily: fonts.bodyBold,
                                fontSize: 11,
                                color: tokens.inkSecondary,
                              }}
                            >
                              Cancel
                            </Text>
                          </Pressable>
                        </View>
                      ) : (
                        <Pressable
                          disabled={isBusy}
                          onPress={() => setConfirmDeleteUserId(p.id)}
                          accessibilityLabel={`Delete ${p.fullName}`}
                          style={{
                            flexDirection: 'row',
                            alignItems: 'center',
                            gap: 4,
                            paddingHorizontal: 9,
                            paddingVertical: 6,
                            borderRadius: 10,
                            borderWidth: 1,
                            borderColor: tokens.status.urgent.border,
                            backgroundColor: tokens.status.urgent.bg,
                            opacity: isBusy ? 0.6 : 1,
                          }}
                        >
                          <Trash2 size={12.5} color={tokens.status.urgent.text} />
                          <Text
                            style={{
                              fontFamily: fonts.bodyBold,
                              fontSize: 11,
                              color: tokens.status.urgent.text,
                            }}
                          >
                            Delete
                          </Text>
                        </Pressable>
                      )}
                    </View>
                  )}
                </View>

                {/* Inline Edit User Info Form */}
                {editingUserId === p.id && !isAdminRow && (
                  <View
                    style={{
                      padding: 12,
                      borderRadius: 12,
                      backgroundColor: tokens.canvas,
                      borderWidth: 1,
                      borderColor: tokens.accentBorder,
                      gap: 10,
                    }}
                  >
                    <View
                      style={{
                        flexDirection: 'row',
                        alignItems: 'center',
                        justifyContent: 'space-between',
                      }}
                    >
                      <Text
                        style={{
                          fontFamily: fonts.displayBold,
                          fontSize: 11,
                          letterSpacing: 0.6,
                          color: tokens.accent,
                        }}
                      >
                        EDIT ACCOUNT: {p.fullName.toUpperCase()}
                      </Text>
                      <Pressable
                        onPress={() => setEditingUserId(null)}
                        hitSlop={6}
                      >
                        <X size={14} color={tokens.inkMuted} />
                      </Pressable>
                    </View>

                    <View
                      style={{
                        flexDirection: isDesktop ? 'row' : 'column',
                        gap: 8,
                      }}
                    >
                      <View style={{ flex: 1, gap: 4 }}>
                        <Text
                          style={{
                            fontFamily: fonts.bodyBold,
                            fontSize: 11,
                            color: tokens.inkSecondary,
                          }}
                        >
                          Full Name
                        </Text>
                        <TextInput
                          value={editFullName}
                          onChangeText={setEditFullName}
                          placeholder="Full Name"
                          placeholderTextColor={tokens.inkMuted}
                          style={{
                            backgroundColor: tokens.surface,
                            borderRadius: 10,
                            borderWidth: 1,
                            borderColor: tokens.surfaceBorder,
                            paddingHorizontal: 10,
                            height: 38,
                            fontFamily: fonts.bodyRegular,
                            fontSize: 13,
                            color: tokens.inkPrimary,
                          }}
                        />
                      </View>
                      <View style={{ flex: 1, gap: 4 }}>
                        <Text
                          style={{
                            fontFamily: fonts.bodyBold,
                            fontSize: 11,
                            color: tokens.inkSecondary,
                          }}
                        >
                          Registration No (Reg No)
                        </Text>
                        <TextInput
                          value={editRollNumber}
                          onChangeText={setEditRollNumber}
                          placeholder="2661555"
                          placeholderTextColor={tokens.inkMuted}
                          style={{
                            backgroundColor: tokens.surface,
                            borderRadius: 10,
                            borderWidth: 1,
                            borderColor: tokens.surfaceBorder,
                            paddingHorizontal: 10,
                            height: 38,
                            fontFamily: fonts.bodyRegular,
                            fontSize: 13,
                            color: tokens.inkPrimary,
                          }}
                        />
                      </View>
                    </View>

                    <View
                      style={{
                        flexDirection: isDesktop ? 'row' : 'column',
                        gap: 8,
                      }}
                    >
                      <View style={{ flex: 1, gap: 4 }}>
                        <Text
                          style={{
                            fontFamily: fonts.bodyBold,
                            fontSize: 11,
                            color: tokens.inkSecondary,
                          }}
                        >
                          Email
                        </Text>
                        <TextInput
                          value={editEmail}
                          onChangeText={setEditEmail}
                          autoCapitalize="none"
                          autoCorrect={false}
                          keyboardType="email-address"
                          placeholder="example@university.in"
                          placeholderTextColor={tokens.inkMuted}
                          style={{
                            backgroundColor: tokens.surface,
                            borderRadius: 10,
                            borderWidth: 1,
                            borderColor: tokens.surfaceBorder,
                            paddingHorizontal: 10,
                            height: 38,
                            fontFamily: fonts.bodyRegular,
                            fontSize: 13,
                            color: tokens.inkPrimary,
                          }}
                        />
                      </View>
                      <View style={{ flex: 1, gap: 4 }}>
                        <Text
                          style={{
                            fontFamily: fonts.bodyBold,
                            fontSize: 11,
                            color: tokens.inkSecondary,
                          }}
                        >
                          New Password (optional)
                        </Text>
                        <TextInput
                          value={editPassword}
                          onChangeText={setEditPassword}
                          secureTextEntry
                          placeholder="Leave blank to keep current"
                          placeholderTextColor={tokens.inkMuted}
                          style={{
                            backgroundColor: tokens.surface,
                            borderRadius: 10,
                            borderWidth: 1,
                            borderColor: tokens.surfaceBorder,
                            paddingHorizontal: 10,
                            height: 38,
                            fontFamily: fonts.bodyRegular,
                            fontSize: 13,
                            color: tokens.inkPrimary,
                          }}
                        />
                      </View>
                    </View>

                    <View style={{ gap: 6 }}>
                      <Text
                        style={{
                          fontFamily: fonts.bodyBold,
                          fontSize: 11,
                          color: tokens.inkSecondary,
                        }}
                      >
                        Class Room
                      </Text>
                      <View
                        style={{
                          flexDirection: 'row',
                          flexWrap: 'wrap',
                          gap: 6,
                        }}
                      >
                        <Pressable
                          onPress={() => setEditRoomId('')}
                          style={{
                            paddingHorizontal: 10,
                            paddingVertical: 5,
                            borderRadius: 999,
                            borderWidth: 1,
                            borderColor: !editRoomId
                              ? tokens.accent
                              : tokens.surfaceBorder,
                            backgroundColor: !editRoomId
                              ? tokens.accentSoft
                              : tokens.surface,
                          }}
                        >
                          <Text
                            style={{
                              fontFamily: fonts.bodyBold,
                              fontSize: 11,
                              color: !editRoomId
                                ? tokens.accent
                                : tokens.inkSecondary,
                            }}
                          >
                            Unassigned
                          </Text>
                        </Pressable>
                        {rooms.map((room) => {
                          const selected = editRoomId === room.id;
                          return (
                            <Pressable
                              key={room.id}
                              onPress={() => setEditRoomId(room.id)}
                              style={{
                                paddingHorizontal: 10,
                                paddingVertical: 5,
                                borderRadius: 999,
                                borderWidth: 1,
                                borderColor: selected
                                  ? tokens.accent
                                  : tokens.surfaceBorder,
                                backgroundColor: selected
                                  ? tokens.accentSoft
                                  : tokens.surface,
                              }}
                            >
                              <Text
                                style={{
                                  fontFamily: fonts.bodyBold,
                                  fontSize: 11,
                                  color: selected
                                    ? tokens.accent
                                    : tokens.inkPrimary,
                                }}
                              >
                                {room.roomName} · {room.secretCode}
                              </Text>
                            </Pressable>
                          );
                        })}
                      </View>
                    </View>

                    <View
                      style={{
                        flexDirection: 'row',
                        justifyContent: 'flex-end',
                        gap: 8,
                        marginTop: 2,
                      }}
                    >
                      <Pressable
                        disabled={isBusy}
                        onPress={() => setEditingUserId(null)}
                        style={{
                          paddingHorizontal: 12,
                          paddingVertical: 8,
                          borderRadius: 10,
                          backgroundColor: tokens.chipFill,
                          borderWidth: 1,
                          borderColor: tokens.surfaceBorder,
                        }}
                      >
                        <Text
                          style={{
                            fontFamily: fonts.bodyBold,
                            fontSize: 12,
                            color: tokens.inkSecondary,
                          }}
                        >
                          Cancel
                        </Text>
                      </Pressable>
                      <Pressable
                        disabled={isBusy}
                        onPress={() => handleSaveUserEdit(p)}
                        style={{
                          paddingHorizontal: 14,
                          paddingVertical: 8,
                          borderRadius: 10,
                          backgroundColor: tokens.accent,
                          opacity: isBusy ? 0.65 : 1,
                        }}
                      >
                        <Text
                          style={{
                            fontFamily: fonts.bodyBold,
                            fontSize: 12,
                            color: tokens.accentInk,
                          }}
                        >
                          {isBusy ? 'Saving...' : 'Save Changes'}
                        </Text>
                      </Pressable>
                    </View>
                  </View>
                )}

                {/* Inline Assign / Move Room Selector */}
                {isMoving && !isAdminRow && (
                  <View
                    style={{
                      padding: 10,
                      borderRadius: 12,
                      backgroundColor: tokens.canvas,
                      borderWidth: 1,
                      borderColor: tokens.surfaceBorder,
                      gap: 8,
                    }}
                  >
                    <View
                      style={{
                        flexDirection: 'row',
                        alignItems: 'center',
                        justifyContent: 'space-between',
                      }}
                    >
                      <Text
                        style={{
                          fontFamily: fonts.displayBold,
                          fontSize: 10,
                          letterSpacing: 0.6,
                          color: tokens.inkMuted,
                        }}
                      >
                        SELECT TARGET ROOM FOR {p.fullName.toUpperCase()}
                      </Text>
                      <Pressable
                        onPress={() => setMovingUserId(null)}
                        hitSlop={6}
                      >
                        <X size={14} color={tokens.inkMuted} />
                      </Pressable>
                    </View>

                    <View
                      style={{
                        flexDirection: 'row',
                        flexWrap: 'wrap',
                        gap: 6,
                      }}
                    >
                      {rooms.map((room) => {
                        const isCurrent = p.roomId === room.id;
                        return (
                          <Pressable
                            key={room.id}
                            disabled={isCurrent || isBusy}
                            onPress={() => handleAssignRoom(p, room)}
                            style={{
                              flexDirection: 'row',
                              alignItems: 'center',
                              gap: 5,
                              paddingHorizontal: 10,
                              paddingVertical: 6,
                              borderRadius: 999,
                              borderWidth: 1,
                              borderColor: isCurrent
                                ? tokens.accent
                                : tokens.surfaceBorder,
                              backgroundColor: isCurrent
                                ? tokens.accentSoft
                                : tokens.surface,
                              opacity: isBusy ? 0.6 : 1,
                            }}
                          >
                            {isCurrent && (
                              <Check size={12} color={tokens.accent} />
                            )}
                            <Text
                              style={{
                                fontFamily: fonts.bodyBold,
                                fontSize: 11.5,
                                color: isCurrent
                                  ? tokens.accent
                                  : tokens.inkPrimary,
                              }}
                            >
                              {room.roomName} · {room.secretCode}
                            </Text>
                          </Pressable>
                        );
                      })}
                    </View>
                  </View>
                )}
              </View>
            );
          })}
        </View>
      )}
    </View>
  );
}
