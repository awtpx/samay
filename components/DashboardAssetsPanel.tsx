import React, { useEffect, useMemo, useState } from 'react';
import {
  ActivityIndicator,
  Pressable,
  ScrollView,
  Text,
  TextInput,
  View,
} from 'react-native';
import * as DocumentPicker from 'expo-document-picker';
import {
  Eye,
  FileUp,
  FolderOpen,
  Paperclip,
  Pencil,
  Trash2,
  X,
} from 'lucide-react-native';
import {
  AssetCategory,
  AssetItem,
  FileType,
  inferFileTypeFromFile,
} from '@/constants/mockData';
import { PickedFilePayload, useApp } from '@/context/AppContext';
import { stagePickedDocuments } from '@/lib/filePicker';
import { fonts } from '@/theme/tokens';
import { triggerSelectionHaptic } from '@/utils/haptics';

const ASSET_CATEGORIES: AssetCategory[] = [
  'Lecture Notes',
  'Lab Manuals',
  'PYQs',
  'Assignments',
];
const FILE_TYPES: FileType[] = ['PDF', 'ZIP', 'DOCX', 'PPT', 'VIDEO', 'IMAGE'];

interface DashboardAssetsPanelProps {
  isAdmin: boolean;
  isDesktop: boolean;
  onFeedback: (fb: { type: 'error' | 'ok'; text: string } | null) => void;
}

export function DashboardAssetsPanel({
  isAdmin,
  isDesktop,
  onFeedback,
}: DashboardAssetsPanelProps) {
  const {
    tokens,
    rooms,
    subjects,
    classSubjects,
    assets,
    profile,
    addAsset,
    addAssetsBatch,
    updateAsset,
    deleteAsset,
    openPreviewAsset,
    showErrorPopup,
  } = useApp();

  const [editingId, setEditingId] = useState<string | null>(null);
  const [targetRoomId, setTargetRoomId] = useState<string>(
    isAdmin ? rooms[0]?.id ?? 'ALL' : profile.roomId ?? 'ALL'
  );
  const [title, setTitle] = useState('');
  const [selectedSubject, setSelectedSubject] = useState<string>('General');
  const [category, setCategory] = useState<AssetCategory>('Lecture Notes');
  const [fileType, setFileType] = useState<FileType>('PDF');
  const [sizeText, setSizeText] = useState('2.4');
  const [summary, setSummary] = useState('');
  const [pickedFiles, setPickedFiles] = useState<PickedFilePayload[]>([]);
  const [submitting, setSubmitting] = useState(false);

  const [scopeFilter, setScopeFilter] = useState<string>('All');

  useEffect(() => {
    if (!isAdmin && profile.roomId) {
      setTargetRoomId(profile.roomId);
    }
  }, [isAdmin, profile.roomId]);

  const availableSubjects = useMemo(() => {
    if (!isAdmin) return classSubjects;
    if (targetRoomId === 'ALL') return subjects;
    return subjects.filter((s) => !s.roomId || s.roomId === targetRoomId);
  }, [classSubjects, isAdmin, subjects, targetRoomId]);

  const scopeSubjectOptions = useMemo(() => {
    const seen = new Set<string>();
    const list: { key: string; label: string; value: string }[] = [
      { key: 'scope-general', label: 'GEN • General', value: 'General' },
    ];
    for (const s of availableSubjects) {
      const k = s.subject.trim().toLowerCase();
      if (!seen.has(k)) {
        seen.add(k);
        list.push({
          key: s.id || `${s.roomId ?? 'r'}-${s.code}`,
          label: `${s.code} • ${s.shortLabel}`,
          value: s.subject,
        });
      }
    }
    return list;
  }, [availableSubjects]);

  useEffect(() => {
    if (
      selectedSubject !== 'General' &&
      !scopeSubjectOptions.some((o) => o.value === selectedSubject)
    ) {
      setSelectedSubject('General');
    }
  }, [scopeSubjectOptions, selectedSubject]);

  const filterOptions = useMemo(() => {
    const base = ['All', 'General'];
    const pool = isAdmin ? subjects : classSubjects;
    for (const s of pool) {
      if (!base.includes(s.subject)) base.push(s.subject);
    }
    return base;
  }, [classSubjects, isAdmin, subjects]);

  const filteredAssets = useMemo(() => {
    return assets.filter((a) => {
      if (isAdmin && targetRoomId !== 'ALL') {
        if (a.roomId && a.roomId !== targetRoomId) return false;
      }
      if (scopeFilter === 'All') return true;
      return a.subject === scopeFilter;
    });
  }, [assets, isAdmin, scopeFilter, targetRoomId]);

  const resetForm = () => {
    setEditingId(null);
    setTitle('');
    setSelectedSubject('General');
    setCategory('Lecture Notes');
    setFileType('PDF');
    setSizeText('2.4');
    setSummary('');
    setPickedFiles([]);
  };

  const startEdit = (item: AssetItem) => {
    triggerSelectionHaptic();
    onFeedback(null);
    setEditingId(item.id);
    if (isAdmin) {
      setTargetRoomId(item.roomId ?? 'ALL');
    }
    setTitle(item.title);
    setSelectedSubject(item.subject || 'General');
    setCategory(item.category);
    setFileType(item.fileType);
    setSizeText(String(item.sizeMb || 1.0));
    setSummary(item.summary || '');
    setPickedFiles([]);
  };

  const handlePickFile = async () => {
    try {
      const result = await DocumentPicker.getDocumentAsync({
        type: '*/*',
        multiple: !editingId,
        copyToCacheDirectory: true,
      });

      if (result.canceled || !result.assets || result.assets.length === 0) return;
      const nextFiles = await stagePickedDocuments(result.assets);
      const mergedFiles = editingId
        ? nextFiles.slice(0, 1)
        : [...pickedFiles, ...nextFiles];
      const first = nextFiles[0];
      setFileType(inferFileTypeFromFile(first.name, first.mimeType));
      if (mergedFiles.length === 1 && !title.trim()) {
        setTitle(first.name.replace(/\.[^/.]+$/, ''));
      }
      const totalBytes = mergedFiles.reduce((acc, f) => acc + (f.size ?? 0), 0);
      if (totalBytes > 0) {
        setSizeText(Math.max(0.1, totalBytes / (1024 * 1024)).toFixed(1));
      }
      setPickedFiles(mergedFiles);
    } catch (err) {
      const msg =
        err instanceof Error && err.message
          ? err.message
          : 'Unable to open file picker on this device.';
      onFeedback({ type: 'error', text: msg });
      showErrorPopup('File Picker Error', msg);
    }
  };

  const handleSubmit = async () => {
    onFeedback(null);
    if (pickedFiles.length === 0 && !title.trim()) {
      const msg = 'Please enter a resource title or attach files.';
      onFeedback({ type: 'error', text: msg });
      showErrorPopup('Missing File Title', msg);
      return;
    }

    setSubmitting(true);
    try {
      if (!editingId && pickedFiles.length > 1) {
        const prefix = title.trim();
        const batchInputs = pickedFiles.map((file) => {
          const base = file.name.replace(/\.[^/.]+$/, '') || 'Untitled';
          return {
            title: prefix ? `${prefix} — ${base}` : base,
            subject: selectedSubject || 'General',
            category,
            fileType: inferFileTypeFromFile(file.name, file.mimeType),
            sizeLabel: file.size
              ? Math.max(0.1, file.size / (1024 * 1024)).toFixed(1)
              : sizeText.trim() || '1.0',
            summary: summary.trim(),
            pickedFile: file,
            ...(isAdmin
              ? { roomId: targetRoomId === 'ALL' ? null : targetRoomId }
              : {}),
          };
        });
        const res = await addAssetsBatch(batchInputs);
        if (res.error) {
          onFeedback({ type: 'error', text: res.error });
          return;
        }
        onFeedback({
          type: 'ok',
          text: `Uploaded ${res.count} files (${selectedSubject}).`,
        });
        resetForm();
        return;
      }

      const singleFile = pickedFiles[0];
      const fallbackTitle = singleFile
        ? singleFile.name.replace(/\.[^/.]+$/, '')
        : '';
      const resolvedTitle = title.trim() || fallbackTitle;
      const payload = {
        title: resolvedTitle,
        subject: selectedSubject || 'General',
        category,
        fileType: singleFile
          ? inferFileTypeFromFile(singleFile.name, singleFile.mimeType)
          : fileType,
        sizeLabel: sizeText.trim() || '1.0',
        summary: summary.trim(),
        pickedFile: singleFile,
        ...(isAdmin
          ? { roomId: targetRoomId === 'ALL' ? null : targetRoomId }
          : {}),
      };

      const res = editingId
        ? await updateAsset(editingId, payload)
        : await addAsset(payload);

      if (res.error) {
        onFeedback({ type: 'error', text: res.error });
        return;
      }

      onFeedback({
        type: 'ok',
        text: editingId
          ? `Updated file "${resolvedTitle}" (${selectedSubject}).`
          : `Uploaded "${resolvedTitle}" (${selectedSubject}).`,
      });
      resetForm();
    } finally {
      setSubmitting(false);
    }
  };

  const handleDelete = async (item: AssetItem) => {
    onFeedback(null);
    const res = await deleteAsset(item.id);
    if (res.error) {
      onFeedback({ type: 'error', text: res.error });
    } else {
      if (editingId === item.id) resetForm();
      onFeedback({ type: 'ok', text: `Deleted asset "${item.title}".` });
    }
  };

  const formCard = (
    <View
      style={{
        backgroundColor: tokens.surface,
        borderRadius: 18,
        borderWidth: 1,
        borderColor: editingId ? tokens.accent : tokens.surfaceBorder,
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
          <FileUp size={16} color={tokens.accent} />
          <Text
            style={{
              fontFamily: fonts.bodyBold,
              fontSize: 15,
              color: tokens.inkPrimary,
            }}
          >
            {editingId ? 'Update File / Asset' : 'Upload File / Asset'}
          </Text>
        </View>
        {editingId ? (
          <Pressable
            onPress={resetForm}
            style={{
              flexDirection: 'row',
              alignItems: 'center',
              gap: 4,
              paddingHorizontal: 9,
              paddingVertical: 5,
              borderRadius: 999,
              backgroundColor: tokens.chipFill,
              borderWidth: 1,
              borderColor: tokens.chipBorder,
            }}
          >
            <X size={12} color={tokens.inkSecondary} />
            <Text
              style={{
                fontFamily: fonts.bodyBold,
                fontSize: 11,
                color: tokens.inkSecondary,
              }}
            >
              Cancel Edit
            </Text>
          </Pressable>
        ) : null}
      </View>

      {/* Admin Room Selector */}
      {isAdmin && (
        <View style={{ gap: 6 }}>
          <Text
            style={{
              fontFamily: fonts.bodyBold,
              fontSize: 11.5,
              color: tokens.inkSecondary,
            }}
          >
            Target Class Room
          </Text>
          <ScrollView
            horizontal
            showsHorizontalScrollIndicator={false}
            contentContainerStyle={{ gap: 7 }}
          >
            {[
              { id: 'ALL', label: 'General (All Rooms)' },
              ...rooms.map((r) => ({
                id: r.id,
                label: `${r.secretCode} • ${r.roomName}`,
              })),
            ].map((opt) => {
              const active = targetRoomId === opt.id;
              return (
                <Pressable
                  key={opt.id}
                  onPress={() => {
                    triggerSelectionHaptic();
                    setTargetRoomId(opt.id);
                  }}
                  style={{
                    paddingHorizontal: 11,
                    paddingVertical: 6,
                    borderRadius: 999,
                    backgroundColor: active ? tokens.accentSoft : tokens.chipFill,
                    borderWidth: 1,
                    borderColor: active ? tokens.accent : tokens.chipBorder,
                  }}
                >
                  <Text
                    style={{
                      fontFamily: active ? fonts.bodyBold : fonts.bodyMedium,
                      fontSize: 11.5,
                      color: active ? tokens.accent : tokens.inkSecondary,
                    }}
                  >
                    {opt.label}
                  </Text>
                </Pressable>
              );
            })}
          </ScrollView>
        </View>
      )}

      {/* Device Multi-File Picker */}
      <Pressable
        onPress={handlePickFile}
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
                : tokens.accent
            }
          />
          <Text
            numberOfLines={1}
            style={{
              flex: 1,
              fontFamily: fonts.bodyMedium,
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
                ? `${pickedFiles[0].name} (${sizeText} MB)`
                : editingId
                  ? 'Replace File (Optional)'
                  : 'Attach Files (Optional)'}
          </Text>
        </View>
        {pickedFiles.length > 0 ? (
          <Pressable
            onPress={(e) => {
              e.stopPropagation?.();
              setPickedFiles([]);
            }}
            hitSlop={8}
          >
            <X size={14} color={tokens.status.completed.text} />
          </Pressable>
        ) : null}
      </Pressable>

      {pickedFiles.length > 1 ? (
        <View style={{ flexDirection: 'row', flexWrap: 'wrap', gap: 6 }}>
          {pickedFiles.map((f, idx) => (
            <View
              key={`${f.uri}-${idx}`}
              style={{
                flexDirection: 'row',
                alignItems: 'center',
                gap: 5,
                backgroundColor: tokens.chipFill,
                borderColor: tokens.chipBorder,
                borderWidth: 1,
                borderRadius: 8,
                paddingHorizontal: 8,
                paddingVertical: 4,
              }}
            >
              <Text
                numberOfLines={1}
                style={{
                  fontFamily: fonts.bodyMedium,
                  fontSize: 11,
                  color: tokens.inkPrimary,
                  maxWidth: 170,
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

      {/* Title */}
      <TextInput
        value={title}
        onChangeText={setTitle}
        placeholder="Resource / File Title"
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

      {/* Per Subject OR General */}
      <View style={{ gap: 6 }}>
        <Text
          style={{
            fontFamily: fonts.bodyBold,
            fontSize: 11.5,
            color: tokens.inkSecondary,
          }}
        >
          Subject Folder / General
        </Text>
        <View style={{ flexDirection: 'row', flexWrap: 'wrap', gap: 7 }}>
          {scopeSubjectOptions.map((opt) => {
            const active = selectedSubject === opt.value;
            return (
              <Pressable
                key={opt.key}
                onPress={() => {
                  triggerSelectionHaptic();
                  setSelectedSubject(opt.value);
                }}
                style={{
                  paddingHorizontal: 10,
                  paddingVertical: 6,
                  borderRadius: 999,
                  backgroundColor: active ? tokens.accent : tokens.chipFill,
                  borderWidth: 1,
                  borderColor: active ? tokens.accent : tokens.chipBorder,
                }}
              >
                <Text
                  style={{
                    fontFamily: fonts.bodyMedium,
                    fontSize: 11.5,
                    color: active ? tokens.accentInk : tokens.inkPrimary,
                  }}
                >
                  {opt.label}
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
            fontSize: 11.5,
            color: tokens.inkSecondary,
          }}
        >
          Category
        </Text>
        <View style={{ flexDirection: 'row', flexWrap: 'wrap', gap: 7 }}>
          {ASSET_CATEGORIES.map((cat) => {
            const active = category === cat;
            return (
              <Pressable
                key={cat}
                onPress={() => {
                  triggerSelectionHaptic();
                  setCategory(cat);
                }}
                style={{
                  paddingHorizontal: 10,
                  paddingVertical: 6,
                  borderRadius: 10,
                  backgroundColor: active ? tokens.accentSoft : tokens.chipFill,
                  borderWidth: 1,
                  borderColor: active ? tokens.accent : tokens.chipBorder,
                }}
              >
                <Text
                  style={{
                    fontFamily: active ? fonts.bodyBold : fonts.bodyMedium,
                    fontSize: 11.5,
                    color: active ? tokens.accent : tokens.inkSecondary,
                  }}
                >
                  {cat}
                </Text>
              </Pressable>
            );
          })}
        </View>
      </View>

      {/* Format + Size Row */}
      <View style={{ flexDirection: 'row', alignItems: 'flex-start', gap: 8 }}>
        <View style={{ flex: 1, flexDirection: 'row', flexWrap: 'wrap', gap: 6 }}>
          {FILE_TYPES.map((ft) => {
            const active = fileType === ft;
            return (
              <Pressable
                key={ft}
                onPress={() => {
                  triggerSelectionHaptic();
                  setFileType(ft);
                }}
                style={{
                  paddingHorizontal: 10,
                  paddingVertical: 7,
                  borderRadius: 10,
                  alignItems: 'center',
                  backgroundColor: active ? tokens.accentSoft : tokens.chipFill,
                  borderWidth: 1,
                  borderColor: active ? tokens.accent : tokens.chipBorder,
                }}
              >
                <Text
                  style={{
                    fontFamily: fonts.displayBold,
                    fontSize: 11.5,
                    color: active ? tokens.accent : tokens.inkSecondary,
                  }}
                >
                  {ft}
                </Text>
              </Pressable>
            );
          })}
        </View>
        <TextInput
          value={sizeText}
          onChangeText={setSizeText}
          keyboardType="decimal-pad"
          placeholder="MB"
          placeholderTextColor={tokens.inkMuted}
          style={{
            width: 72,
            backgroundColor: tokens.inputFill,
            borderRadius: 10,
            borderWidth: 1,
            borderColor: tokens.surfaceBorder,
            paddingHorizontal: 10,
            height: 36,
            fontFamily: fonts.displayMedium,
            fontSize: 12.5,
            color: tokens.inkPrimary,
          }}
        />
      </View>

      <TextInput
        value={summary}
        onChangeText={setSummary}
        placeholder="Summary (optional)"
        placeholderTextColor={tokens.inkMuted}
        multiline
        style={{
          backgroundColor: tokens.inputFill,
          borderRadius: 12,
          borderWidth: 1,
          borderColor: tokens.surfaceBorder,
          paddingHorizontal: 12,
          paddingVertical: 10,
          minHeight: 60,
          fontFamily: fonts.bodyRegular,
          fontSize: 13,
          color: tokens.inkPrimary,
          textAlignVertical: 'top',
        }}
      />

      <Pressable
        onPress={handleSubmit}
        disabled={submitting}
        style={({ pressed }) => ({
          height: 44,
          borderRadius: 12,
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
            <FileUp size={16} color={tokens.accentInk} strokeWidth={2.3} />
            <Text
              style={{
                fontFamily: fonts.bodyBold,
                fontSize: 13.5,
                color: tokens.accentInk,
              }}
            >
              {editingId ? 'Save Changes' : 'Upload'}
            </Text>
          </>
        )}
      </Pressable>
    </View>
  );

  const listCard = (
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
        <FolderOpen size={16} color={tokens.accent} />
        <Text
          style={{
            fontFamily: fonts.bodyBold,
            fontSize: 15,
            color: tokens.inkPrimary,
          }}
        >
          Uploaded Files & Assets ({filteredAssets.length})
        </Text>
      </View>

      <ScrollView
        horizontal
        showsHorizontalScrollIndicator={false}
        contentContainerStyle={{ gap: 6 }}
      >
        {filterOptions.map((opt) => {
          const active = scopeFilter === opt;
          return (
            <Pressable
              key={opt}
              onPress={() => {
                triggerSelectionHaptic();
                setScopeFilter(opt);
              }}
              style={{
                paddingHorizontal: 10,
                paddingVertical: 5,
                borderRadius: 999,
                backgroundColor: active ? tokens.accentSoft : tokens.chipFill,
                borderWidth: 1,
                borderColor: active ? tokens.accent : tokens.chipBorder,
              }}
            >
              <Text
                style={{
                  fontFamily: active ? fonts.bodyBold : fonts.bodyMedium,
                  fontSize: 11.5,
                  color: active ? tokens.accent : tokens.inkSecondary,
                }}
              >
                {opt}
              </Text>
            </Pressable>
          );
        })}
      </ScrollView>

      {filteredAssets.length === 0 ? (
        <Text
          style={{
            fontFamily: fonts.bodyRegular,
            fontSize: 12.5,
            color: tokens.inkMuted,
          }}
        >
          No uploaded files for this filter yet.
        </Text>
      ) : (
        filteredAssets.map((item) => {
          const roomObj = rooms.find((r) => r.id === item.roomId);
          const isEditingThis = editingId === item.id;
          return (
            <View
              key={item.id}
              style={{
                paddingTop: 10,
                borderTopWidth: 1,
                borderTopColor: tokens.divider,
                flexDirection: 'row',
                alignItems: 'flex-start',
                justifyContent: 'space-between',
                gap: 10,
              }}
            >
              <View style={{ flex: 1, gap: 3 }}>
                <View
                  style={{
                    flexDirection: 'row',
                    flexWrap: 'wrap',
                    alignItems: 'center',
                    gap: 6,
                  }}
                >
                  <View
                    style={{
                      backgroundColor:
                        item.courseCode === 'GEN'
                          ? tokens.accentSoft
                          : tokens.chipFill,
                      paddingHorizontal: 7,
                      paddingVertical: 2,
                      borderRadius: 6,
                    }}
                  >
                    <Text
                      style={{
                        fontFamily: fonts.displayBold,
                        fontSize: 10,
                        color:
                          item.courseCode === 'GEN'
                            ? tokens.accent
                            : tokens.inkPrimary,
                      }}
                    >
                      {item.courseCode} • {item.subject}
                    </Text>
                  </View>
                  <Text
                    style={{
                      fontFamily: fonts.bodyMedium,
                      fontSize: 10,
                      color: tokens.inkMuted,
                    }}
                  >
                    {item.fileType} • {item.sizeLabel} • {item.uploaderRole}
                    {isAdmin
                      ? ` • ${roomObj ? roomObj.secretCode : 'All Rooms'}`
                      : ''}
                  </Text>
                </View>

                <Text
                  style={{
                    fontFamily: fonts.bodyBold,
                    fontSize: 13.5,
                    color: isEditingThis ? tokens.accent : tokens.inkPrimary,
                  }}
                >
                  {item.title}
                </Text>

                <Text
                  numberOfLines={2}
                  style={{
                    fontFamily: fonts.bodyRegular,
                    fontSize: 11.5,
                    color: tokens.inkMuted,
                  }}
                >
                  {item.category} • {item.summary || 'Uploaded to Samay'}
                </Text>
              </View>

              <View style={{ flexDirection: 'row', gap: 6 }}>
                <Pressable
                  onPress={() => openPreviewAsset(item)}
                  accessibilityLabel={`Preview ${item.title}`}
                  style={{
                    width: 32,
                    height: 32,
                    borderRadius: 8,
                    backgroundColor: tokens.chipFill,
                    borderWidth: 1,
                    borderColor: tokens.chipBorder,
                    alignItems: 'center',
                    justifyContent: 'center',
                  }}
                >
                  <Eye size={13} color={tokens.inkPrimary} />
                </Pressable>
                {(isAdmin ||
                  Boolean(item.roomId && item.roomId === profile.roomId)) && (
                  <>
                    <Pressable
                      onPress={() => startEdit(item)}
                      accessibilityLabel={`Edit ${item.title}`}
                      style={{
                        width: 32,
                        height: 32,
                        borderRadius: 8,
                        backgroundColor: isEditingThis
                          ? tokens.accentSoft
                          : tokens.chipFill,
                        borderWidth: 1,
                        borderColor: isEditingThis
                          ? tokens.accent
                          : tokens.chipBorder,
                        alignItems: 'center',
                        justifyContent: 'center',
                      }}
                    >
                      <Pencil
                        size={13}
                        color={isEditingThis ? tokens.accent : tokens.inkPrimary}
                      />
                    </Pressable>
                    <Pressable
                      onPress={() => handleDelete(item)}
                      accessibilityLabel={`Delete ${item.title}`}
                      style={{
                        width: 32,
                        height: 32,
                        borderRadius: 8,
                        backgroundColor: tokens.status.urgent.bg,
                        borderWidth: 1,
                        borderColor: tokens.status.urgent.border,
                        alignItems: 'center',
                        justifyContent: 'center',
                      }}
                    >
                      <Trash2 size={13} color={tokens.status.urgent.text} />
                    </Pressable>
                  </>
                )}
              </View>
            </View>
          );
        })
      )}
    </View>
  );

  if (isDesktop) {
    return (
      <View
        style={{
          flexDirection: 'row',
          alignItems: 'flex-start',
          gap: 16,
        }}
      >
        <View style={{ flex: 1 }}>{formCard}</View>
        <View style={{ flex: 1.25 }}>{listCard}</View>
      </View>
    );
  }

  return (
    <View style={{ gap: 16 }}>
      {formCard}
      {listCard}
    </View>
  );
}
