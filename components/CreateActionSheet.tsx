import React, { useCallback, useEffect, useMemo, useRef, useState } from 'react';
import {
  ActivityIndicator,
  Platform,
  Pressable,
  Text,
  TextInput,
  View,
} from 'react-native';
import BottomSheet, {
  BottomSheetBackdrop,
  BottomSheetBackdropProps,
  BottomSheetScrollView,
} from '@gorhom/bottom-sheet';
import * as DocumentPicker from 'expo-document-picker';
import {
  CalendarPlus,
  Check,
  FileUp,
  Lock,
  Megaphone,
  Paperclip,
  Send,
  ShieldCheck,
  X,
} from 'lucide-react-native';
import { DueDateTimePicker } from '@/components/DueDateTimePicker';
import {
  ASSET_CATEGORIES,
  AssetCategory,
  DeadlineItem,
  FileType,
  SubjectName,
  inferFileTypeFromFile,
} from '@/constants/mockData';
import { PickedFilePayload, useApp } from '@/context/AppContext';
import { stagePickedDocuments } from '@/lib/filePicker';
import { fonts } from '@/theme/tokens';
import { triggerSelectionHaptic } from '@/utils/haptics';

const DEADLINE_TYPES: DeadlineItem['type'][] = ['Assignment', 'Lab', 'Quiz', 'Exam'];
function getDefaultDeadlineMs(): number {
  const next = new Date(Date.now() + 24 * 60 * 60 * 1000);
  next.setMinutes(0, 0, 0);
  return next.getTime();
}
const FILE_TYPES: FileType[] = ['PDF', 'ZIP', 'DOCX', 'PPT', 'VIDEO', 'IMAGE'];
const ASSET_CATEGORY_CHOICES = ASSET_CATEGORIES.filter(
  (c): c is AssetCategory => c !== 'All'
);

export function CreateActionSheet() {
  const {
    tokens,
    role,
    canPublish,
    isCreateSheetOpen,
    createTab,
    setCreateTab,
    closeCreateSheet,
    addDeadline,
    addAsset,
    addAssetsBatch,
    publishAdminPopup,
    classSubjects: subjects,
    syncStatus,
    session,
    showErrorPopup,
  } = useApp();

  const bottomSheetRef = useRef<BottomSheet>(null);
  const snapPoints = useMemo(() => ['86%'], []);

  // Deadline form state
  const [dlTitle, setDlTitle] = useState('');
  const [dlSubject, setDlSubject] = useState<SubjectName>(
    subjects[0]?.subject ?? 'General'
  );
  const [dlType, setDlType] = useState<DeadlineItem['type']>('Assignment');
  const [dlDueAt, setDlDueAt] = useState<number>(getDefaultDeadlineMs);
  const [dlSubmission, setDlSubmission] = useState('LMS Portal Upload');
  const [dlDesc, setDlDesc] = useState('');

  // Asset form state
  const [asTitle, setAsTitle] = useState('');
  const [asSubject, setAsSubject] = useState<SubjectName>(
    subjects[0]?.subject ?? 'General'
  );
  const [asCategory, setAsCategory] = useState<AssetCategory>('Lecture Notes');
  const [asFileType, setAsFileType] = useState<FileType>('PDF');
  const [asSize, setAsSize] = useState('3.2');
  const [asSummary, setAsSummary] = useState('');
  const [pickedFiles, setPickedFiles] = useState<PickedFilePayload[]>([]);

  // Announcement form state
  const [noticeTitle, setNoticeTitle] = useState('');
  const [noticeMessage, setNoticeMessage] = useState('');
  const [noticeSeverity, setNoticeSeverity] = useState<'info' | 'important' | 'urgent'>('info');

  const [submitting, setSubmitting] = useState(false);
  const [errorMsg, setErrorMsg] = useState('');

  useEffect(() => {
    if (isCreateSheetOpen) {
      setErrorMsg('');
      bottomSheetRef.current?.snapToIndex(0);
    } else {
      bottomSheetRef.current?.close();
    }
  }, [isCreateSheetOpen]);

  const handleSheetChange = useCallback(
    (index: number) => {
      if (index === -1 && isCreateSheetOpen) {
        closeCreateSheet();
      }
    },
    [closeCreateSheet, isCreateSheetOpen]
  );

  const renderBackdrop = useCallback(
    (props: BottomSheetBackdropProps) => (
      <BottomSheetBackdrop
        {...props}
        appearsOnIndex={0}
        disappearsOnIndex={-1}
        opacity={0.48}
        pressBehavior="close"
      />
    ),
    []
  );

  const effectiveDlSubject =
    dlSubject === 'General' || subjects.some((s) => s.subject === dlSubject)
      ? dlSubject
      : (subjects[0]?.subject ?? 'General');
  const effectiveAsSubject =
    asSubject === 'General' || subjects.some((s) => s.subject === asSubject)
      ? asSubject
      : (subjects[0]?.subject ?? 'General');

  const handlePickDocument = async () => {
    try {
      const result = await DocumentPicker.getDocumentAsync({
        type: '*/*',
        multiple: true,
        copyToCacheDirectory: true,
      });

      if (result.canceled || !result.assets || result.assets.length === 0) return;
      triggerSelectionHaptic();

      const nextFiles = await stagePickedDocuments(result.assets);
      const mergedFiles = [...pickedFiles, ...nextFiles];
      setPickedFiles(mergedFiles);

      const first = nextFiles[0];
      setAsFileType(inferFileTypeFromFile(first.name, first.mimeType));

      if (mergedFiles.length === 1 && !asTitle.trim()) {
        setAsTitle(first.name.replace(/\.[^/.]+$/, ''));
      }
      const totalBytes = mergedFiles.reduce((acc, f) => acc + (f.size ?? 0), 0);
      if (totalBytes > 0) {
        setAsSize(Math.max(0.1, totalBytes / (1024 * 1024)).toFixed(1));
      }
    } catch (err) {
      const msg =
        err instanceof Error && err.message
          ? err.message
          : 'Unable to open file picker on this device.';
      setErrorMsg(msg);
      showErrorPopup('File Picker Error', msg);
    }
  };

  const handleSubmitDeadline = async () => {
    if (!canPublish) {
      const msg = 'Only Admins or CR can post deadlines.';
      setErrorMsg(msg);
      showErrorPopup('Access Restricted', msg);
      return;
    }
    if (!dlTitle.trim()) {
      const msg = 'Please enter a deadline title.';
      setErrorMsg(msg);
      showErrorPopup('Missing Deadline Title', msg);
      return;
    }
    if (!Number.isFinite(dlDueAt) || dlDueAt <= Date.now()) {
      const msg = 'Please select a future date and time on the calendar.';
      setErrorMsg(msg);
      showErrorPopup('Invalid Due Date & Time', msg);
      return;
    }
    setSubmitting(true);
    setErrorMsg('');
    try {
      const res = await addDeadline({
        title: dlTitle,
        subject: effectiveDlSubject,
        type: dlType,
        dueAt: dlDueAt,
        description: dlDesc,
        submissionMode: dlSubmission,
      });
      if (res.error) {
        setErrorMsg(res.error);
        return;
      }
      setDlTitle('');
      setDlDesc('');
      setDlDueAt(getDefaultDeadlineMs());
      closeCreateSheet();
    } finally {
      setSubmitting(false);
    }
  };

  const handleSubmitAsset = async () => {
    if (!canPublish) {
      const msg = 'Only Admins or CR can upload course files.';
      setErrorMsg(msg);
      showErrorPopup('Access Restricted', msg);
      return;
    }
    if (pickedFiles.length === 0 && !asTitle.trim()) {
      const msg = 'Please enter a resource title or attach files.';
      setErrorMsg(msg);
      showErrorPopup('Missing Asset Title', msg);
      return;
    }
    setSubmitting(true);
    setErrorMsg('');
    try {
      if (pickedFiles.length > 1) {
        const batchInputs = pickedFiles.map((file) => {
          const cleanName = file.name.replace(/\.[^/.]+$/, '') || 'Untitled';
          const prefix = asTitle.trim();
          const finalTitle = prefix ? `${prefix} — ${cleanName}` : cleanName;
          return {
            title: finalTitle,
            subject: effectiveAsSubject,
            category: asCategory,
            fileType: inferFileTypeFromFile(file.name, file.mimeType),
            sizeLabel: file.size
              ? Math.max(0.1, file.size / (1024 * 1024)).toFixed(1)
              : asSize,
            summary: asSummary,
            pickedFile: file,
          };
        });
        const res = await addAssetsBatch(batchInputs);
        if (res.error) {
          setErrorMsg(res.error);
          return;
        }
      } else {
        const singleFile = pickedFiles[0];
        const fallbackTitle = singleFile
          ? singleFile.name.replace(/\.[^/.]+$/, '')
          : '';
        const res = await addAsset({
          title: asTitle.trim() || fallbackTitle,
          subject: effectiveAsSubject,
          category: asCategory,
          fileType: singleFile
            ? inferFileTypeFromFile(singleFile.name, singleFile.mimeType)
            : asFileType,
          sizeLabel: asSize,
          summary: asSummary,
          pickedFile: singleFile,
        });
        if (res.error) {
          setErrorMsg(res.error);
          return;
        }
      }
      setAsTitle('');
      setAsSummary('');
      setPickedFiles([]);
      closeCreateSheet();
    } finally {
      setSubmitting(false);
    }
  };

  const handleSubmitNotice = async () => {
    if (!canPublish) {
      const msg = 'Only Admins or CR can post announcements.';
      setErrorMsg(msg);
      showErrorPopup('Access Restricted', msg);
      return;
    }
    if (!noticeTitle.trim() || !noticeMessage.trim()) {
      const msg = 'Enter a title and message.';
      setErrorMsg(msg);
      return;
    }
    setSubmitting(true);
    setErrorMsg('');
    try {
      const res = await publishAdminPopup({
        title: noticeTitle.trim(),
        message: noticeMessage.trim(),
        severity: noticeSeverity,
      });
      if (res.error) {
        setErrorMsg(res.error);
        return;
      }
      setNoticeTitle('');
      setNoticeMessage('');
      setNoticeSeverity('info');
      closeCreateSheet();
    } finally {
      setSubmitting(false);
    }
  };

  const isAdmin = role === 'admin';
  const isCrFaculty = role === 'cr_faculty';

  if (!isCreateSheetOpen) {
    return null;
  }

  return (
    <BottomSheet
      ref={bottomSheetRef}
      index={0}
      snapPoints={snapPoints}
      enablePanDownToClose
      onChange={handleSheetChange}
      backdropComponent={renderBackdrop}
      backgroundStyle={{
        backgroundColor: tokens.surface,
        borderTopLeftRadius: 24,
        borderTopRightRadius: 24,
        borderWidth: 1,
        borderColor: tokens.surfaceBorder,
      }}
      handleIndicatorStyle={{
        backgroundColor: tokens.inkMuted,
        width: 40,
        height: 4,
      }}
      style={
        Platform.OS === 'web'
          ? {
              maxWidth: 430,
              alignSelf: 'center',
              width: '100%',
            }
          : {
              width: '100%',
            }
      }
    >
      <BottomSheetScrollView
        contentContainerStyle={{
          paddingHorizontal: 18,
          paddingTop: 6,
          paddingBottom: 36,
          gap: 14,
        }}
        keyboardShouldPersistTaps="handled"
        showsVerticalScrollIndicator={false}
      >
        {/* Header + Close */}
        <View
          style={{
            flexDirection: 'row',
            alignItems: 'center',
            justifyContent: 'space-between',
          }}
        >
          <View>
            <Text
              style={{
                fontFamily: fonts.displayBold,
                fontSize: 19,
                color: tokens.inkPrimary,
              }}
            >
              Quick Create
            </Text>
            <Text
              style={{
                fontFamily: fonts.bodyRegular,
                fontSize: 11,
                color: tokens.inkMuted,
              }}
            >
              {syncStatus === 'synced'
                ? 'Live sync active'
                : session
                ? 'Uploads directly to cloud storage'
                : 'Sign in required to publish updates'}
            </Text>
          </View>
          <Pressable
            onPress={closeCreateSheet}
            style={{
              width: 30,
              height: 30,
              borderRadius: 15,
              backgroundColor: tokens.chipFill,
              alignItems: 'center',
              justifyContent: 'center',
            }}
          >
            <X size={15} color={tokens.inkSecondary} />
          </Pressable>
        </View>

        {/* Top Segmented Control: Post Deadline vs Upload Asset */}
        {canPublish && (
          <View
            style={{
              flexDirection: 'row',
              backgroundColor: tokens.chipFill,
              borderRadius: 14,
              padding: 4,
              borderWidth: 1,
              borderColor: tokens.chipBorder,
            }}
          >
          <Pressable
            onPress={() => {
              triggerSelectionHaptic();
              setErrorMsg('');
              setCreateTab('deadline');
            }}
            style={{
              flex: 1,
              flexDirection: 'row',
              alignItems: 'center',
              justifyContent: 'center',
              gap: 6,
              paddingVertical: 9,
              borderRadius: 10,
              backgroundColor:
                createTab === 'deadline' ? tokens.surface : 'transparent',
              borderWidth: createTab === 'deadline' ? 1 : 0,
              borderColor: tokens.surfaceBorder,
            }}
          >
            <CalendarPlus
              size={15}
              color={createTab === 'deadline' ? tokens.accentText : tokens.inkMuted}
            />
            <Text
              style={{
                fontFamily: fonts.bodyBold,
                fontSize: 13,
                color:
                  createTab === 'deadline' ? tokens.inkPrimary : tokens.inkMuted,
              }}
            >
              Post Deadline
            </Text>
          </Pressable>

          <Pressable
            onPress={() => {
              triggerSelectionHaptic();
              setErrorMsg('');
              setCreateTab('asset');
            }}
            style={{
              flex: 1,
              flexDirection: 'row',
              alignItems: 'center',
              justifyContent: 'center',
              gap: 6,
              paddingVertical: 9,
              borderRadius: 10,
              backgroundColor:
                createTab === 'asset' ? tokens.surface : 'transparent',
              borderWidth: createTab === 'asset' ? 1 : 0,
              borderColor: tokens.surfaceBorder,
            }}
          >
            <FileUp
              size={15}
              color={createTab === 'asset' ? tokens.accentText : tokens.inkMuted}
            />
            <Text
              style={{
                fontFamily: fonts.bodyBold,
                fontSize: 13,
                color: createTab === 'asset' ? tokens.inkPrimary : tokens.inkMuted,
              }}
            >
              Upload Asset
            </Text>
          </Pressable>

          <Pressable
            onPress={() => {
              triggerSelectionHaptic();
              setErrorMsg('');
              setCreateTab('notice');
            }}
            style={{
              flex: 1,
              flexDirection: 'row',
              alignItems: 'center',
              justifyContent: 'center',
              gap: 6,
              paddingVertical: 9,
              borderRadius: 10,
              backgroundColor:
                createTab === 'notice' ? tokens.surface : 'transparent',
              borderWidth: createTab === 'notice' ? 1 : 0,
              borderColor: tokens.surfaceBorder,
            }}
          >
            <Megaphone
              size={15}
              color={createTab === 'notice' ? tokens.accentText : tokens.inkMuted}
            />
            <Text
              style={{
                fontFamily: fonts.bodyBold,
                fontSize: 13,
                color: createTab === 'notice' ? tokens.inkPrimary : tokens.inkMuted,
              }}
            >
              Notice
            </Text>
          </Pressable>
        </View>
        )}

        {/* Role Privilege Strip */}
        <View
          style={{
            flexDirection: 'row',
            alignItems: 'center',
            justifyContent: 'space-between',
            backgroundColor: canPublish
              ? tokens.accentSoft
              : tokens.status.urgent.bg,
            borderColor: canPublish
              ? tokens.accentBorder
              : tokens.status.urgent.border,
            borderWidth: 1,
            borderRadius: 12,
            paddingHorizontal: 12,
            paddingVertical: 9,
            gap: 8,
          }}
        >
          <View style={{ flexDirection: 'row', alignItems: 'center', gap: 7, flex: 1 }}>
            {canPublish ? (
              <ShieldCheck size={15} color={tokens.accentText} />
            ) : (
              <Lock size={14} color={tokens.status.urgent.text} />
            )}
            <Text
              style={{
                flex: 1,
                fontFamily: fonts.bodyMedium,
                fontSize: 11.5,
                color: canPublish ? tokens.accentText : tokens.status.urgent.text,
              }}
            >
              {isAdmin
                ? 'Admin Privileges Active — Publishes live to all devices'
                : isCrFaculty
                ? 'CR Privileges Active — Publishes live to class room'
                : 'Restricted — Only Admins or CR can post deadlines or upload files'}
            </Text>
          </View>
        </View>

        {!canPublish ? (
          <View
            style={{
              backgroundColor: tokens.chipFill,
              borderColor: tokens.surfaceBorder,
              borderWidth: 1,
              borderRadius: 14,
              padding: 16,
              alignItems: 'center',
              gap: 8,
            }}
          >
            <Lock size={22} color={tokens.status.urgent.text} />
            <Text
              style={{
                fontFamily: fonts.bodyBold,
                fontSize: 14,
                color: tokens.inkPrimary,
                textAlign: 'center',
              }}
            >
              Posting & File Uploads Restricted
            </Text>
            <Text
              style={{
                fontFamily: fonts.bodyRegular,
                fontSize: 12.5,
                color: tokens.inkMuted,
                textAlign: 'center',
                lineHeight: 21,
              }}
            >
              Student accounts have read-only access to deadlines and course files. Ask your Admin to grant CR access if you need to publish items.
            </Text>
          </View>
        ) : null}

        {errorMsg ? (
          <View
            style={{
              backgroundColor: tokens.status.urgent.bg,
              borderColor: tokens.status.urgent.border,
              borderWidth: 1,
              borderRadius: 10,
              paddingHorizontal: 12,
              paddingVertical: 8,
            }}
          >
            <Text
              style={{
                fontFamily: fonts.bodyMedium,
                fontSize: 12,
                color: tokens.status.urgent.text,
              }}
            >
              {errorMsg}
            </Text>
          </View>
        ) : null}

        {canPublish && (createTab === 'notice' ? (
          <View style={{ gap: 12 }}>
            <View style={{ gap: 6 }}>
              <Text
                style={{
                  fontFamily: fonts.bodyBold,
                  fontSize: 12,
                  color: tokens.inkSecondary,
                }}
              >
                Title
              </Text>
              <TextInput
                value={noticeTitle}
                onChangeText={setNoticeTitle}
                placeholder="Announcement title"
                placeholderTextColor={tokens.inkMuted}
                style={{
                  backgroundColor: tokens.inputFill,
                  borderRadius: 12,
                  borderWidth: 1,
                  borderColor: tokens.surfaceBorder,
                  paddingHorizontal: 12,
                  height: 44,
                  fontFamily: fonts.bodyRegular,
                  fontSize: 13.5,
                  color: tokens.inkPrimary,
                }}
              />
            </View>

            <View style={{ gap: 6 }}>
              <Text
                style={{
                  fontFamily: fonts.bodyBold,
                  fontSize: 12,
                  color: tokens.inkSecondary,
                }}
              >
                Message
              </Text>
              <TextInput
                value={noticeMessage}
                onChangeText={setNoticeMessage}
                placeholder="Write announcement"
                placeholderTextColor={tokens.inkMuted}
                multiline
                style={{
                  backgroundColor: tokens.inputFill,
                  borderRadius: 12,
                  borderWidth: 1,
                  borderColor: tokens.surfaceBorder,
                  paddingHorizontal: 12,
                  paddingVertical: 10,
                  minHeight: 92,
                  textAlignVertical: 'top',
                  fontFamily: fonts.bodyRegular,
                  fontSize: 13.5,
                  color: tokens.inkPrimary,
                }}
              />
            </View>

            <View style={{ flexDirection: 'row', gap: 8 }}>
              {(['info', 'important', 'urgent'] as const).map((sev) => {
                const active = noticeSeverity === sev;
                return (
                  <Pressable
                    key={sev}
                    onPress={() => {
                      triggerSelectionHaptic();
                      setNoticeSeverity(sev);
                    }}
                    style={{
                      flex: 1,
                      paddingVertical: 8,
                      borderRadius: 10,
                      alignItems: 'center',
                      backgroundColor: active ? tokens.accentSoft : tokens.chipFill,
                      borderWidth: 1,
                      borderColor: active ? tokens.accentBorder : tokens.chipBorder,
                    }}
                  >
                    <Text
                      style={{
                        fontFamily: active ? fonts.bodyBold : fonts.bodyMedium,
                        fontSize: 12,
                        color: active ? tokens.accentText : tokens.inkSecondary,
                        textTransform: 'capitalize',
                      }}
                    >
                      {sev}
                    </Text>
                  </Pressable>
                );
              })}
            </View>

            <Pressable
              onPress={handleSubmitNotice}
              disabled={submitting}
              style={({ pressed }) => ({
                marginTop: 4,
                height: 48,
                borderRadius: 14,
                backgroundColor: tokens.accent,
                flexDirection: 'row',
                alignItems: 'center',
                justifyContent: 'center',
                gap: 8,
                opacity: submitting || pressed ? 0.85 : 1,
              })}
            >
              {submitting ? (
                <ActivityIndicator color={tokens.accentInk} />
              ) : (
                <>
                  <Send size={16} color={tokens.accentInk} />
                  <Text
                    style={{
                      fontFamily: fonts.bodyBold,
                      fontSize: 14.5,
                      color: tokens.accentInk,
                    }}
                  >
                    Post Announcement
                  </Text>
                </>
              )}
            </Pressable>
          </View>
        ) : createTab === 'deadline' ? (
          <View style={{ gap: 12 }}>
            {/* Title */}
            <View style={{ gap: 6 }}>
              <Text
                style={{
                  fontFamily: fonts.bodyBold,
                  fontSize: 12,
                  color: tokens.inkSecondary,
                }}
              >
                Deadline Title
              </Text>
              <TextInput
                value={dlTitle}
                onChangeText={setDlTitle}
                placeholder="e.g., BGP Routing Simulation Report"
                placeholderTextColor={tokens.inkMuted}
                style={{
                  backgroundColor: tokens.inputFill,
                  borderRadius: 12,
                  borderWidth: 1,
                  borderColor: tokens.surfaceBorder,
                  paddingHorizontal: 12,
                  height: 44,
                  fontFamily: fonts.bodyRegular,
                  fontSize: 13.5,
                  color: tokens.inkPrimary,
                }}
              />
            </View>

            {/* Subject Pills */}
            <View style={{ gap: 6 }}>
              <Text
                style={{
                  fontFamily: fonts.bodyBold,
                  fontSize: 12,
                  color: tokens.inkSecondary,
                }}
              >
                Course
              </Text>
              <View style={{ flexDirection: 'row', flexWrap: 'wrap', gap: 7 }}>
                {[
                  { id: 'gen-scope', code: 'GEN', subject: 'General', shortLabel: 'General' },
                  ...subjects,
                ].map((course) => {
                  const active = effectiveDlSubject === course.subject;
                  return (
                    <Pressable
                      key={course.id || course.code}
                      onPress={() => {
                        triggerSelectionHaptic();
                        setDlSubject(course.subject);
                      }}
                      style={{
                        paddingHorizontal: 11,
                        paddingVertical: 7,
                        borderRadius: 999,
                        backgroundColor: active ? tokens.accent : tokens.chipFill,
                        borderWidth: 1,
                        borderColor: active ? tokens.accent : tokens.chipBorder,
                      }}
                    >
                      <Text
                        style={{
                          fontFamily: fonts.bodyMedium,
                          fontSize: 12,
                          color: active ? tokens.accentInk : tokens.inkPrimary,
                        }}
                      >
                        {course.code} • {course.shortLabel}
                      </Text>
                    </Pressable>
                  );
                })}
              </View>
            </View>

            {/* Task Type & Due Window */}
            <View style={{ gap: 6 }}>
              <Text
                style={{
                  fontFamily: fonts.bodyBold,
                  fontSize: 12,
                  color: tokens.inkSecondary,
                }}
              >
                Category & Due Window
              </Text>
              <View style={{ flexDirection: 'row', flexWrap: 'wrap', gap: 7 }}>
                {DEADLINE_TYPES.map((t) => {
                  const active = dlType === t;
                  return (
                    <Pressable
                      key={t}
                      onPress={() => {
                        triggerSelectionHaptic();
                        setDlType(t);
                      }}
                      style={{
                        paddingHorizontal: 11,
                        paddingVertical: 6,
                        borderRadius: 10,
                        backgroundColor: active ? tokens.accentSoft : tokens.chipFill,
                        borderWidth: 1,
                        borderColor: active ? tokens.accentBorder : tokens.chipBorder,
                      }}
                    >
                      <Text
                        style={{
                          fontFamily: fonts.bodyBold,
                          fontSize: 12,
                          color: active ? tokens.accentText : tokens.inkSecondary,
                        }}
                      >
                        {t}
                      </Text>
                    </Pressable>
                  );
                })}
              </View>

              <DueDateTimePicker
                valueMs={dlDueAt}
                onChangeMs={setDlDueAt}
                label="Due Date & Time (Calendar)"
              />
            </View>

            {/* Submission Mode */}
            <View style={{ gap: 6 }}>
              <Text
                style={{
                  fontFamily: fonts.bodyBold,
                  fontSize: 12,
                  color: tokens.inkSecondary,
                }}
              >
                Submission Channel
              </Text>
              <TextInput
                value={dlSubmission}
                onChangeText={setDlSubmission}
                placeholder="e.g., Canvas PDF Upload"
                placeholderTextColor={tokens.inkMuted}
                style={{
                  backgroundColor: tokens.inputFill,
                  borderRadius: 12,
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

            {/* Submit Button */}
            <Pressable
              onPress={handleSubmitDeadline}
              disabled={submitting}
              style={({ pressed }) => ({
                marginTop: 4,
                height: 48,
                borderRadius: 14,
                backgroundColor: tokens.accent,
                flexDirection: 'row',
                alignItems: 'center',
                justifyContent: 'center',
                gap: 8,
                opacity: submitting || pressed ? 0.85 : 1,
              })}
            >
              {submitting ? (
                <ActivityIndicator color={tokens.accentInk} />
              ) : (
                <>
                  <Check size={17} color={tokens.accentInk} strokeWidth={2.4} />
                  <Text
                    style={{
                      fontFamily: fonts.bodyBold,
                      fontSize: 14.5,
                      color: tokens.accentInk,
                    }}
                  >
                    Publish Deadline
                  </Text>
                </>
              )}
            </Pressable>
          </View>
        ) : (
          <View style={{ gap: 12 }}>
            {/* Device Multi-File Picker */}
            <Pressable
              onPress={handlePickDocument}
              style={({ pressed }) => ({
                flexDirection: 'row',
                alignItems: 'center',
                justifyContent: 'space-between',
                backgroundColor:
                  pickedFiles.length > 0
                    ? tokens.status.completed.bg
                    : tokens.chipFill,
                borderRadius: 12,
                borderWidth: 1,
                borderColor:
                  pickedFiles.length > 0
                    ? tokens.status.completed.border
                    : tokens.surfaceBorder,
                paddingHorizontal: 12,
                paddingVertical: 11,
                opacity: pressed ? 0.85 : 1,
              })}
            >
              <View style={{ flexDirection: 'row', alignItems: 'center', gap: 8, flex: 1 }}>
                <Paperclip
                  size={15}
                  color={
                    pickedFiles.length > 0
                      ? tokens.status.completed.text
                      : tokens.accentText
                  }
                />
                <Text
                  numberOfLines={1}
                  style={{
                    flex: 1,
                    fontFamily: fonts.bodyBold,
                    fontSize: 12.5,
                    color:
                      pickedFiles.length > 0
                        ? tokens.status.completed.text
                        : tokens.inkPrimary,
                  }}
                >
                  {pickedFiles.length > 1
                    ? `${pickedFiles.length} files attached (+ add more)`
                    : pickedFiles.length === 1
                      ? `${pickedFiles[0].name} (+ add more)`
                      : 'Attach Files (Optional)'}
                </Text>
              </View>
              {pickedFiles.length > 0 && (
                <Pressable
                  onPress={(e) => {
                    e.stopPropagation?.();
                    setPickedFiles([]);
                  }}
                  hitSlop={8}
                >
                  <X size={14} color={tokens.status.completed.text} />
                </Pressable>
              )}
            </Pressable>

            {pickedFiles.length > 1 ? (
              <View style={{ flexDirection: 'row', flexWrap: 'wrap', gap: 6 }}>
                {pickedFiles.map((f, idx) => (
                  <View
                    key={`${f.uri}-${idx}`}
                    style={{
                      flexDirection: 'row',
                      alignItems: 'center',
                      gap: 6,
                      backgroundColor: tokens.chipFill,
                      borderColor: tokens.chipBorder,
                      borderWidth: 1,
                      borderRadius: 8,
                      paddingHorizontal: 8,
                      paddingVertical: 4,
                      maxWidth: '100%',
                    }}
                  >
                    <Text
                      numberOfLines={1}
                      style={{
                        fontFamily: fonts.bodyMedium,
                        fontSize: 11,
                        color: tokens.inkPrimary,
                        maxWidth: 180,
                      }}
                    >
                      {f.name}
                    </Text>
                    <Pressable
                      onPress={() =>
                        setPickedFiles((prev) => prev.filter((_, i) => i !== idx))
                      }
                      hitSlop={6}
                    >
                      <X size={12} color={tokens.inkMuted} />
                    </Pressable>
                  </View>
                ))}
              </View>
            ) : null}

            {/* Asset Title */}
            <View style={{ gap: 6 }}>
              <Text
                style={{
                  fontFamily: fonts.bodyBold,
                  fontSize: 12,
                  color: tokens.inkSecondary,
                }}
              >
                Resource Title
              </Text>
              <TextInput
                value={asTitle}
                onChangeText={setAsTitle}
                placeholder="Title"
                placeholderTextColor={tokens.inkMuted}
                style={{
                  backgroundColor: tokens.inputFill,
                  borderRadius: 12,
                  borderWidth: 1,
                  borderColor: tokens.surfaceBorder,
                  paddingHorizontal: 12,
                  height: 44,
                  fontFamily: fonts.bodyRegular,
                  fontSize: 13.5,
                  color: tokens.inkPrimary,
                }}
              />
            </View>

            {/* Course */}
            <View style={{ gap: 6 }}>
              <Text
                style={{
                  fontFamily: fonts.bodyBold,
                  fontSize: 12,
                  color: tokens.inkSecondary,
                }}
              >
                Course Folder
              </Text>
              <View style={{ flexDirection: 'row', flexWrap: 'wrap', gap: 7 }}>
                {[
                  { id: 'gen-scope', code: 'GEN', subject: 'General', shortLabel: 'General' },
                  ...subjects,
                ].map((course) => {
                  const active = effectiveAsSubject === course.subject;
                  return (
                    <Pressable
                      key={course.id || course.code}
                      onPress={() => {
                        triggerSelectionHaptic();
                        setAsSubject(course.subject);
                      }}
                      style={{
                        paddingHorizontal: 11,
                        paddingVertical: 7,
                        borderRadius: 999,
                        backgroundColor: active ? tokens.accent : tokens.chipFill,
                        borderWidth: 1,
                        borderColor: active ? tokens.accent : tokens.chipBorder,
                      }}
                    >
                      <Text
                        style={{
                          fontFamily: fonts.bodyMedium,
                          fontSize: 12,
                          color: active ? tokens.accentInk : tokens.inkPrimary,
                        }}
                      >
                        {course.code} • {course.shortLabel}
                      </Text>
                    </Pressable>
                  );
                })}
              </View>
            </View>

            {/* Category */}
            <View style={{ gap: 6 }}>
              <Text
                style={{
                  fontFamily: fonts.bodyBold,
                  fontSize: 12,
                  color: tokens.inkSecondary,
                }}
              >
                Asset Category
              </Text>
              <View style={{ flexDirection: 'row', flexWrap: 'wrap', gap: 7 }}>
                {ASSET_CATEGORY_CHOICES.map((cat) => {
                  const active = asCategory === cat;
                  return (
                    <Pressable
                      key={cat}
                      onPress={() => {
                        triggerSelectionHaptic();
                        setAsCategory(cat);
                      }}
                      style={{
                        paddingHorizontal: 11,
                        paddingVertical: 6,
                        borderRadius: 10,
                        backgroundColor: active ? tokens.accentSoft : tokens.chipFill,
                        borderWidth: 1,
                        borderColor: active ? tokens.accentBorder : tokens.chipBorder,
                      }}
                    >
                      <Text
                        style={{
                          fontFamily: fonts.bodyBold,
                          fontSize: 12,
                          color: active ? tokens.accentText : tokens.inkSecondary,
                        }}
                      >
                        {cat}
                      </Text>
                    </Pressable>
                  );
                })}
              </View>
            </View>

            {/* File Format & Size */}
            <View style={{ flexDirection: 'row', gap: 10 }}>
              <View style={{ flex: 1, gap: 6 }}>
                <Text
                  style={{
                    fontFamily: fonts.bodyBold,
                    fontSize: 12,
                    color: tokens.inkSecondary,
                  }}
                >
                  File Type
                </Text>
                <View style={{ flexDirection: 'row', flexWrap: 'wrap', gap: 6 }}>
                  {FILE_TYPES.map((ft) => {
                    const active = asFileType === ft;
                    return (
                      <Pressable
                        key={ft}
                        onPress={() => {
                          triggerSelectionHaptic();
                          setAsFileType(ft);
                        }}
                        style={{
                          paddingHorizontal: 10,
                          paddingVertical: 8,
                          borderRadius: 10,
                          backgroundColor: active ? tokens.heroBg : tokens.chipFill,
                          borderWidth: 1,
                          borderColor: active ? tokens.heroBg : tokens.chipBorder,
                        }}
                      >
                        <Text
                          style={{
                            fontFamily: fonts.displaySemiBold,
                            fontSize: 11.5,
                            color: active ? tokens.heroText : tokens.inkPrimary,
                          }}
                        >
                          {ft}
                        </Text>
                      </Pressable>
                    );
                  })}
                </View>
              </View>

              <View style={{ width: 96, gap: 6 }}>
                <Text
                  style={{
                    fontFamily: fonts.bodyBold,
                    fontSize: 12,
                    color: tokens.inkSecondary,
                  }}
                >
                  Size (MB)
                </Text>
                <TextInput
                  value={asSize}
                  onChangeText={setAsSize}
                  keyboardType="decimal-pad"
                  placeholder="3.2"
                  placeholderTextColor={tokens.inkMuted}
                  style={{
                    backgroundColor: tokens.inputFill,
                    borderRadius: 10,
                    borderWidth: 1,
                    borderColor: tokens.surfaceBorder,
                    paddingHorizontal: 10,
                    height: 38,
                    fontFamily: fonts.displayMedium,
                    fontSize: 13,
                    color: tokens.inkPrimary,
                  }}
                />
              </View>
            </View>

            {/* Summary */}
            <View style={{ gap: 6 }}>
              <Text
                style={{
                  fontFamily: fonts.bodyBold,
                  fontSize: 12,
                  color: tokens.inkSecondary,
                }}
              >
                Summary Note (Optional)
              </Text>
              <TextInput
                value={asSummary}
                onChangeText={setAsSummary}
                placeholder="Summary (optional)"
                placeholderTextColor={tokens.inkMuted}
                style={{
                  backgroundColor: tokens.inputFill,
                  borderRadius: 12,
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

            {/* Submit Button */}
            <Pressable
              onPress={handleSubmitAsset}
              disabled={submitting}
              style={({ pressed }) => ({
                marginTop: 4,
                height: 48,
                borderRadius: 14,
                backgroundColor: tokens.accent,
                flexDirection: 'row',
                alignItems: 'center',
                justifyContent: 'center',
                gap: 8,
                opacity: submitting || pressed ? 0.85 : 1,
              })}
            >
              {submitting ? (
                <ActivityIndicator color={tokens.accentInk} />
              ) : (
                <>
                  <FileUp size={17} color={tokens.accentInk} strokeWidth={2.3} />
                  <Text
                    style={{
                      fontFamily: fonts.bodyBold,
                      fontSize: 14.5,
                      color: tokens.accentInk,
                    }}
                  >
                    Upload
                  </Text>
                </>
              )}
            </Pressable>
          </View>
        ))}
      </BottomSheetScrollView>
    </BottomSheet>
  );
}
