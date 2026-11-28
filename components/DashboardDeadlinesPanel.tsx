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
  CalendarClock,
  CalendarPlus,
  Check,
  Pencil,
  Trash2,
  X,
} from 'lucide-react-native';
import { DueDateTimePicker } from '@/components/DueDateTimePicker';
import { DeadlineItem } from '@/constants/mockData';
import { useApp } from '@/context/AppContext';
import { fonts } from '@/theme/tokens';
import { triggerSelectionHaptic } from '@/utils/haptics';
import { formatDueTimestamp } from '@/utils/time';

const DEADLINE_TYPES: DeadlineItem['type'][] = [
  'Assignment',
  'Lab',
  'Exam',
  'Quiz',
];
function getDefaultDeadlineMs(): number {
  const next = new Date(Date.now() + 24 * 60 * 60 * 1000);
  next.setMinutes(0, 0, 0);
  return next.getTime();
}

interface DashboardDeadlinesPanelProps {
  isAdmin: boolean;
  isDesktop: boolean;
  onFeedback: (fb: { type: 'error' | 'ok'; text: string } | null) => void;
}

export function DashboardDeadlinesPanel({
  isAdmin,
  isDesktop,
  onFeedback,
}: DashboardDeadlinesPanelProps) {
  const {
    tokens,
    rooms,
    subjects,
    classSubjects,
    deadlines,
    profile,
    addDeadline,
    updateDeadline,
    deleteDeadline,
    showErrorPopup,
  } = useApp();

  const [editingId, setEditingId] = useState<string | null>(null);
  // For Admin: 'ALL' means room_id = null (General across all rooms), or a specific room ID
  const [targetRoomId, setTargetRoomId] = useState<string>(
    isAdmin ? rooms[0]?.id ?? 'ALL' : profile.roomId ?? 'ALL'
  );
  const [title, setTitle] = useState('');
  const [selectedSubject, setSelectedSubject] = useState<string>('General');
  const [taskType, setTaskType] = useState<DeadlineItem['type']>('Assignment');
  const [dueAtMs, setDueAtMs] = useState<number>(getDefaultDeadlineMs);
  const [submissionMode, setSubmissionMode] = useState('LMS Portal Upload');
  const [description, setDescription] = useState('');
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

  // Deduplicate subject names if Admin selects "All Rooms"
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

  const filteredDeadlines = useMemo(() => {
    const now = Date.now();
    return [...deadlines]
      .filter((d) => {
        if (d.dueAt <= now) return false;
        if (isAdmin && targetRoomId !== 'ALL') {
          if (d.roomId && d.roomId !== targetRoomId) return false;
        }
        if (scopeFilter === 'All') return true;
        return d.subject === scopeFilter;
      })
      .sort((a, b) => a.dueAt - b.dueAt);
  }, [deadlines, isAdmin, scopeFilter, targetRoomId]);

  const resetForm = () => {
    setEditingId(null);
    setTitle('');
    setSelectedSubject('General');
    setTaskType('Assignment');
    setDueAtMs(getDefaultDeadlineMs());
    setSubmissionMode('LMS Portal Upload');
    setDescription('');
  };

  const startEdit = (item: DeadlineItem) => {
    triggerSelectionHaptic();
    onFeedback(null);
    setEditingId(item.id);
    if (isAdmin) {
      setTargetRoomId(item.roomId ?? 'ALL');
    }
    setTitle(item.title);
    setSelectedSubject(item.subject || 'General');
    setTaskType(item.type);
    setDueAtMs(item.dueAt > Date.now() ? item.dueAt : getDefaultDeadlineMs());
    setSubmissionMode(item.submissionMode || 'LMS Portal Upload');
    setDescription(item.description || '');
  };

  const handleSubmit = async () => {
    onFeedback(null);
    if (!title.trim()) {
      const msg = 'Please enter a deadline title.';
      onFeedback({ type: 'error', text: msg });
      showErrorPopup('Missing Deadline Title', msg);
      return;
    }
    if (!Number.isFinite(dueAtMs) || dueAtMs <= Date.now()) {
      const msg = 'Please choose a future date and time on the calendar.';
      onFeedback({ type: 'error', text: msg });
      showErrorPopup('Invalid Due Date & Time', msg);
      return;
    }

    setSubmitting(true);
    try {
      const payload = {
        title: title.trim(),
        subject: selectedSubject || 'General',
        type: taskType,
        dueAt: dueAtMs,
        description: description.trim(),
        submissionMode: submissionMode.trim(),
        ...(isAdmin
          ? { roomId: targetRoomId === 'ALL' ? null : targetRoomId }
          : {}),
      };

      const res = editingId
        ? await updateDeadline(editingId, payload)
        : await addDeadline(payload);

      if (res.error) {
        onFeedback({ type: 'error', text: res.error });
        return;
      }

      onFeedback({
        type: 'ok',
        text: editingId
          ? `Updated "${title.trim()}" (${selectedSubject}).`
          : `Posted "${title.trim()}" (${selectedSubject}).`,
      });
      resetForm();
    } finally {
      setSubmitting(false);
    }
  };

  const handleDelete = async (item: DeadlineItem) => {
    onFeedback(null);
    const res = await deleteDeadline(item.id);
    if (res.error) {
      onFeedback({ type: 'error', text: res.error });
    } else {
      if (editingId === item.id) resetForm();
      onFeedback({ type: 'ok', text: `Deleted deadline "${item.title}".` });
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
          <CalendarPlus size={16} color={tokens.accent} />
          <Text
            style={{
              fontFamily: fonts.bodyBold,
              fontSize: 15,
              color: tokens.inkPrimary,
            }}
          >
            {editingId ? 'Update Deadline' : 'Post New Deadline'}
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

      {/* Admin Room Selector (Specific Room or General All Rooms) */}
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

      {/* Title */}
      <View style={{ gap: 5 }}>
        <Text
          style={{
            fontFamily: fonts.bodyBold,
            fontSize: 11.5,
            color: tokens.inkSecondary,
          }}
        >
          Deadline Title
        </Text>
        <TextInput
          value={title}
          onChangeText={setTitle}
          placeholder="e.g., Lab Record Submission or Class Circular"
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
      </View>

      {/* Per Subject OR General */}
      <View style={{ gap: 6 }}>
        <Text
          style={{
            fontFamily: fonts.bodyBold,
            fontSize: 11.5,
            color: tokens.inkSecondary,
          }}
        >
          Subject / Scope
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

      {/* Task Type */}
      <View style={{ gap: 6 }}>
        <Text
          style={{
            fontFamily: fonts.bodyBold,
            fontSize: 11.5,
            color: tokens.inkSecondary,
          }}
        >
          Type
        </Text>
        <View style={{ flexDirection: 'row', flexWrap: 'wrap', gap: 7 }}>
          {DEADLINE_TYPES.map((t) => {
            const active = taskType === t;
            return (
              <Pressable
                key={t}
                onPress={() => {
                  triggerSelectionHaptic();
                  setTaskType(t);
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
                    fontSize: 12,
                    color: active ? tokens.accent : tokens.inkSecondary,
                  }}
                >
                  {t}
                </Text>
              </Pressable>
            );
          })}
        </View>
      </View>

      {/* Due Date & Time Calendar */}
      <DueDateTimePicker
        valueMs={dueAtMs}
        onChangeMs={setDueAtMs}
        label="Due Date & Time (Calendar)"
      />

      {/* Submission Mode & Instructions */}
      <TextInput
        value={submissionMode}
        onChangeText={setSubmissionMode}
        placeholder="Submission Mode (e.g. LMS Portal / Classroom)"
        placeholderTextColor={tokens.inkMuted}
        style={{
          backgroundColor: tokens.inputFill,
          borderRadius: 12,
          borderWidth: 1,
          borderColor: tokens.surfaceBorder,
          paddingHorizontal: 12,
          height: 40,
          fontFamily: fonts.bodyRegular,
          fontSize: 13,
          color: tokens.inkPrimary,
        }}
      />

      <TextInput
        value={description}
        onChangeText={setDescription}
        placeholder="Instructions or notes (optional)"
        placeholderTextColor={tokens.inkMuted}
        multiline
        style={{
          backgroundColor: tokens.inputFill,
          borderRadius: 12,
          borderWidth: 1,
          borderColor: tokens.surfaceBorder,
          paddingHorizontal: 12,
          paddingVertical: 10,
          minHeight: 64,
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
            <Check size={16} color={tokens.accentInk} strokeWidth={2.5} />
            <Text
              style={{
                fontFamily: fonts.bodyBold,
                fontSize: 13.5,
                color: tokens.accentInk,
              }}
            >
              {editingId ? 'Save Deadline Changes' : 'Publish Deadline'}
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
      <View
        style={{
          flexDirection: 'row',
          alignItems: 'center',
          justifyContent: 'space-between',
          gap: 8,
        }}
      >
        <View style={{ flexDirection: 'row', alignItems: 'center', gap: 8 }}>
          <CalendarClock size={16} color={tokens.accent} />
          <Text
            style={{
              fontFamily: fonts.bodyBold,
              fontSize: 15,
              color: tokens.inkPrimary,
            }}
          >
            Posted Deadlines ({filteredDeadlines.length})
          </Text>
        </View>
      </View>

      {/* Filter Pills */}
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

      {filteredDeadlines.length === 0 ? (
        <Text
          style={{
            fontFamily: fonts.bodyRegular,
            fontSize: 12.5,
            color: tokens.inkMuted,
          }}
        >
          No deadlines posted for this filter yet.
        </Text>
      ) : (
        filteredDeadlines.map((item) => {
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
                    {item.type} • {item.postedBy}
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
                  style={{
                    fontFamily: fonts.bodyRegular,
                    fontSize: 11.5,
                    color: tokens.inkMuted,
                  }}
                >
                  Due {formatDueTimestamp(item.dueAt, Date.now())} •{' '}
                  {item.submissionMode}
                </Text>
              </View>

              <View style={{ flexDirection: 'row', gap: 6 }}>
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
