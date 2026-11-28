import React, { useMemo, useState } from 'react';
import {
  Image,
  Modal,
  Pressable,
  ScrollView,
  Text,
  TextInput,
  useWindowDimensions,
  View,
} from 'react-native';
import { SafeAreaView } from 'react-native-safe-area-context';
import * as DocumentPicker from 'expo-document-picker';
import {
  ArrowLeft,
  BellRing,
  BookOpen,
  CalendarClock,
  Check,
  ChevronDown,
  ChevronUp,
  Cloud,
  CloudOff,
  Download,
  FolderOpen,
  Image as ImageIcon,
  KeyRound,
  Lock,
  Megaphone,
  Moon,
  Pencil,
  Plus,
  RefreshCw,
  RotateCcw,
  Send,
  ShieldAlert,
  Sun,
  Trash2,
  Users,
  X,
} from 'lucide-react-native';
import { DashboardAssetsPanel } from '@/components/DashboardAssetsPanel';
import { DashboardDeadlinesPanel } from '@/components/DashboardDeadlinesPanel';
import { DashboardPeoplePanel } from '@/components/DashboardPeoplePanel';
import { AdminPopupSeverity } from '@/constants/mockData';
import { PickedFilePayload, useApp } from '@/context/AppContext';
import { resetRoomMessagesRemote } from '@/lib/academicService';
import { stagePickedDocuments } from '@/lib/filePicker';
import { supabase } from '@/lib/supabase';
import { fonts } from '@/theme/tokens';
import { safeGoBack } from '@/utils/navigation';

type DashboardTab =
  | 'rooms'
  | 'subjects'
  | 'deadlines'
  | 'files'
  | 'people'
  | 'updates';

export default function AdminRoomManagerScreen() {
  const {
    themeMode,
    toggleTheme,
    tokens,
    role,
    canPublish,
    profile,
    rooms,
    roomMembers,
    subjects,
    classSubjects,
    deadlines,
    assets,
    participants,
    createRoom,
    updateRoomCode,
    deleteRoom,
    addSubject,
    updateSubject,
    deleteSubject,
    syncStatus,
    syncMessage,
    session,
    refreshRemoteData,
    installedAppDisplayVersion,
    appUpdates,
    publishAppUpdate,
    deleteAppUpdate,
    openPatchUpdate,
    adminPopups,
    publishAdminPopup,
    deleteAdminPopup,
    previewAdminPopup,
  } = useApp();

  const { width } = useWindowDimensions();
  const isDesktop = width >= 820;
  const isCompactMobile = width < 480;

  const [newRoomName, setNewRoomName] = useState('');
  const [newSemester, setNewSemester] = useState('SEMESTER III • B.TECH CSE');
  const [newSecretCode, setNewSecretCode] = useState('');
  const [editingRoomId, setEditingRoomId] = useState<string | null>(null);
  const [editCodeValue, setEditCodeValue] = useState('');
  const [editNameValue, setEditNameValue] = useState('');
  const [resetChatRoomTarget, setResetChatRoomTarget] = useState<{
    id: string;
    roomName: string;
  } | null>(null);
  const [resettingRoomChat, setResettingRoomChat] = useState(false);
  const [selectedRoomId, setSelectedRoomId] = useState<string>(
    rooms[0]?.id ?? 'room-cse-sem3'
  );

  // Room Subjects state (Admin only)
  const [subjectRoomId, setSubjectRoomId] = useState<string>(
    rooms[0]?.id ?? 'room-cse-sem3'
  );
  const [isRoomDropdownOpen, setIsRoomDropdownOpen] = useState(false);
  const [showAllRoomSubjects, setShowAllRoomSubjects] = useState(false);
  const [newSubjectName, setNewSubjectName] = useState('');
  const [newSubjectCode, setNewSubjectCode] = useState('');
  const [newSubjectShort, setNewSubjectShort] = useState('');
  const [newSubjectInstructor, setNewSubjectInstructor] = useState('');

  const [editingSubjectKey, setEditingSubjectKey] = useState<string | null>(
    null
  );
  const [editSubjName, setEditSubjName] = useState('');
  const [editSubjCode, setEditSubjCode] = useState('');
  const [editSubjShort, setEditSubjShort] = useState('');
  const [editSubjInstructor, setEditSubjInstructor] = useState('');

  // App Patch Update state (Admin only)
  const [patchVersion, setPatchVersion] = useState('v0.9.0');
  const [patchTitle, setPatchTitle] = useState('Samay v0.9.0 Available');
  const [patchMessage, setPatchMessage] = useState(
    'Offline local asset caching, multi-file uploads, customizable notification tones, single-alert push deduplication, CR room announcements, and live room chat.'
  );
  const [patchUrl, setPatchUrl] = useState(
    'https://ynqykzhfetywtfekjgri.supabase.co/storage/v1/object/public/ota-bundles/apk/v0.9.0/Samay.apk'
  );
  const [publishingPatch, setPublishingPatch] = useState(false);

  // Admin In-App Broadcast Popup state
  const [popupTitle, setPopupTitle] = useState('');
  const [popupMessage, setPopupMessage] = useState('');
  const [popupSeverity, setPopupSeverity] =
    useState<AdminPopupSeverity>('info');
  const [popupAudience, setPopupAudience] = useState<'all' | 'room' | 'user'>(
    'all'
  );
  const [popupTargetRoomId, setPopupTargetRoomId] = useState<string>(
    rooms[0]?.id ?? ''
  );
  const [popupTargetUserId, setPopupTargetUserId] = useState<string>(
    participants[0]?.id ?? ''
  );
  const [popupActionLabel, setPopupActionLabel] = useState('');
  const [popupActionUrl, setPopupActionUrl] = useState('');
  const [popupPickedImage, setPopupPickedImage] = useState<
    PickedFilePayload | undefined
  >(undefined);
  const [sendingPopup, setSendingPopup] = useState(false);

  const [feedback, setFeedback] = useState<{
    type: 'error' | 'ok';
    text: string;
  } | null>(null);

  const isAdmin = role === 'admin';
  const [selectedTab, setSelectedTab] = useState<DashboardTab>(
    role === 'admin' ? 'rooms' : 'deadlines'
  );

  const crRoomPopups = useMemo(
    () =>
      adminPopups.filter(
        (p) => !p.targetUserId && p.targetRoomId === profile.roomId
      ),
    [adminPopups, profile.roomId]
  );

  const availableTabs = useMemo<
    { key: DashboardTab; label: string; badgeCount?: number }[]
  >(() => {
    if (isAdmin) {
      return [
        { key: 'rooms', label: 'Rooms', badgeCount: rooms.length },
        { key: 'subjects', label: 'Subjects', badgeCount: subjects.length },
        { key: 'deadlines', label: 'Deadlines', badgeCount: deadlines.length },
        { key: 'files', label: 'Files & Assets', badgeCount: assets.length },
        {
          key: 'people',
          label: 'People',
          badgeCount: participants.length,
        },
        {
          key: 'updates',
          label: 'Popups & Updates',
          badgeCount: appUpdates.length + adminPopups.length,
        },
      ];
    }
    return [
      { key: 'deadlines', label: 'Deadlines', badgeCount: deadlines.length },
      { key: 'files', label: 'Files & Assets', badgeCount: assets.length },
      {
        key: 'updates',
        label: 'Announcements',
        badgeCount: crRoomPopups.length,
      },
    ];
  }, [
    adminPopups.length,
    appUpdates.length,
    assets.length,
    crRoomPopups.length,
    deadlines.length,
    isAdmin,
    participants.length,
    rooms.length,
    subjects.length,
  ]);

  const activeTab: DashboardTab = availableTabs.some((t) => t.key === selectedTab)
    ? selectedTab
    : (availableTabs[0]?.key ?? 'deadlines');

  const activeRoom = rooms.find((r) => r.id === selectedRoomId) ?? rooms[0];
  const activeSubjectRoom =
    rooms.find((r) => r.id === subjectRoomId) ?? rooms[0];
  const visibleSubjects = showAllRoomSubjects
    ? subjects
    : subjects.filter(
        (s) => (s.roomId || rooms[0]?.id) === activeSubjectRoom?.id
      );

  const handleGenerateCode = () => {
    const suffix = Math.floor(1000 + Math.random() * 9000);
    setNewSecretCode(`CSE-${suffix}`);
  };

  const handleCreateRoom = async () => {
    setFeedback(null);
    const res = await createRoom({
      roomName: newRoomName,
      semesterBadge: newSemester,
      secretCode: newSecretCode,
    });
    if (res.error) {
      setFeedback({ type: 'error', text: res.error });
    } else {
      setNewRoomName('');
      setNewSecretCode('');
      setFeedback({ type: 'ok', text: 'New class room created.' });
    }
  };

  const handleSaveRoomEdit = async (roomId: string) => {
    setFeedback(null);
    const res = await updateRoomCode(roomId, editCodeValue, editNameValue);
    if (res.error) {
      setFeedback({ type: 'error', text: res.error });
    } else {
      setEditingRoomId(null);
      setFeedback({ type: 'ok', text: 'Room ID updated.' });
    }
  };

  const handleAddSubject = async () => {
    setFeedback(null);
    const targetRoomId = activeSubjectRoom?.id;
    const res = await addSubject({
      subject: newSubjectName,
      code: newSubjectCode,
      shortLabel: newSubjectShort,
      instructor: newSubjectInstructor,
      roomId: targetRoomId,
    });
    if (res.error) {
      setFeedback({ type: 'error', text: res.error });
    } else {
      setNewSubjectName('');
      setNewSubjectCode('');
      setNewSubjectShort('');
      setNewSubjectInstructor('');
      setFeedback({
        type: 'ok',
        text: `Subject added to ${activeSubjectRoom?.roomName ?? 'room'}.`,
      });
    }
  };

  const handleSaveSubjectEdit = async (key: string) => {
    setFeedback(null);
    const res = await updateSubject(key, {
      subject: editSubjName,
      code: editSubjCode,
      shortLabel: editSubjShort,
      instructor: editSubjInstructor,
    });
    if (res.error) {
      setFeedback({ type: 'error', text: res.error });
    } else {
      setEditingSubjectKey(null);
      setFeedback({ type: 'ok', text: 'Subject updated.' });
    }
  };

  const handleDeleteRoom = async (roomId: string) => {
    setFeedback(null);
    const res = await deleteRoom(roomId);
    if (res.error) {
      setFeedback({ type: 'error', text: res.error });
    } else {
      if (editingRoomId === roomId) setEditingRoomId(null);
      if (selectedRoomId === roomId) {
        const nextRoom = rooms.find((r) => r.id !== roomId);
        if (nextRoom) setSelectedRoomId(nextRoom.id);
      }
      setFeedback({ type: 'ok', text: 'Room deleted.' });
    }
  };

  const handleDeleteSubject = async (key: string) => {
    setFeedback(null);
    const res = await deleteSubject(key);
    if (res.error) {
      setFeedback({ type: 'error', text: res.error });
    } else {
      if (editingSubjectKey === key) setEditingSubjectKey(null);
      setFeedback({ type: 'ok', text: 'Subject deleted.' });
    }
  };

  const createRoomCard = (
    <View
      style={{
        backgroundColor: tokens.surface,
        borderRadius: 18,
        borderWidth: 1,
        borderColor: tokens.surfaceBorder,
        padding: 16,
        gap: 12,
      }}
    >
      <View style={{ flexDirection: 'row', alignItems: 'center', gap: 8 }}>
        <KeyRound size={16} color={tokens.accent} />
        <Text
          style={{
            fontFamily: fonts.bodyBold,
            fontSize: 15,
            color: tokens.inkPrimary,
          }}
        >
          Create Secret Room ID
        </Text>
      </View>

      <TextInput
        value={newRoomName}
        onChangeText={setNewRoomName}
        placeholder="Room Name (e.g. B.Tech CSE • Section C)"
        placeholderTextColor={tokens.inkMuted}
        style={{
          backgroundColor: tokens.inputFill,
          borderRadius: 12,
          borderWidth: 1,
          borderColor: tokens.surfaceBorder,
          paddingHorizontal: 12,
          height: 42,
          fontFamily: fonts.bodyRegular,
          fontSize: 13.5,
          color: tokens.inkPrimary,
        }}
      />

      <TextInput
        value={newSemester}
        onChangeText={setNewSemester}
        placeholder="Semester Badge"
        placeholderTextColor={tokens.inkMuted}
        style={{
          backgroundColor: tokens.inputFill,
          borderRadius: 12,
          borderWidth: 1,
          borderColor: tokens.surfaceBorder,
          paddingHorizontal: 12,
          height: 42,
          fontFamily: fonts.bodyRegular,
          fontSize: 13.5,
          color: tokens.inkPrimary,
        }}
      />

      <View style={{ flexDirection: 'row', gap: 8 }}>
        <TextInput
          value={newSecretCode}
          onChangeText={setNewSecretCode}
          autoCapitalize="characters"
          placeholder="Secret Code (e.g. CSE-9042)"
          placeholderTextColor={tokens.inkMuted}
          style={{
            flex: 1,
            backgroundColor: tokens.inputFill,
            borderRadius: 12,
            borderWidth: 1,
            borderColor: tokens.surfaceBorder,
            paddingHorizontal: 12,
            height: 42,
            fontFamily: fonts.bodyBold,
            fontSize: 13.5,
            color: tokens.inkPrimary,
          }}
        />
        <Pressable
          onPress={handleGenerateCode}
          style={{
            paddingHorizontal: 12,
            height: 42,
            borderRadius: 12,
            backgroundColor: tokens.chipFill,
            borderWidth: 1,
            borderColor: tokens.chipBorder,
            alignItems: 'center',
            justifyContent: 'center',
          }}
        >
          <Text
            style={{
              fontFamily: fonts.bodyBold,
              fontSize: 12,
              color: tokens.inkPrimary,
            }}
          >
            Generate
          </Text>
        </Pressable>
      </View>

      <Pressable
        onPress={handleCreateRoom}
        style={({ pressed }) => ({
          height: 44,
          borderRadius: 12,
          backgroundColor: tokens.accent,
          flexDirection: 'row',
          alignItems: 'center',
          justifyContent: 'center',
          gap: 6,
          opacity: pressed ? 0.85 : 1,
        })}
      >
        <Plus size={16} color={tokens.accentInk} />
        <Text
          style={{
            fontFamily: fonts.bodyBold,
            fontSize: 13.5,
            color: tokens.accentInk,
          }}
        >
          Create Room
        </Text>
      </Pressable>
    </View>
  );

  const classRoomsCard = (
    <View
      style={{
        backgroundColor: tokens.surface,
        borderRadius: 18,
        borderWidth: 1,
        borderColor: tokens.surfaceBorder,
        padding: 16,
        gap: 10,
      }}
    >
      <Text
        style={{
          fontFamily: fonts.bodyBold,
          fontSize: 15,
          color: tokens.inkPrimary,
        }}
      >
        Class Rooms ({rooms.length})
      </Text>

      {rooms.map((room) => {
        const isEditing = editingRoomId === room.id;
        const isSelected = selectedRoomId === room.id;

        return (
          <View
            key={room.id}
            style={{
              borderRadius: 14,
              borderWidth: 1,
              borderColor: isSelected ? tokens.accent : tokens.surfaceBorder,
              backgroundColor: isSelected ? tokens.accentSoft : tokens.canvas,
              padding: 12,
              gap: 8,
            }}
          >
            {isEditing ? (
              <View style={{ gap: 8 }}>
                <TextInput
                  value={editNameValue}
                  onChangeText={setEditNameValue}
                  placeholder="Room name"
                  placeholderTextColor={tokens.inkMuted}
                  style={{
                    backgroundColor: tokens.surface,
                    borderRadius: 10,
                    borderWidth: 1,
                    borderColor: tokens.surfaceBorder,
                    paddingHorizontal: 10,
                    height: 38,
                    fontFamily: fonts.bodyMedium,
                    fontSize: 13,
                    color: tokens.inkPrimary,
                  }}
                />
                <View style={{ flexDirection: 'row', gap: 8 }}>
                  <TextInput
                    value={editCodeValue}
                    onChangeText={setEditCodeValue}
                    autoCapitalize="characters"
                    placeholder="Secret Room Code"
                    placeholderTextColor={tokens.inkMuted}
                    style={{
                      flex: 1,
                      backgroundColor: tokens.surface,
                      borderRadius: 10,
                      borderWidth: 1,
                      borderColor: tokens.surfaceBorder,
                      paddingHorizontal: 10,
                      height: 38,
                      fontFamily: fonts.bodyBold,
                      fontSize: 13,
                      color: tokens.inkPrimary,
                    }}
                  />
                  <Pressable
                    onPress={() => handleSaveRoomEdit(room.id)}
                    style={{
                      paddingHorizontal: 14,
                      height: 38,
                      borderRadius: 10,
                      backgroundColor: tokens.accent,
                      alignItems: 'center',
                      justifyContent: 'center',
                    }}
                  >
                    <Check size={15} color={tokens.accentInk} />
                  </Pressable>
                </View>
              </View>
            ) : (
              <Pressable
                onPress={() => {
                  setSelectedRoomId(room.id);
                  setSubjectRoomId(room.id);
                }}
                style={{
                  flexDirection: 'row',
                  alignItems: 'center',
                  justifyContent: 'space-between',
                  gap: 10,
                }}
              >
                <View style={{ flex: 1, gap: 3 }}>
                  <Text
                    style={{
                      fontFamily: fonts.bodyBold,
                      fontSize: 14,
                      color: tokens.inkPrimary,
                    }}
                  >
                    {room.roomName}
                  </Text>
                  <View
                    style={{
                      flexDirection: 'row',
                      alignItems: 'center',
                      gap: 6,
                    }}
                  >
                    <Lock size={11} color={tokens.accent} />
                    <Text
                      style={{
                        fontFamily: fonts.bodyBold,
                        fontSize: 12,
                        color: tokens.accent,
                      }}
                    >
                      {room.secretCode}
                    </Text>
                  </View>
                </View>

                <View style={{ flexDirection: 'row', alignItems: 'center', gap: 6 }}>
                  <Pressable
                    onPress={() =>
                      setResetChatRoomTarget({
                        id: room.id,
                        roomName: room.roomName,
                      })
                    }
                    accessibilityLabel={`Reset conversation for ${room.roomName}`}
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
                    <RotateCcw size={14} color={tokens.inkSecondary} />
                  </Pressable>
                  <Pressable
                    onPress={() => {
                      setEditingRoomId(room.id);
                      setEditCodeValue(room.secretCode);
                      setEditNameValue(room.roomName);
                    }}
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
                    <Pencil size={14} color={tokens.inkPrimary} />
                  </Pressable>
                  <Pressable
                    onPress={() => handleDeleteRoom(room.id)}
                    style={{
                      width: 34,
                      height: 34,
                      borderRadius: 10,
                      backgroundColor: tokens.status.urgent.bg,
                      borderWidth: 1,
                      borderColor: tokens.status.urgent.border,
                      alignItems: 'center',
                      justifyContent: 'center',
                    }}
                  >
                    <Trash2 size={14} color={tokens.status.urgent.text} />
                  </Pressable>
                </View>
              </Pressable>
            )}
          </View>
        );
      })}
    </View>
  );

  const roomSubjectsCard = (
    <View
      style={{
        backgroundColor: tokens.surface,
        borderRadius: 18,
        borderWidth: 1,
        borderColor: tokens.surfaceBorder,
        padding: 16,
        gap: 12,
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
        <View style={{ flexDirection: 'row', alignItems: 'center', gap: 8 }}>
          <BookOpen size={16} color={tokens.accent} />
          <Text
            style={{
              fontFamily: fonts.bodyBold,
              fontSize: 15,
              color: tokens.inkPrimary,
            }}
          >
            Room Subjects ({visibleSubjects.length})
          </Text>
        </View>

        <Pressable
          onPress={() => setShowAllRoomSubjects((prev) => !prev)}
          style={{
            paddingHorizontal: 10,
            paddingVertical: 5,
            borderRadius: 999,
            backgroundColor: showAllRoomSubjects
              ? tokens.accentSoft
              : tokens.chipFill,
            borderWidth: 1,
            borderColor: showAllRoomSubjects
              ? tokens.accentBorder
              : tokens.chipBorder,
          }}
        >
          <Text
            style={{
              fontFamily: fonts.bodyBold,
              fontSize: 11,
              color: showAllRoomSubjects ? tokens.accent : tokens.inkSecondary,
            }}
          >
            {showAllRoomSubjects ? 'Showing All Rooms' : 'Selected Room Only'}
          </Text>
        </Pressable>
      </View>

      {/* Add Subject Form */}
      <View
        style={{
          backgroundColor: tokens.canvas,
          borderRadius: 14,
          borderWidth: 1,
          borderColor: tokens.surfaceBorder,
          padding: 12,
          gap: 8,
        }}
      >
        <Text
          style={{
            fontFamily: fonts.bodyBold,
            fontSize: 12.5,
            color: tokens.inkSecondary,
          }}
        >
          Add Subject to Class Room
        </Text>

        {/* Room / Class Dropdown Selector */}
        <View style={{ gap: 6 }}>
          <Pressable
            onPress={() => setIsRoomDropdownOpen((prev) => !prev)}
            accessibilityRole="button"
            style={({ pressed }) => ({
              flexDirection: 'row',
              alignItems: 'center',
              justifyContent: 'space-between',
              backgroundColor: tokens.surface,
              borderRadius: 11,
              borderWidth: 1,
              borderColor: isRoomDropdownOpen
                ? tokens.accent
                : tokens.surfaceBorder,
              paddingHorizontal: 12,
              minHeight: 42,
              paddingVertical: 8,
              gap: 8,
              opacity: pressed ? 0.9 : 1,
            })}
          >
            <View style={{ flex: 1, gap: 1 }}>
              <Text
                numberOfLines={1}
                style={{
                  fontFamily: fonts.bodyBold,
                  fontSize: 13,
                  color: tokens.inkPrimary,
                }}
              >
                {activeSubjectRoom?.roomName ?? 'Select a Room'}
              </Text>
              <Text
                numberOfLines={1}
                style={{
                  fontFamily: fonts.bodyRegular,
                  fontSize: 11,
                  color: tokens.inkMuted,
                }}
              >
                Room ID: {activeSubjectRoom?.secretCode ?? '—'}
              </Text>
            </View>
            {isRoomDropdownOpen ? (
              <ChevronUp size={16} color={tokens.accent} />
            ) : (
              <ChevronDown size={16} color={tokens.inkSecondary} />
            )}
          </Pressable>

          {isRoomDropdownOpen && (
            <View
              style={{
                backgroundColor: tokens.surface,
                borderRadius: 12,
                borderWidth: 1,
                borderColor: tokens.accentBorder,
                overflow: 'hidden',
              }}
            >
              {rooms.map((r, idx) => {
                const isChosen = r.id === activeSubjectRoom?.id;
                return (
                  <Pressable
                    key={r.id}
                    onPress={() => {
                      setSubjectRoomId(r.id);
                      setIsRoomDropdownOpen(false);
                    }}
                    style={({ pressed }) => ({
                      flexDirection: 'row',
                      alignItems: 'center',
                      justifyContent: 'space-between',
                      paddingHorizontal: 12,
                      paddingVertical: 10,
                      backgroundColor: isChosen
                        ? tokens.accentSoft
                        : pressed
                        ? tokens.chipFill
                        : tokens.surface,
                      borderTopWidth: idx === 0 ? 0 : 1,
                      borderTopColor: tokens.divider,
                      gap: 8,
                    })}
                  >
                    <View style={{ flex: 1, gap: 1 }}>
                      <Text
                        numberOfLines={1}
                        style={{
                          fontFamily: fonts.bodyBold,
                          fontSize: 13,
                          color: isChosen ? tokens.accent : tokens.inkPrimary,
                        }}
                      >
                        {r.roomName}
                      </Text>
                      <Text
                        numberOfLines={1}
                        style={{
                          fontFamily: fonts.bodyRegular,
                          fontSize: 11,
                          color: tokens.inkMuted,
                        }}
                      >
                        {r.secretCode} • {r.semesterBadge}
                      </Text>
                    </View>
                    {isChosen && <Check size={15} color={tokens.accent} />}
                  </Pressable>
                );
              })}
            </View>
          )}
        </View>
        <View
          style={{
            flexDirection: isCompactMobile ? 'column' : 'row',
            gap: 8,
          }}
        >
          <TextInput
            value={newSubjectName}
            onChangeText={setNewSubjectName}
            placeholder="Subject (e.g. CloudComputing)"
            placeholderTextColor={tokens.inkMuted}
            style={{
              flex: isCompactMobile ? undefined : 1,
              backgroundColor: tokens.inputFill,
              borderRadius: 10,
              borderWidth: 1,
              borderColor: tokens.surfaceBorder,
              paddingHorizontal: 10,
              height: 40,
              fontFamily: fonts.bodyRegular,
              fontSize: 13,
              color: tokens.inkPrimary,
            }}
          />
          <TextInput
            value={newSubjectCode}
            onChangeText={setNewSubjectCode}
            autoCapitalize="characters"
            placeholder="Code (CS305)"
            placeholderTextColor={tokens.inkMuted}
            style={{
              width: isCompactMobile ? '100%' : 112,
              backgroundColor: tokens.inputFill,
              borderRadius: 10,
              borderWidth: 1,
              borderColor: tokens.surfaceBorder,
              paddingHorizontal: 10,
              height: 40,
              fontFamily: fonts.bodyBold,
              fontSize: 13,
              color: tokens.inkPrimary,
            }}
          />
        </View>
        <View
          style={{
            flexDirection: isCompactMobile ? 'column' : 'row',
            gap: 8,
          }}
        >
          <TextInput
            value={newSubjectShort}
            onChangeText={setNewSubjectShort}
            placeholder="Short label (optional)"
            placeholderTextColor={tokens.inkMuted}
            style={{
              flex: isCompactMobile ? undefined : 1,
              backgroundColor: tokens.inputFill,
              borderRadius: 10,
              borderWidth: 1,
              borderColor: tokens.surfaceBorder,
              paddingHorizontal: 10,
              height: 40,
              fontFamily: fonts.bodyRegular,
              fontSize: 13,
              color: tokens.inkPrimary,
            }}
          />
          <TextInput
            value={newSubjectInstructor}
            onChangeText={setNewSubjectInstructor}
            placeholder="Instructor"
            placeholderTextColor={tokens.inkMuted}
            style={{
              flex: isCompactMobile ? undefined : 1,
              backgroundColor: tokens.inputFill,
              borderRadius: 10,
              borderWidth: 1,
              borderColor: tokens.surfaceBorder,
              paddingHorizontal: 10,
              height: 40,
              fontFamily: fonts.bodyRegular,
              fontSize: 13,
              color: tokens.inkPrimary,
            }}
          />
        </View>
        <Pressable
          onPress={handleAddSubject}
          style={({ pressed }) => ({
            height: 40,
            borderRadius: 10,
            backgroundColor: tokens.accent,
            flexDirection: 'row',
            alignItems: 'center',
            justifyContent: 'center',
            gap: 6,
            opacity: pressed ? 0.85 : 1,
          })}
        >
          <Plus size={15} color={tokens.accentInk} />
          <Text
            style={{
              fontFamily: fonts.bodyBold,
              fontSize: 13,
              color: tokens.accentInk,
            }}
          >
            Add Subject
          </Text>
        </Pressable>
      </View>

      {/* Existing Subjects Grid on Desktop / List on Mobile */}
      <View
        style={{
          flexDirection: isDesktop ? 'row' : 'column',
          flexWrap: isDesktop ? 'wrap' : 'nowrap',
          gap: 10,
        }}
      >
        {visibleSubjects.length === 0 ? (
          <Text
            style={{
              fontFamily: fonts.bodyRegular,
              fontSize: 12.5,
              color: tokens.inkMuted,
              paddingVertical: 8,
            }}
          >
            No subjects in {activeSubjectRoom?.roomName ?? 'this room'} yet.
            Add one above.
          </Text>
        ) : (
          visibleSubjects.map((subj) => {
            const key = subj.id || `${subj.roomId ?? 'default'}-${subj.code}`;
            const isEditingSubj = editingSubjectKey === key;
            const subjRoom = rooms.find(
              (r) => r.id === (subj.roomId || rooms[0]?.id)
            );

          return (
            <View
              key={key}
              style={{
                width: isDesktop && !isEditingSubj ? '48.8%' : '100%',
                borderRadius: 12,
                borderWidth: 1,
                borderColor: tokens.surfaceBorder,
                backgroundColor: tokens.canvas,
                padding: 11,
                gap: 8,
              }}
            >
              {isEditingSubj ? (
                <View style={{ gap: 8 }}>
                  <View
                    style={{
                      flexDirection: isCompactMobile ? 'column' : 'row',
                      gap: 8,
                    }}
                  >
                    <TextInput
                      value={editSubjName}
                      onChangeText={setEditSubjName}
                      placeholder="Subject Name"
                      placeholderTextColor={tokens.inkMuted}
                      style={{
                        flex: isCompactMobile ? undefined : 1,
                        backgroundColor: tokens.surface,
                        borderRadius: 10,
                        borderWidth: 1,
                        borderColor: tokens.surfaceBorder,
                        paddingHorizontal: 10,
                        height: 38,
                        fontFamily: fonts.bodyMedium,
                        fontSize: 13,
                        color: tokens.inkPrimary,
                      }}
                    />
                    <TextInput
                      value={editSubjCode}
                      onChangeText={setEditSubjCode}
                      autoCapitalize="characters"
                      placeholder="Code"
                      placeholderTextColor={tokens.inkMuted}
                      style={{
                        width: isCompactMobile ? '100%' : 96,
                        backgroundColor: tokens.surface,
                        borderRadius: 10,
                        borderWidth: 1,
                        borderColor: tokens.surfaceBorder,
                        paddingHorizontal: 10,
                        height: 38,
                        fontFamily: fonts.bodyBold,
                        fontSize: 13,
                        color: tokens.inkPrimary,
                      }}
                    />
                  </View>
                  <View
                    style={{
                      flexDirection: isCompactMobile ? 'column' : 'row',
                      gap: 8,
                    }}
                  >
                    <TextInput
                      value={editSubjShort}
                      onChangeText={setEditSubjShort}
                      placeholder="Short label"
                      placeholderTextColor={tokens.inkMuted}
                      style={{
                        flex: isCompactMobile ? undefined : 1,
                        backgroundColor: tokens.surface,
                        borderRadius: 10,
                        borderWidth: 1,
                        borderColor: tokens.surfaceBorder,
                        paddingHorizontal: 10,
                        height: 38,
                        fontFamily: fonts.bodyRegular,
                        fontSize: 12.5,
                        color: tokens.inkPrimary,
                      }}
                    />
                    <TextInput
                      value={editSubjInstructor}
                      onChangeText={setEditSubjInstructor}
                      placeholder="Instructor"
                      placeholderTextColor={tokens.inkMuted}
                      style={{
                        flex: isCompactMobile ? undefined : 1,
                        backgroundColor: tokens.surface,
                        borderRadius: 10,
                        borderWidth: 1,
                        borderColor: tokens.surfaceBorder,
                        paddingHorizontal: 10,
                        height: 38,
                        fontFamily: fonts.bodyRegular,
                        fontSize: 12.5,
                        color: tokens.inkPrimary,
                      }}
                    />
                    <Pressable
                      onPress={() => handleSaveSubjectEdit(key)}
                      style={{
                        paddingHorizontal: 14,
                        height: 38,
                        borderRadius: 10,
                        backgroundColor: tokens.accent,
                        alignItems: 'center',
                        justifyContent: 'center',
                      }}
                    >
                      <Check size={15} color={tokens.accentInk} />
                    </Pressable>
                  </View>
                </View>
              ) : (
                <View
                  style={{
                    flexDirection: 'row',
                    alignItems: 'center',
                    justifyContent: 'space-between',
                    gap: 10,
                  }}
                >
                  <View style={{ flex: 1, gap: 2 }}>
                    <View
                      style={{
                        flexDirection: 'row',
                        alignItems: 'center',
                        gap: 7,
                      }}
                    >
                      <View
                        style={{
                          backgroundColor: tokens.accentSoft,
                          paddingHorizontal: 7,
                          paddingVertical: 2,
                          borderRadius: 6,
                        }}
                      >
                        <Text
                          style={{
                            fontFamily: fonts.bodyBold,
                            fontSize: 10,
                            color: tokens.accent,
                          }}
                        >
                          {subj.code}
                        </Text>
                      </View>
                      <Text
                        numberOfLines={1}
                        style={{
                          flex: 1,
                          fontFamily: fonts.bodyBold,
                          fontSize: 13.5,
                          color: tokens.inkPrimary,
                        }}
                      >
                        {subj.subject}
                      </Text>
                    </View>
                    <Text
                      numberOfLines={1}
                      style={{
                        fontFamily: fonts.bodyRegular,
                        fontSize: 11.5,
                        color: tokens.inkMuted,
                      }}
                    >
                      {subj.shortLabel} • {subj.instructor}
                      {subjRoom ? ` • ${subjRoom.secretCode}` : ''}
                    </Text>
                  </View>

                  <View style={{ flexDirection: 'row', alignItems: 'center', gap: 6 }}>
                    <Pressable
                      onPress={() => {
                        setEditingSubjectKey(key);
                        setEditSubjName(subj.subject);
                        setEditSubjCode(subj.code);
                        setEditSubjShort(subj.shortLabel);
                        setEditSubjInstructor(subj.instructor);
                      }}
                      style={{
                        width: 32,
                        height: 32,
                        borderRadius: 9,
                        backgroundColor: tokens.surface,
                        borderWidth: 1,
                        borderColor: tokens.surfaceBorder,
                        alignItems: 'center',
                        justifyContent: 'center',
                      }}
                    >
                      <Pencil size={13} color={tokens.inkPrimary} />
                    </Pressable>
                    <Pressable
                      onPress={() => handleDeleteSubject(key)}
                      style={{
                        width: 32,
                        height: 32,
                        borderRadius: 9,
                        backgroundColor: tokens.status.urgent.bg,
                        borderWidth: 1,
                        borderColor: tokens.status.urgent.border,
                        alignItems: 'center',
                        justifyContent: 'center',
                      }}
                    >
                      <Trash2 size={13} color={tokens.status.urgent.text} />
                    </Pressable>
                  </View>
                </View>
              )}
            </View>
          );
          })
        )}
      </View>
    </View>
  );

  return (
    <SafeAreaView
      edges={['top', 'bottom']}
      style={{ flex: 1, backgroundColor: tokens.canvas }}
    >
      {/* Header */}
      <View
        style={{
          flexDirection: 'row',
          alignItems: 'center',
          justifyContent: 'space-between',
          paddingHorizontal: isDesktop ? 24 : 16,
          paddingVertical: 12,
          borderBottomWidth: 1,
          borderBottomColor: tokens.divider,
          backgroundColor: tokens.surface,
        }}
      >
        <Pressable
          onPress={() => safeGoBack('/(tabs)/profile')}
          style={{ flexDirection: 'row', alignItems: 'center', gap: 8 }}
        >
          <ArrowLeft size={18} color={tokens.inkPrimary} />
          <Text
            style={{
              fontFamily: fonts.bodyBold,
              fontSize: isDesktop ? 17 : 15,
              color: tokens.inkPrimary,
            }}
          >
            {isAdmin ? 'Admin Console' : 'CR Dashboard'}
          </Text>
        </Pressable>

        <View style={{ flexDirection: 'row', alignItems: 'center', gap: 8 }}>
          <View
            style={{
              backgroundColor: canPublish
                ? tokens.accentSoft
                : tokens.status.urgent.bg,
              paddingHorizontal: 10,
              paddingVertical: 4,
              borderRadius: 999,
            }}
          >
            <Text
              style={{
                fontFamily: fonts.bodyBold,
                fontSize: 11,
                color: canPublish ? tokens.accent : tokens.status.urgent.text,
              }}
            >
              {isAdmin
                ? 'Admin Verified'
                : canPublish
                ? 'CR'
                : 'Restricted'}
            </Text>
          </View>

          <Pressable
            onPress={toggleTheme}
            style={{
              width: 32,
              height: 32,
              borderRadius: 16,
              backgroundColor: tokens.chipFill,
              borderWidth: 1,
              borderColor: tokens.chipBorder,
              alignItems: 'center',
              justifyContent: 'center',
            }}
          >
            {themeMode === 'dark' ? (
              <Sun size={15} color="#FBBF24" />
            ) : (
              <Moon size={15} color={tokens.inkSecondary} />
            )}
          </Pressable>
        </View>
      </View>

      {!canPublish ? (
        <View
          style={{
            flex: 1,
            padding: 24,
            alignItems: 'center',
            justifyContent: 'center',
            gap: 12,
          }}
        >
          <View
            style={{
              width: 56,
              height: 56,
              borderRadius: 28,
              backgroundColor: tokens.status.urgent.bg,
              alignItems: 'center',
              justifyContent: 'center',
            }}
          >
            <ShieldAlert size={26} color={tokens.status.urgent.text} />
          </View>
          <Text
            style={{
              fontFamily: fonts.bodyBold,
              fontSize: 18,
              color: tokens.inkPrimary,
            }}
          >
            Admin or CR Access Required
          </Text>
          <Text
            style={{
              fontFamily: fonts.bodyRegular,
              fontSize: 13,
              color: tokens.inkMuted,
              textAlign: 'center',
              maxWidth: 360,
              lineHeight: 22,
            }}
          >
            Only Admins and CR accounts can access the dashboard to
            post or update deadlines and upload course files.
          </Text>
          <Pressable
            onPress={() => safeGoBack('/(tabs)/profile')}
            style={{
              marginTop: 6,
              paddingHorizontal: 18,
              paddingVertical: 10,
              borderRadius: 12,
              backgroundColor: tokens.accent,
            }}
          >
            <Text
              style={{
                fontFamily: fonts.bodyBold,
                fontSize: 13,
                color: tokens.accentInk,
              }}
            >
              Return
            </Text>
          </Pressable>
        </View>
      ) : (
        <ScrollView
          contentContainerStyle={{
            padding: isDesktop ? 24 : 16,
            paddingBottom: 40,
            gap: 16,
          }}
          keyboardShouldPersistTaps="handled"
          showsVerticalScrollIndicator={false}
        >
          {/* Real-time Supabase Sync Status Banner */}
          {(() => {
            const isOfflineCacheMode =
              syncStatus === 'error' &&
              Boolean(syncMessage?.toLowerCase().includes('offline'));
            return (
          <View
            style={{
              backgroundColor:
                syncStatus === 'synced' && session
                  ? tokens.status.completed.bg
                  : isOfflineCacheMode
                  ? tokens.status.dueSoon.bg
                  : syncStatus === 'error'
                  ? tokens.status.urgent.bg
                  : tokens.surface,
              borderColor:
                syncStatus === 'synced' && session
                  ? tokens.status.completed.border
                  : isOfflineCacheMode
                  ? tokens.status.dueSoon.border
                  : syncStatus === 'error'
                  ? tokens.status.urgent.border
                  : tokens.divider,
              borderWidth: 1,
              borderRadius: 12,
              paddingHorizontal: 14,
              paddingVertical: 10,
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
              {syncStatus === 'synced' && session ? (
                <Cloud size={17} color={tokens.status.completed.text} />
              ) : (
                <CloudOff
                  size={17}
                  color={
                    isOfflineCacheMode
                      ? tokens.status.dueSoon.text
                      : syncStatus === 'error'
                      ? tokens.status.urgent.text
                      : tokens.inkMuted
                  }
                />
              )}
              <View style={{ flex: 1 }}>
                <Text
                  style={{
                    fontFamily: fonts.bodyBold,
                    fontSize: 12.5,
                    color:
                      syncStatus === 'synced' && session
                        ? tokens.status.completed.text
                        : isOfflineCacheMode
                        ? tokens.status.dueSoon.text
                        : syncStatus === 'error'
                        ? tokens.status.urgent.text
                        : tokens.inkPrimary,
                  }}
                >
                  {syncStatus === 'syncing'
                    ? 'Syncing changes...'
                    : syncStatus === 'synced' && session
                    ? 'Live Sync Active'
                    : isOfflineCacheMode
                    ? 'Offline Cache Active'
                    : syncStatus === 'error'
                    ? 'Sync Attention Needed'
                    : 'Not Connected'}
                </Text>
                <Text
                  style={{
                    fontFamily: fonts.bodyRegular,
                    fontSize: 11.5,
                    color:
                      isOfflineCacheMode
                        ? tokens.status.dueSoon.text
                        : syncStatus === 'error'
                        ? tokens.status.urgent.text
                        : tokens.inkMuted,
                    marginTop: 1,
                  }}
                >
                  {syncMessage
                    ? syncMessage
                    : session
                    ? 'All changes sync across connected devices immediately.'
                    : 'Sign in with internet access to manage classroom data.'}
                </Text>
              </View>
            </View>

            <Pressable
              onPress={() => {
                void refreshRemoteData();
              }}
              style={{
                flexDirection: 'row',
                alignItems: 'center',
                gap: 6,
                backgroundColor: tokens.accentSoft,
                paddingHorizontal: 10,
                paddingVertical: 6,
                borderRadius: 8,
              }}
            >
              <RefreshCw size={13} color={tokens.accent} />
              <Text
                style={{
                  fontFamily: fonts.bodyBold,
                  fontSize: 11.5,
                  color: tokens.accent,
                }}
              >
                Sync
              </Text>
            </Pressable>
          </View>
            );
          })()}

          {feedback ? (
            <View
              style={{
                backgroundColor:
                  feedback.type === 'error'
                    ? tokens.status.urgent.bg
                    : tokens.status.completed.bg,
                borderColor:
                  feedback.type === 'error'
                    ? tokens.status.urgent.border
                    : tokens.status.completed.border,
                borderWidth: 1,
                borderRadius: 12,
                padding: 12,
              }}
            >
              <Text
                style={{
                  fontFamily: fonts.bodyBold,
                  fontSize: 12.5,
                  color:
                    feedback.type === 'error'
                      ? tokens.status.urgent.text
                      : tokens.status.completed.text,
                }}
              >
                {feedback.text}
              </Text>
            </View>
          ) : null}

          {/* Responsive Summary Strip (4 columns on desktop, 2x2 on mobile) */}
          <View
            style={{
              flexDirection: 'row',
              flexWrap: 'wrap',
              gap: 10,
            }}
          >
            {(isAdmin
              ? [
                  {
                    label: 'Class Rooms',
                    value: String(rooms.length),
                    color: tokens.inkPrimary,
                    bg: tokens.surface,
                  },
                  {
                    label: 'Deadlines',
                    value: String(deadlines.length),
                    color: tokens.accent,
                    bg: tokens.surface,
                  },
                  {
                    label: 'Files & Assets',
                    value: String(assets.length),
                    color: tokens.status.completed.text,
                    bg: tokens.surface,
                  },
                  {
                    label: 'Active Room Code',
                    value: activeRoom?.secretCode ?? '—',
                    color: tokens.heroText,
                    bg: tokens.heroBg,
                  },
                ]
              : [
                  {
                    label: 'Room Subjects',
                    value: String(classSubjects.length),
                    color: tokens.inkPrimary,
                    bg: tokens.surface,
                  },
                  {
                    label: 'Deadlines',
                    value: String(deadlines.length),
                    color: tokens.accent,
                    bg: tokens.surface,
                  },
                  {
                    label: 'Files & Assets',
                    value: String(assets.length),
                    color: tokens.status.completed.text,
                    bg: tokens.surface,
                  },
                  {
                    label: 'Assigned Room',
                    value:
                      roomMembers.find(
                        (m) => m.roomId === profile.roomId && m.roomCode
                      )?.roomCode ??
                      profile.roomCode ??
                      (profile.roomId ? 'Assigned' : 'Unassigned'),
                    color: tokens.heroText,
                    bg: tokens.heroBg,
                  },
                ]
            ).map((stat) => (
              <View
                key={stat.label}
                style={{
                  flexBasis: isDesktop ? '23.8%' : '48%',
                  flexGrow: 1,
                  backgroundColor: stat.bg,
                  borderRadius: 14,
                  borderWidth: 1,
                  borderColor:
                    stat.bg === tokens.heroBg
                      ? tokens.heroBorder
                      : tokens.surfaceBorder,
                  padding: 12,
                  gap: 2,
                }}
              >
                <Text
                  numberOfLines={1}
                  style={{
                    fontFamily: fonts.bodyBold,
                    fontSize: 16,
                    color: stat.color,
                  }}
                >
                  {stat.value}
                </Text>
                <Text
                  style={{
                    fontFamily: fonts.bodyMedium,
                    fontSize: 11.5,
                    color:
                      stat.bg === tokens.heroBg
                        ? tokens.heroSubtext
                        : tokens.inkMuted,
                  }}
                >
                  {stat.label}
                </Text>
              </View>
            ))}
          </View>

          {/* Dashboard Tab Switcher */}
          <ScrollView
            horizontal
            showsHorizontalScrollIndicator={false}
            contentContainerStyle={{ gap: 8 }}
          >
            {availableTabs.map((tab) => {
              const active = activeTab === tab.key;
              const IconComp =
                tab.key === 'rooms'
                  ? KeyRound
                  : tab.key === 'subjects'
                  ? BookOpen
                  : tab.key === 'deadlines'
                  ? CalendarClock
                  : tab.key === 'files'
                  ? FolderOpen
                  : tab.key === 'people'
                  ? Users
                  : Megaphone;
              return (
                <Pressable
                  key={tab.key}
                  onPress={() => setSelectedTab(tab.key)}
                  style={({ pressed }) => ({
                    flexDirection: 'row',
                    alignItems: 'center',
                    gap: 7,
                    paddingHorizontal: 13,
                    paddingVertical: 9,
                    borderRadius: 12,
                    backgroundColor: active ? tokens.accent : tokens.surface,
                    borderWidth: 1,
                    borderColor: active ? tokens.accent : tokens.surfaceBorder,
                    opacity: pressed ? 0.85 : 1,
                  })}
                >
                  <IconComp
                    size={15}
                    color={active ? tokens.accentInk : tokens.inkSecondary}
                  />
                  <Text
                    style={{
                      fontFamily: fonts.bodyBold,
                      fontSize: 13,
                      color: active ? tokens.accentInk : tokens.inkPrimary,
                    }}
                  >
                    {tab.label}
                  </Text>
                  {typeof tab.badgeCount === 'number' && (
                    <View
                      style={{
                        paddingHorizontal: 6,
                        paddingVertical: 1,
                        borderRadius: 999,
                        backgroundColor: active
                          ? tokens.mode === 'dark'
                            ? tokens.heroChipBg
                            : 'rgba(255,255,255,0.22)'
                          : tokens.chipFill,
                      }}
                    >
                      <Text
                        style={{
                          fontFamily: fonts.displayBold,
                          fontSize: 10,
                          color: active ? tokens.accentInk : tokens.inkSecondary,
                        }}
                      >
                        {tab.badgeCount}
                      </Text>
                    </View>
                  )}
                </Pressable>
              );
            })}
          </ScrollView>

          {/* Active Dashboard Tab Content */}
          {activeTab === 'rooms' && isAdmin ? (
            isDesktop ? (
              <View
                style={{
                  flexDirection: 'row',
                  alignItems: 'flex-start',
                  gap: 16,
                }}
              >
                <View style={{ flex: 1 }}>{createRoomCard}</View>
                <View style={{ flex: 1.25 }}>{classRoomsCard}</View>
              </View>
            ) : (
              <View style={{ gap: 16 }}>
                {createRoomCard}
                {classRoomsCard}
              </View>
            )
          ) : null}

          {activeTab === 'subjects' && isAdmin ? roomSubjectsCard : null}

          {activeTab === 'deadlines' ? (
            <DashboardDeadlinesPanel
              isAdmin={isAdmin}
              isDesktop={isDesktop}
              onFeedback={setFeedback}
            />
          ) : null}

          {activeTab === 'files' ? (
            <DashboardAssetsPanel
              isAdmin={isAdmin}
              isDesktop={isDesktop}
              onFeedback={setFeedback}
            />
          ) : null}

          {activeTab === 'people' && isAdmin ? (
            <DashboardPeoplePanel
              selectedRoomId={selectedRoomId}
              onSelectRoom={setSelectedRoomId}
              isDesktop={isDesktop}
              onFeedback={setFeedback}
            />
          ) : null}

          {activeTab === 'updates' && canPublish ? (
            <View style={{ gap: 16 }}>
              {/* Send In-App Popup / Announcement Card */}
              <View
                style={{
                  backgroundColor: tokens.surface,
                  borderRadius: 18,
                  borderWidth: 1,
                  borderColor: tokens.surfaceBorder,
                  padding: 16,
                  gap: 12,
                }}
              >
                <View style={{ flexDirection: 'row', alignItems: 'center', gap: 8 }}>
                  <Megaphone size={16} color={tokens.accent} />
                  <Text
                    style={{
                      fontFamily: fonts.displayBold,
                      fontSize: 16,
                      color: tokens.inkPrimary,
                    }}
                  >
                    {isAdmin ? 'Send In-App Popup Message' : 'Post Room Announcement'}
                  </Text>
                </View>

                <Text
                  style={{
                    fontFamily: fonts.bodyRegular,
                    fontSize: 12,
                    color: tokens.inkMuted,
                  }}
                >
                  {isAdmin
                    ? 'Instantly display a live popup inside Samay (and send a phone alert if push is enabled) to all users, a specific room, or an individual user.'
                    : `Broadcast an instant room announcement${
                        profile.roomName ? ` for ${profile.roomName}` : ''
                      }.`}
                </Text>

                {/* Audience Selector (Admin Only; CR is scoped to their room) */}
                {isAdmin ? (
                  <View style={{ gap: 6 }}>
                  <Text
                    style={{
                      fontFamily: fonts.bodyBold,
                      fontSize: 11.5,
                      color: tokens.inkSecondary,
                    }}
                  >
                    Target Audience
                  </Text>
                  <View style={{ flexDirection: 'row', flexWrap: 'wrap', gap: 8 }}>
                    {(
                      [
                        { key: 'all', label: 'All Users' },
                        { key: 'room', label: 'Class Room' },
                        { key: 'user', label: 'Specific User' },
                      ] as const
                    ).map((opt) => {
                      const active = popupAudience === opt.key;
                      return (
                        <Pressable
                          key={opt.key}
                          onPress={() => {
                            setPopupAudience(opt.key);
                            if (opt.key === 'room' && !popupTargetRoomId && rooms[0]?.id) {
                              setPopupTargetRoomId(rooms[0].id);
                            }
                            if (
                              opt.key === 'user' &&
                              !popupTargetUserId &&
                              participants[0]?.id
                            ) {
                              setPopupTargetUserId(participants[0].id);
                            }
                          }}
                          style={{
                            paddingHorizontal: 12,
                            paddingVertical: 7,
                            borderRadius: 9,
                            backgroundColor: active
                              ? tokens.accentSoft
                              : tokens.chipFill,
                            borderWidth: 1,
                            borderColor: active
                              ? tokens.accentBorder
                              : tokens.chipBorder,
                          }}
                        >
                          <Text
                            style={{
                              fontFamily: fonts.bodyBold,
                              fontSize: 12,
                              color: active ? tokens.accent : tokens.inkSecondary,
                            }}
                          >
                            {opt.label}
                          </Text>
                        </Pressable>
                      );
                    })}
                  </View>

                  {popupAudience === 'room' ? (
                    <ScrollView
                      horizontal
                      showsHorizontalScrollIndicator={false}
                      contentContainerStyle={{ gap: 6, paddingTop: 4 }}
                    >
                      {rooms.map((rm) => {
                        const selected =
                          (popupTargetRoomId || rooms[0]?.id) === rm.id;
                        return (
                          <Pressable
                            key={rm.id}
                            onPress={() => setPopupTargetRoomId(rm.id)}
                            style={{
                              paddingHorizontal: 10,
                              paddingVertical: 6,
                              borderRadius: 8,
                              backgroundColor: selected
                                ? tokens.accent
                                : tokens.inputFill,
                              borderWidth: 1,
                              borderColor: selected
                                ? tokens.accent
                                : tokens.surfaceBorder,
                            }}
                          >
                            <Text
                              style={{
                                fontFamily: fonts.bodyBold,
                                fontSize: 11.5,
                                color: selected ? tokens.accentInk : tokens.inkPrimary,
                              }}
                            >
                              {rm.roomName} ({rm.secretCode})
                            </Text>
                          </Pressable>
                        );
                      })}
                    </ScrollView>
                  ) : null}

                  {popupAudience === 'user' ? (
                    <ScrollView
                      horizontal
                      showsHorizontalScrollIndicator={false}
                      contentContainerStyle={{ gap: 6, paddingTop: 4 }}
                    >
                      {participants.map((u) => {
                        const selected =
                          (popupTargetUserId || participants[0]?.id) === u.id;
                        return (
                          <Pressable
                            key={u.id}
                            onPress={() => setPopupTargetUserId(u.id)}
                            style={{
                              paddingHorizontal: 10,
                              paddingVertical: 6,
                              borderRadius: 8,
                              backgroundColor: selected
                                ? tokens.accent
                                : tokens.inputFill,
                              borderWidth: 1,
                              borderColor: selected
                                ? tokens.accent
                                : tokens.surfaceBorder,
                            }}
                          >
                            <Text
                              style={{
                                fontFamily: fonts.bodyBold,
                                fontSize: 11.5,
                                color: selected ? tokens.accentInk : tokens.inkPrimary,
                              }}
                            >
                              {u.fullName} ({u.rollNumber || u.email})
                            </Text>
                          </Pressable>
                        );
                      })}
                    </ScrollView>
                  ) : null}
                  </View>
                ) : (
                  <View
                    style={{
                      paddingHorizontal: 11,
                      paddingVertical: 8,
                      borderRadius: 10,
                      backgroundColor: tokens.accentSoft,
                      borderWidth: 1,
                      borderColor: tokens.accentBorder,
                    }}
                  >
                    <Text
                      style={{
                        fontFamily: fonts.bodyBold,
                        fontSize: 11.5,
                        color: tokens.accentText,
                      }}
                    >
                      Room Scope: {profile.roomName || 'Assigned Class Room'}
                    </Text>
                  </View>
                )}

                {/* Severity Style Selector */}
                <View style={{ gap: 6 }}>
                  <Text
                    style={{
                      fontFamily: fonts.bodyBold,
                      fontSize: 11.5,
                      color: tokens.inkSecondary,
                    }}
                  >
                    Popup Priority
                  </Text>
                  <View style={{ flexDirection: 'row', gap: 8 }}>
                    {(
                      [
                        { key: 'info', label: 'Announcement' },
                        { key: 'important', label: 'Important' },
                        { key: 'urgent', label: 'Urgent' },
                      ] as const
                    ).map((sev) => {
                      const active = popupSeverity === sev.key;
                      return (
                        <Pressable
                          key={sev.key}
                          onPress={() => setPopupSeverity(sev.key)}
                          style={{
                            paddingHorizontal: 11,
                            paddingVertical: 6,
                            borderRadius: 9,
                            backgroundColor: active
                              ? sev.key === 'urgent'
                                ? tokens.status.urgent.bg
                                : sev.key === 'important'
                                  ? tokens.status.dueSoon.bg
                                  : tokens.accentSoft
                              : tokens.chipFill,
                            borderWidth: 1,
                            borderColor: active
                              ? sev.key === 'urgent'
                                ? tokens.status.urgent.border
                                : sev.key === 'important'
                                  ? tokens.status.dueSoon.border
                                  : tokens.accentBorder
                              : tokens.chipBorder,
                          }}
                        >
                          <Text
                            style={{
                              fontFamily: fonts.bodyBold,
                              fontSize: 11.5,
                              color: active
                                ? sev.key === 'urgent'
                                  ? tokens.status.urgent.text
                                  : sev.key === 'important'
                                    ? tokens.status.dueSoon.text
                                    : tokens.accent
                                : tokens.inkSecondary,
                            }}
                          >
                            {sev.label}
                          </Text>
                        </Pressable>
                      );
                    })}
                  </View>
                </View>

                <View style={{ gap: 4 }}>
                  <Text
                    style={{
                      fontFamily: fonts.bodyBold,
                      fontSize: 11.5,
                      color: tokens.inkSecondary,
                    }}
                  >
                    Popup Title
                  </Text>
                  <TextInput
                    value={popupTitle}
                    onChangeText={setPopupTitle}
                    placeholder="e.g. Lab Schedule Changed / Important Notice"
                    placeholderTextColor={tokens.inkMuted}
                    style={{
                      backgroundColor: tokens.inputFill,
                      borderRadius: 10,
                      borderWidth: 1,
                      borderColor: tokens.surfaceBorder,
                      paddingHorizontal: 12,
                      height: 42,
                      fontFamily: fonts.bodyRegular,
                      fontSize: 13.5,
                      color: tokens.inkPrimary,
                    }}
                  />
                </View>

                <View style={{ gap: 4 }}>
                  <Text
                    style={{
                      fontFamily: fonts.bodyBold,
                      fontSize: 11.5,
                      color: tokens.inkSecondary,
                    }}
                  >
                    Popup Message
                  </Text>
                  <TextInput
                    value={popupMessage}
                    onChangeText={setPopupMessage}
                    multiline
                    placeholder="Write the message users will see in their popup..."
                    placeholderTextColor={tokens.inkMuted}
                    style={{
                      backgroundColor: tokens.inputFill,
                      borderRadius: 10,
                      borderWidth: 1,
                      borderColor: tokens.surfaceBorder,
                      paddingHorizontal: 12,
                      paddingVertical: 10,
                      minHeight: 74,
                      textAlignVertical: 'top',
                      fontFamily: fonts.bodyRegular,
                      fontSize: 13.5,
                      color: tokens.inkPrimary,
                    }}
                  />
                </View>

                <View
                  style={{
                    flexDirection: isDesktop ? 'row' : 'column',
                    gap: 10,
                  }}
                >
                  <View style={{ flex: 0.9, gap: 4 }}>
                    <Text
                      style={{
                        fontFamily: fonts.bodyBold,
                        fontSize: 11.5,
                        color: tokens.inkSecondary,
                      }}
                    >
                      Optional Button Text
                    </Text>
                    <TextInput
                      value={popupActionLabel}
                      onChangeText={setPopupActionLabel}
                      placeholder="e.g. Open Form (optional)"
                      placeholderTextColor={tokens.inkMuted}
                      style={{
                        backgroundColor: tokens.inputFill,
                        borderRadius: 10,
                        borderWidth: 1,
                        borderColor: tokens.surfaceBorder,
                        paddingHorizontal: 12,
                        height: 40,
                        fontFamily: fonts.bodyRegular,
                        fontSize: 13,
                        color: tokens.inkPrimary,
                      }}
                    />
                  </View>
                  <View style={{ flex: 1.3, gap: 4 }}>
                    <Text
                      style={{
                        fontFamily: fonts.bodyBold,
                        fontSize: 11.5,
                        color: tokens.inkSecondary,
                      }}
                    >
                      Optional Action URL
                    </Text>
                    <TextInput
                      value={popupActionUrl}
                      onChangeText={setPopupActionUrl}
                      autoCapitalize="none"
                      autoCorrect={false}
                      placeholder="https://... (leave empty for text only)"
                      placeholderTextColor={tokens.inkMuted}
                      style={{
                        backgroundColor: tokens.inputFill,
                        borderRadius: 10,
                        borderWidth: 1,
                        borderColor: tokens.surfaceBorder,
                        paddingHorizontal: 12,
                        height: 40,
                        fontFamily: fonts.bodyRegular,
                        fontSize: 13,
                        color: tokens.inkPrimary,
                      }}
                    />
                  </View>
                </View>

                {/* Attach Image to Popup */}
                <View style={{ gap: 8 }}>
                  <Text
                    style={{
                      fontFamily: fonts.bodyBold,
                      fontSize: 11.5,
                      color: tokens.inkSecondary,
                    }}
                  >
                    Attach Image (Optional)
                  </Text>
                  <Pressable
                    onPress={async () => {
                      setFeedback(null);
                      try {
                        const result = await DocumentPicker.getDocumentAsync({
                          type: 'image/*',
                          copyToCacheDirectory: true,
                          multiple: false,
                        });
                        if (
                          result.canceled ||
                          !result.assets ||
                          result.assets.length === 0
                        ) {
                          return;
                        }
                        const staged = await stagePickedDocuments([
                          result.assets[0],
                        ]);
                        if (staged[0]) {
                          setPopupPickedImage(staged[0]);
                        }
                      } catch (err) {
                        setFeedback({
                          type: 'error',
                          text:
                            err instanceof Error && err.message
                              ? err.message
                              : 'Unable to read the selected image.',
                        });
                      }
                    }}
                    style={({ pressed }) => ({
                      flexDirection: 'row',
                      alignItems: 'center',
                      justifyContent: 'space-between',
                      backgroundColor: popupPickedImage
                        ? tokens.status.completed.bg
                        : tokens.inputFill,
                      borderRadius: 10,
                      borderWidth: 1,
                      borderColor: popupPickedImage
                        ? tokens.status.completed.border
                        : tokens.surfaceBorder,
                      paddingHorizontal: 12,
                      paddingVertical: 10,
                      opacity: pressed ? 0.85 : 1,
                    })}
                  >
                    <View
                      style={{
                        flexDirection: 'row',
                        alignItems: 'center',
                        gap: 8,
                        flex: 1,
                      }}
                    >
                      <ImageIcon
                        size={16}
                        color={
                          popupPickedImage
                            ? tokens.status.completed.text
                            : tokens.accent
                        }
                      />
                      <Text
                        numberOfLines={1}
                        style={{
                          fontFamily: fonts.bodyMedium,
                          fontSize: 12.5,
                          color: popupPickedImage
                            ? tokens.status.completed.text
                            : tokens.inkPrimary,
                          flex: 1,
                        }}
                      >
                        {popupPickedImage
                          ? popupPickedImage.name
                          : 'Attach Image (Optional)'}
                      </Text>
                    </View>
                    {popupPickedImage ? (
                      <Pressable
                        onPress={(e) => {
                          e.stopPropagation();
                          setPopupPickedImage(undefined);
                        }}
                        style={{
                          paddingHorizontal: 8,
                          paddingVertical: 3,
                          borderRadius: 6,
                          backgroundColor: tokens.surface,
                        }}
                      >
                        <X size={13} color={tokens.inkSecondary} />
                      </Pressable>
                    ) : null}
                  </Pressable>

                  {popupPickedImage?.uri ? (
                    <Image
                      source={{ uri: popupPickedImage.uri }}
                      resizeMode="cover"
                      style={{
                        width: '100%',
                        height: 150,
                        borderRadius: 12,
                        backgroundColor: tokens.inputFill,
                      }}
                    />
                  ) : null}
                </View>

                <Pressable
                  disabled={sendingPopup}
                  onPress={async () => {
                    setSendingPopup(true);
                    try {
                      const resolvedRoomId = !isAdmin
                        ? profile.roomId
                        : popupAudience === 'room'
                          ? popupTargetRoomId || rooms[0]?.id
                          : undefined;
                      const resolvedUserId = !isAdmin
                        ? undefined
                        : popupAudience === 'user'
                          ? popupTargetUserId || participants[0]?.id
                          : undefined;

                      if ((!isAdmin || popupAudience === 'room') && !resolvedRoomId) {
                        setFeedback({
                          type: 'error',
                          text: isAdmin
                            ? 'Select a valid class room first.'
                            : 'No assigned class room found.',
                        });
                        return;
                      }
                      if (isAdmin && popupAudience === 'user' && !resolvedUserId) {
                        setFeedback({
                          type: 'error',
                          text: 'Select a user first.',
                        });
                        return;
                      }

                      const res = await publishAdminPopup({
                        title: popupTitle,
                        message: popupMessage,
                        severity: popupSeverity,
                        targetRoomId: resolvedRoomId,
                        targetUserId: resolvedUserId,
                        actionLabel: popupActionLabel,
                        actionUrl: popupActionUrl,
                        pickedImage: popupPickedImage,
                      });
                      if (res.error) {
                        setFeedback({ type: 'error', text: res.error });
                      } else {
                        setFeedback({
                          type: 'ok',
                          text: isAdmin
                            ? 'In-app popup message sent successfully.'
                            : 'Announcement posted to room.',
                        });
                        setPopupTitle('');
                        setPopupMessage('');
                        setPopupActionLabel('');
                        setPopupActionUrl('');
                        setPopupPickedImage(undefined);
                      }
                    } finally {
                      setSendingPopup(false);
                    }
                  }}
                  style={({ pressed }) => ({
                    height: 46,
                    borderRadius: 12,
                    backgroundColor: tokens.accent,
                    flexDirection: 'row',
                    alignItems: 'center',
                    justifyContent: 'center',
                    gap: 8,
                    opacity: sendingPopup || pressed ? 0.85 : 1,
                  })}
                >
                  <Send size={15} color={tokens.accentInk} />
                  <Text
                    style={{
                      fontFamily: fonts.bodyBold,
                      fontSize: 14,
                      color: tokens.accentInk,
                    }}
                  >
                    {sendingPopup
                      ? isAdmin
                        ? 'Sending Popup...'
                        : 'Posting...'
                      : isAdmin
                        ? 'Send In-App Popup'
                        : 'Post Announcement'}
                  </Text>
                </Pressable>
              </View>

              {/* Sent In-App Popups History */}
              <View
                style={{
                  backgroundColor: tokens.surface,
                  borderRadius: 18,
                  borderWidth: 1,
                  borderColor: tokens.surfaceBorder,
                  padding: 16,
                  gap: 10,
                }}
              >
                <Text
                  style={{
                    fontFamily: fonts.displayBold,
                    fontSize: 15,
                    color: tokens.inkPrimary,
                  }}
                >
                  {isAdmin
                    ? `Sent In-App Popups (${adminPopups.length})`
                    : `Room Announcements (${crRoomPopups.length})`}
                </Text>
                {(isAdmin ? adminPopups : crRoomPopups).length === 0 ? (
                  <Text
                    style={{
                      fontFamily: fonts.bodyRegular,
                      fontSize: 12.5,
                      color: tokens.inkMuted,
                    }}
                  >
                    {isAdmin
                      ? 'No in-app popups sent yet.'
                      : 'No room announcements posted yet.'}
                  </Text>
                ) : (
                  (isAdmin ? adminPopups : crRoomPopups).map((item) => {
                    const targetUser = item.targetUserId
                      ? participants.find((p) => p.id === item.targetUserId)
                      : undefined;
                    const targetRoom = item.targetRoomId
                      ? rooms.find((r) => r.id === item.targetRoomId)
                      : undefined;
                    const audienceLabel = targetUser
                      ? `User: ${targetUser.fullName}`
                      : targetRoom
                        ? `Room: ${targetRoom.roomName}`
                        : item.targetRoomId
                          ? `Room: ${
                              item.targetRoomId === profile.roomId
                                ? profile.roomName || 'Assigned Room'
                                : 'Class Room'
                            }`
                          : 'All Users';
                    return (
                      <View
                        key={item.id}
                        style={{
                          backgroundColor: tokens.inputFill,
                          borderRadius: 12,
                          borderWidth: 1,
                          borderColor: tokens.surfaceBorder,
                          padding: 12,
                          gap: 6,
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
                          <View style={{ flex: 1, gap: 2 }}>
                            <Text
                              style={{
                                fontFamily: fonts.bodyBold,
                                fontSize: 13.5,
                                color: tokens.inkPrimary,
                              }}
                            >
                              {item.title}
                            </Text>
                            <Text
                              style={{
                                fontFamily: fonts.bodyBold,
                                fontSize: 10,
                                color: tokens.accent,
                              }}
                            >
                              {item.severity.toUpperCase()} • {audienceLabel}
                            </Text>
                          </View>
                          <View style={{ flexDirection: 'row', gap: 6 }}>
                            <Pressable
                              onPress={() => previewAdminPopup(item)}
                              style={{
                                paddingHorizontal: 10,
                                paddingVertical: 5,
                                borderRadius: 8,
                                backgroundColor: tokens.accentSoft,
                              }}
                            >
                              <Text
                                style={{
                                  fontFamily: fonts.bodyBold,
                                  fontSize: 11.5,
                                  color: tokens.accent,
                                }}
                              >
                                Preview
                              </Text>
                            </Pressable>
                            <Pressable
                              onPress={() => {
                                void deleteAdminPopup(
                                  item.id,
                                  item.source,
                                  item.imageStoragePath
                                );
                              }}
                              style={{
                                padding: 6,
                                borderRadius: 8,
                                backgroundColor: tokens.status.urgent.bg,
                              }}
                            >
                              <Trash2 size={14} color={tokens.status.urgent.text} />
                            </Pressable>
                          </View>
                        </View>
                        {item.imageUrl ? (
                          <Image
                            source={{ uri: item.imageUrl }}
                            resizeMode="cover"
                            style={{
                              width: '100%',
                              height: 110,
                              borderRadius: 9,
                              backgroundColor: tokens.surface,
                            }}
                          />
                        ) : null}
                        <Text
                          style={{
                            fontFamily: fonts.bodyRegular,
                            fontSize: 12.5,
                            color: tokens.inkSecondary,
                          }}
                        >
                          {item.message}
                        </Text>
                      </View>
                    );
                  })
                )}
              </View>

              {isAdmin ? (
                <>
                  <View
                    style={{
                      backgroundColor: tokens.surface,
                      borderRadius: 18,
                      borderWidth: 1,
                      borderColor: tokens.surfaceBorder,
                      padding: 16,
                      gap: 12,
                    }}
                  >
                    <View style={{ flexDirection: 'row', alignItems: 'center', gap: 8 }}>
                      <BellRing size={16} color={tokens.accent} />
                  <Text
                    style={{
                      fontFamily: fonts.displayBold,
                      fontSize: 16,
                      color: tokens.inkPrimary,
                    }}
                  >
                    Notify Users of App Patch Update
                  </Text>
                </View>

                <Text
                  style={{
                    fontFamily: fonts.bodyRegular,
                    fontSize: 12,
                    color: tokens.inkMuted,
                  }}
                >
                  Installed version: v{installedAppDisplayVersion}. Users already on the latest version will not be notified; older app versions receive the popup and notification bar alert.
                </Text>

                <View style={{ flexDirection: isDesktop ? 'row' : 'column', gap: 10 }}>
                  <View style={{ flex: 0.7, gap: 4 }}>
                    <Text
                      style={{
                        fontFamily: fonts.bodyBold,
                        fontSize: 11.5,
                        color: tokens.inkSecondary,
                      }}
                    >
                      Version Label
                    </Text>
                    <TextInput
                      value={patchVersion}
                      onChangeText={setPatchVersion}
                      placeholder="v1.0.1"
                      placeholderTextColor={tokens.inkMuted}
                      style={{
                        backgroundColor: tokens.inputFill,
                        borderRadius: 10,
                        borderWidth: 1,
                        borderColor: tokens.surfaceBorder,
                        paddingHorizontal: 12,
                        height: 42,
                        fontFamily: fonts.bodyRegular,
                        fontSize: 13.5,
                        color: tokens.inkPrimary,
                      }}
                    />
                  </View>

                  <View style={{ flex: 1.3, gap: 4 }}>
                    <Text
                      style={{
                        fontFamily: fonts.bodyBold,
                        fontSize: 11.5,
                        color: tokens.inkSecondary,
                      }}
                    >
                      Popup Title
                    </Text>
                    <TextInput
                      value={patchTitle}
                      onChangeText={setPatchTitle}
                      placeholder="New App Patch Available"
                      placeholderTextColor={tokens.inkMuted}
                      style={{
                        backgroundColor: tokens.inputFill,
                        borderRadius: 10,
                        borderWidth: 1,
                        borderColor: tokens.surfaceBorder,
                        paddingHorizontal: 12,
                        height: 42,
                        fontFamily: fonts.bodyRegular,
                        fontSize: 13.5,
                        color: tokens.inkPrimary,
                      }}
                    />
                  </View>
                </View>

                <View style={{ gap: 4 }}>
                  <Text
                    style={{
                      fontFamily: fonts.bodyBold,
                      fontSize: 11.5,
                      color: tokens.inkSecondary,
                    }}
                  >
                    Release Notes / Patch Message
                  </Text>
                  <TextInput
                    value={patchMessage}
                    onChangeText={setPatchMessage}
                    multiline
                    placeholder="What's new in this APK release..."
                    placeholderTextColor={tokens.inkMuted}
                    style={{
                      backgroundColor: tokens.inputFill,
                      borderRadius: 10,
                      borderWidth: 1,
                      borderColor: tokens.surfaceBorder,
                      paddingHorizontal: 12,
                      paddingVertical: 10,
                      minHeight: 74,
                      textAlignVertical: 'top',
                      fontFamily: fonts.bodyRegular,
                      fontSize: 13.5,
                      color: tokens.inkPrimary,
                    }}
                  />
                </View>

                <View style={{ gap: 4 }}>
                  <Text
                    style={{
                      fontFamily: fonts.bodyBold,
                      fontSize: 11.5,
                      color: tokens.inkSecondary,
                    }}
                  >
                    GitHub Release Download URL
                  </Text>
                  <TextInput
                    value={patchUrl}
                    onChangeText={setPatchUrl}
                    autoCapitalize="none"
                    autoCorrect={false}
                    placeholder="https://github.com/awtpx/samay/releases/latest"
                    placeholderTextColor={tokens.inkMuted}
                    style={{
                      backgroundColor: tokens.inputFill,
                      borderRadius: 10,
                      borderWidth: 1,
                      borderColor: tokens.surfaceBorder,
                      paddingHorizontal: 12,
                      height: 42,
                      fontFamily: fonts.bodyRegular,
                      fontSize: 13,
                      color: tokens.inkPrimary,
                    }}
                  />
                </View>

                <Pressable
                  disabled={publishingPatch}
                  onPress={async () => {
                    setPublishingPatch(true);
                    try {
                      const res = await publishAppUpdate({
                        versionLabel: patchVersion,
                        title: patchTitle,
                        message: patchMessage,
                        downloadUrl: patchUrl,
                      });
                      if (res.error) {
                        setFeedback({ type: 'error', text: res.error });
                      } else {
                        setFeedback({
                          type: 'ok',
                          text: `Published patch notice ${patchVersion} to all users.`,
                        });
                      }
                    } finally {
                      setPublishingPatch(false);
                    }
                  }}
                  style={({ pressed }) => ({
                    height: 46,
                    borderRadius: 12,
                    backgroundColor: tokens.accent,
                    flexDirection: 'row',
                    alignItems: 'center',
                    justifyContent: 'center',
                    gap: 8,
                    opacity: publishingPatch || pressed ? 0.85 : 1,
                  })}
                >
                  <Download size={16} color={tokens.accentInk} />
                  <Text
                    style={{
                      fontFamily: fonts.bodyBold,
                      fontSize: 14,
                      color: tokens.accentInk,
                    }}
                  >
                    {publishingPatch
                      ? 'Publishing Update...'
                      : 'Notify All Users & Publish Update'}
                  </Text>
                </Pressable>
              </View>

              <View
                style={{
                  backgroundColor: tokens.surface,
                  borderRadius: 18,
                  borderWidth: 1,
                  borderColor: tokens.surfaceBorder,
                  padding: 16,
                  gap: 10,
                }}
              >
                <Text
                  style={{
                    fontFamily: fonts.displayBold,
                    fontSize: 15,
                    color: tokens.inkPrimary,
                  }}
                >
                  Published Patch History ({appUpdates.length})
                </Text>
                {appUpdates.length === 0 ? (
                  <Text
                    style={{
                      fontFamily: fonts.bodyRegular,
                      fontSize: 12.5,
                      color: tokens.inkMuted,
                    }}
                  >
                    No patch announcements published yet.
                  </Text>
                ) : (
                  appUpdates.map((item) => (
                    <View
                      key={item.id}
                      style={{
                        backgroundColor: tokens.inputFill,
                        borderRadius: 12,
                        borderWidth: 1,
                        borderColor: tokens.surfaceBorder,
                        padding: 12,
                        gap: 6,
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
                        <Text
                          style={{
                            fontFamily: fonts.bodyBold,
                            fontSize: 13.5,
                            color: tokens.inkPrimary,
                            flex: 1,
                          }}
                        >
                          {item.versionLabel} • {item.title}
                        </Text>
                        <View style={{ flexDirection: 'row', gap: 6 }}>
                          <Pressable
                            onPress={() => openPatchUpdate(item)}
                            style={{
                              paddingHorizontal: 10,
                              paddingVertical: 5,
                              borderRadius: 8,
                              backgroundColor: tokens.accentSoft,
                            }}
                          >
                            <Text
                              style={{
                                fontFamily: fonts.bodyBold,
                                fontSize: 11.5,
                                color: tokens.accent,
                              }}
                            >
                              Preview Popup
                            </Text>
                          </Pressable>
                          <Pressable
                            onPress={() => {
                              void deleteAppUpdate(item.id);
                            }}
                            style={{
                              padding: 6,
                              borderRadius: 8,
                              backgroundColor: tokens.status.urgent.bg,
                            }}
                          >
                            <Trash2 size={14} color={tokens.status.urgent.text} />
                          </Pressable>
                        </View>
                      </View>
                      <Text
                        style={{
                          fontFamily: fonts.bodyRegular,
                          fontSize: 12.5,
                          color: tokens.inkBody,
                        }}
                      >
                        {item.message}
                      </Text>
                      <Text
                        numberOfLines={1}
                        style={{
                          fontFamily: fonts.bodyMedium,
                          fontSize: 11,
                          color: tokens.accent,
                        }}
                      >
                        {item.downloadUrl}
                      </Text>
                    </View>
                  ))
                )}
              </View>
                </>
              ) : null}
            </View>
          ) : null}
        </ScrollView>
      )}

      <Modal
        visible={Boolean(resetChatRoomTarget)}
        transparent
        animationType="fade"
        statusBarTranslucent
        onRequestClose={() => {
          if (!resettingRoomChat) setResetChatRoomTarget(null);
        }}
      >
        <View
          style={{
            flex: 1,
            backgroundColor: 'rgba(0,0,0,0.65)',
            alignItems: 'center',
            justifyContent: 'center',
            padding: 22,
          }}
        >
          <View
            style={{
              width: '100%',
              maxWidth: 360,
              backgroundColor: tokens.surface,
              borderRadius: 20,
              borderWidth: 1,
              borderColor: tokens.surfaceBorder,
              padding: 18,
              gap: 12,
            }}
          >
            <Text
              style={{
                fontFamily: fonts.displayBold,
                fontSize: 16,
                color: tokens.inkPrimary,
              }}
            >
              Reset Room Chat?
            </Text>
            <Text
              style={{
                fontFamily: fonts.bodyRegular,
                fontSize: 13,
                color: tokens.inkSecondary,
                lineHeight: 19,
              }}
            >
              Clear all messages in {resetChatRoomTarget?.roomName || 'this room'}?
            </Text>
            <View style={{ flexDirection: 'row', gap: 10, marginTop: 4 }}>
              <Pressable
                onPress={() => setResetChatRoomTarget(null)}
                disabled={resettingRoomChat}
                style={{
                  flex: 1,
                  height: 42,
                  borderRadius: 12,
                  backgroundColor: tokens.chipFill,
                  borderWidth: 1,
                  borderColor: tokens.chipBorder,
                  alignItems: 'center',
                  justifyContent: 'center',
                }}
              >
                <Text
                  style={{
                    fontFamily: fonts.bodyBold,
                    fontSize: 13,
                    color: tokens.inkPrimary,
                  }}
                >
                  Cancel
                </Text>
              </Pressable>
              <Pressable
                disabled={resettingRoomChat}
                onPress={async () => {
                  if (!resetChatRoomTarget || resettingRoomChat) return;
                  setResettingRoomChat(true);
                  setFeedback(null);
                  try {
                    const count = await resetRoomMessagesRemote(
                      resetChatRoomTarget.id
                    );
                    const ch = supabase.channel(
                      `room-chat-${resetChatRoomTarget.id}`
                    );
                    await ch
                      .send({
                        type: 'broadcast',
                        event: 'room_reset',
                        payload: { roomId: resetChatRoomTarget.id },
                      })
                      .catch(() => {});
                    void supabase.removeChannel(ch);
                    setFeedback({
                      type: 'ok',
                      text: `Reset conversation for ${resetChatRoomTarget.roomName}${
                        count > 0 ? ` (${count} messages removed)` : ''
                      }.`,
                    });
                    setResetChatRoomTarget(null);
                  } catch (err) {
                    setFeedback({
                      type: 'error',
                      text:
                        err instanceof Error
                          ? err.message
                          : 'Failed to reset room conversation.',
                    });
                  } finally {
                    setResettingRoomChat(false);
                  }
                }}
                style={{
                  flex: 1,
                  height: 42,
                  borderRadius: 12,
                  backgroundColor: tokens.status.urgent.text,
                  alignItems: 'center',
                  justifyContent: 'center',
                  opacity: resettingRoomChat ? 0.75 : 1,
                }}
              >
                <Text
                  style={{
                    fontFamily: fonts.bodyBold,
                    fontSize: 13,
                    color: '#FFFFFF',
                  }}
                >
                  {resettingRoomChat ? 'Resetting...' : 'Reset Chat'}
                </Text>
              </Pressable>
            </View>
          </View>
        </View>
      </Modal>
    </SafeAreaView>
  );
}
