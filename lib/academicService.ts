import { File as ExpoFile } from 'expo-file-system';
import * as FileSystem from 'expo-file-system/legacy';
import { Platform } from 'react-native';
import {
  AdminPopupMessage,
  AdminPopupSeverity,
  AppPatchUpdate,
  AssetCategory,
  AssetItem,
  ClassRoom,
  CourseInfo,
  DeadlineItem,
  DocumentPreviewPage,
  FileType,
  RoomMember,
  RoomMessage,
  RoomParticipant,
  STUDENT_PROFILE,
  SUBJECT_TO_CODE,
  SubjectName,
  UserRole,
  inferFileTypeFromFile,
} from '@/constants/mockData';
import {
  isDeviceOnline,
  isSchemaMissingError,
  normalizeReminderPrefs,
  type PickedFilePayload,
  type ReminderPrefs,
} from '@/lib/network';
import {
  isSupabaseConfigured,
  supabase,
  supabasePublishableKey,
  supabaseUrl,
} from '@/lib/supabase';

function dispatchPushNotificationEvent(
  type: 'INSERT' | 'UPDATE',
  table: 'deadlines' | 'assets' | 'room_subjects' | 'app_updates' | 'app_popups',
  record: Record<string, any> | null | undefined
): void {
  if (!isSupabaseConfigured || !isDeviceOnline() || !record?.id) return;
  supabase.functions
    .invoke('bright-responder', {
      body: {
        type,
        table,
        schema: 'public',
        record,
      },
    })
    .catch(() => {});
}

export interface UserProfileRecord {
  id: string;
  fullName: string;
  rollNumber: string;
  program: string;
  semesterBadge: string;
  batch: string;
  email: string;
  role: UserRole;
  roomId?: string;
  roomName?: string;
  roomCode?: string;
  cgpa: string;
  courseAlerts: Record<string, boolean>;
  reminderPrefs: Required<ReminderPrefs>;
}

function formatRelativeTime(isoDate: string): string {
  const ts = new Date(isoDate).getTime();
  const diffMin = Math.floor((Date.now() - ts) / 60000);
  if (diffMin < 2) return 'Just now';
  if (diffMin < 60) return `${diffMin}m ago`;
  const diffHr = Math.floor(diffMin / 60);
  if (diffHr < 24) return `${diffHr}h ago`;
  const diffDay = Math.floor(diffHr / 24);
  if (diffDay === 1) return 'Yesterday';
  return `${diffDay} days ago`;
}

export async function verifySecretRoomCodeRemote(
  code: string
): Promise<ClassRoom | null> {
  const clean = code.trim().toUpperCase();
  if (!clean) return null;

  const { data, error } = await supabase.rpc('verify_room_code', {
    code_input: clean,
  });

  if (error) throw error;
  const row = Array.isArray(data) ? data[0] : data;
  if (!row) return null;

  return {
    id: row.id,
    roomName: row.room_name,
    semesterBadge: row.semester_badge,
    secretCode: row.secret_code,
    createdAt: '',
  };
}

async function fetchAssignedRoomMeta(roomId?: string | null): Promise<{
  room_name?: string | null;
  secret_code?: string | null;
  semester_badge?: string | null;
} | null> {
  if (!roomId) return null;
  const { data, error } = await supabase
    .from('class_rooms')
    .select('room_name, secret_code, semester_badge')
    .eq('id', roomId)
    .maybeSingle();
  if (error || !data) return null;
  return data;
}

export async function fetchUserProfile(
  userId: string,
  fallbackEmail: string
): Promise<UserProfileRecord> {
  const { data, error } = await supabase
    .from('profiles')
    .select('*')
    .eq('id', userId)
    .maybeSingle();

  if (error) {
    throw error;
  }

  if (!data) {
    const { data: inserted, error: insertErr } = await supabase
      .from('profiles')
      .insert({
        id: userId,
        email: fallbackEmail,
        full_name: fallbackEmail.split('@')[0] || STUDENT_PROFILE.name,
        roll_number: STUDENT_PROFILE.rollNumber,
        role: 'student',
      })
      .select()
      .single();

    if (insertErr) throw insertErr;
    const liveRoom = await fetchAssignedRoomMeta(inserted.room_id);
    return mapProfileRow(inserted, liveRoom);
  }

  const liveRoom = await fetchAssignedRoomMeta(data.room_id);
  return mapProfileRow(data, liveRoom);
}

function mapProfileRow(
  row: Record<string, any>,
  liveRoom?: {
    room_name?: string | null;
    secret_code?: string | null;
    semester_badge?: string | null;
  } | null
): UserProfileRecord {
  const role: UserRole =
    row.role === 'admin'
      ? 'admin'
      : row.role === 'cr_faculty'
      ? 'cr_faculty'
      : 'student';

  return {
    id: row.id,
    fullName: row.full_name ?? STUDENT_PROFILE.name,
    rollNumber: row.roll_number ?? STUDENT_PROFILE.rollNumber,
    program: row.program ?? STUDENT_PROFILE.program,
    semesterBadge:
      liveRoom?.semester_badge ??
      row.semester_badge ??
      STUDENT_PROFILE.semesterBadge,
    batch: row.batch ?? STUDENT_PROFILE.batch,
    email: row.email ?? STUDENT_PROFILE.email,
    role,
    roomId: row.room_id ?? undefined,
    roomName: liveRoom?.room_name ?? undefined,
    roomCode: liveRoom?.secret_code ?? row.room_code ?? undefined,
    cgpa: row.cgpa ?? STUDENT_PROFILE.cgpa,
    courseAlerts: row.course_alerts ?? {
      CS301: true,
      CS304: true,
      CS302: true,
      MA301: true,
    },
    reminderPrefs: normalizeReminderPrefs(row.reminder_prefs),
  };
}

export async function updateProfileField(
  userId: string,
  patch: Partial<{
    role: UserRole;
    course_alerts: Record<string, boolean>;
    reminder_prefs: ReminderPrefs;
  }>
) {
  const { error } = await supabase
    .from('profiles')
    .update(patch)
    .eq('id', userId);
  if (error) throw error;
}

export async function fetchRoomsRemote(): Promise<ClassRoom[]> {
  const { data, error } = await supabase
    .from('class_rooms')
    .select('*')
    .order('created_at', { ascending: false })
    .limit(100);

  if (error) throw error;

  return (data ?? []).map((row: Record<string, any>) => ({
    id: row.id,
    roomName: row.room_name,
    semesterBadge: row.semester_badge,
    secretCode: row.secret_code,
    createdAt: row.created_at,
  }));
}

export async function createRoomRemote(input: {
  roomName: string;
  semesterBadge: string;
  secretCode: string;
  userId: string;
}): Promise<ClassRoom> {
  const { data, error } = await supabase
    .from('class_rooms')
    .insert({
      room_name: input.roomName.trim(),
      semester_badge: input.semesterBadge.trim() || 'SEMESTER III • B.TECH CSE',
      secret_code: input.secretCode.trim().toUpperCase(),
      created_by: input.userId,
    })
    .select()
    .single();

  if (error) throw error;

  return {
    id: data.id,
    roomName: data.room_name,
    semesterBadge: data.semester_badge,
    secretCode: data.secret_code,
    createdAt: data.created_at,
  };
}

export async function updateRoomCodeRemote(
  roomId: string,
  nextSecretCode: string,
  nextRoomName?: string
) {
  const patch: Record<string, string> = {
    secret_code: nextSecretCode.trim().toUpperCase(),
  };
  if (nextRoomName && nextRoomName.trim()) {
    patch.room_name = nextRoomName.trim();
  }
  const { error } = await supabase
    .from('class_rooms')
    .update(patch)
    .eq('id', roomId);
  if (error) throw error;

  // Keep denormalized profiles.room_code aligned with class_rooms.secret_code
  await supabase
    .from('profiles')
    .update({ room_code: patch.secret_code })
    .eq('room_id', roomId);
}

export async function fetchRoomParticipantsRemote(
  roomId?: string
): Promise<RoomParticipant[]> {
  let query = supabase
    .from('profiles')
    .select('id, full_name, roll_number, email, role, room_id')
    .order('created_at', { ascending: true });

  if (roomId) {
    query = query.eq('room_id', roomId);
  }

  const { data, error } = await query.limit(500);
  if (error) throw error;

  return (data ?? []).map((row: Record<string, any>) => ({
    id: row.id,
    fullName: row.full_name,
    rollNumber: row.roll_number,
    email: row.email,
    role:
      row.role === 'admin'
        ? 'admin'
        : row.role === 'cr_faculty'
        ? 'cr_faculty'
        : 'student',
    roomId: row.room_id ?? '',
  }));
}

export async function fetchRoomMembersRemote(
  roomId?: string
): Promise<{ members: RoomMember[]; rpcUnavailable: boolean }> {
  const { data, error } = await supabase.rpc('get_room_members', {
    target_room_id: roomId ?? null,
  });

  if (error) {
    if (isSchemaMissingError(error)) {
      return { members: [], rpcUnavailable: true };
    }
    throw error;
  }

  const rows = Array.isArray(data) ? data : [];
  return {
    rpcUnavailable: false,
    members: rows.map((row: Record<string, any>) => ({
      id: row.id,
      fullName: row.full_name ?? STUDENT_PROFILE.name,
      rollNumber: row.roll_number ?? STUDENT_PROFILE.rollNumber,
      role:
        row.role === 'admin'
          ? 'admin'
          : row.role === 'cr_faculty'
          ? 'cr_faculty'
          : 'student',
      roomId: row.room_id ?? '',
      roomName: row.room_name ?? undefined,
      roomCode: row.room_code ?? undefined,
      semesterBadge: row.semester_badge ?? undefined,
      batch: row.batch ?? undefined,
      program: row.program ?? undefined,
      lastSeenAt:
        typeof row.last_seen_at === 'string' ? row.last_seen_at : undefined,
    })),
  };
}

export async function fetchRoomPresenceRemote(
  roomId?: string
): Promise<Record<string, string>> {
  if (!roomId) return {};
  try {
    const { data, error } = await supabase
      .from('member_presence')
      .select('user_id, last_seen_at')
      .eq('room_id', roomId);

    if (error) {
      if (isSchemaMissingError(error)) return {};
      return {};
    }

    const map: Record<string, string> = {};
    for (const row of data ?? []) {
      if (
        row &&
        typeof row.user_id === 'string' &&
        typeof row.last_seen_at === 'string'
      ) {
        map[row.user_id] = row.last_seen_at;
      }
    }
    return map;
  } catch {
    return {};
  }
}

export async function touchMemberPresenceRemote(
  roomId?: string
): Promise<string | null> {
  try {
    const { data, error } = await supabase.rpc('touch_member_presence', {
      target_room_id: roomId ?? null,
    });
    if (error) {
      if (isSchemaMissingError(error)) return null;
      return null;
    }
    return typeof data === 'string' ? data : new Date().toISOString();
  } catch {
    return null;
  }
}

export function touchMemberPresenceKeepalive(
  accessToken?: string,
  roomId?: string
): void {
  if (
    Platform.OS !== 'web' ||
    typeof fetch !== 'function' ||
    !accessToken ||
    !supabaseUrl ||
    !supabasePublishableKey
  ) {
    return;
  }

  try {
    void fetch(`${supabaseUrl}/rest/v1/rpc/touch_member_presence`, {
      method: 'POST',
      keepalive: true,
      headers: {
        'Content-Type': 'application/json',
        apikey: supabasePublishableKey,
        Authorization: `Bearer ${accessToken}`,
      },
      body: JSON.stringify({ target_room_id: roomId ?? null }),
    }).catch(() => {});
  } catch {
    // Ignore unload errors
  }
}

export async function updateParticipantRoleRemote(
  participantId: string,
  nextRole: UserRole
) {
  const { error } = await supabase
    .from('profiles')
    .update({ role: nextRole })
    .eq('id', participantId);
  if (error) throw error;
}

export async function deleteUserAccountRemote(participantId: string) {
  const { error: rpcError } = await supabase.rpc('admin_delete_user', {
    target_uid: participantId,
  });

  if (!rpcError) return;

  if (!isSchemaMissingError(rpcError)) {
    throw rpcError;
  }

  // Fallback if admin_delete_user RPC hasn't been applied in SQL yet
  const { data: deletedProfile, error: profileDeleteErr } = await supabase
    .from('profiles')
    .delete()
    .eq('id', participantId)
    .select('id')
    .maybeSingle();

  if (profileDeleteErr) throw profileDeleteErr;
  if (!deletedProfile) {
    throw new Error(
      'Unable to delete user right now. Please try again.'
    );
  }
}

export async function adminUpdateUserDetailsRemote(input: {
  participantId: string;
  fullName: string;
  rollNumber: string;
  email: string;
  password?: string;
  roomId?: string;
  role?: UserRole;
}) {
  const { error } = await supabase.rpc('admin_update_user_details', {
    target_uid: input.participantId,
    new_full_name: input.fullName.trim(),
    new_roll_number: input.rollNumber.trim(),
    new_email: input.email.trim().toLowerCase(),
    new_password: input.password?.trim() ? input.password.trim() : null,
    new_room_id: input.roomId ? input.roomId : null,
    new_role: input.role ?? null,
  });
  if (error) throw error;
}

export async function assignParticipantRoomRemote(
  participantId: string,
  room: ClassRoom,
  roomSubjectNames: string[] = []
) {
  const payload: {
    room_id: string;
    room_code: string;
    semester_badge: string;
    course_alerts?: Record<string, boolean>;
  } = {
    room_id: room.id,
    room_code: room.secretCode,
    semester_badge: room.semesterBadge,
  };

  if (roomSubjectNames.length > 0) {
    const { data: existingProfile } = await supabase
      .from('profiles')
      .select('course_alerts')
      .eq('id', participantId)
      .maybeSingle();

    const mergedAlerts: Record<string, boolean> = {
      ...((existingProfile?.course_alerts as Record<string, boolean> | null) ??
        {}),
    };
    for (const subjectName of roomSubjectNames) {
      mergedAlerts[subjectName] = true;
    }
    payload.course_alerts = mergedAlerts;
  }

  const { error } = await supabase
    .from('profiles')
    .update(payload)
    .eq('id', participantId);
  if (error) throw error;
}

export async function fetchSubjectsRemote(): Promise<CourseInfo[]> {
  const { data, error } = await supabase
    .from('room_subjects')
    .select('*')
    .order('created_at', { ascending: true })
    .limit(200);

  if (error) throw error;

  return (data ?? []).map((row: Record<string, any>) => ({
    id: row.id,
    roomId: row.room_id ?? undefined,
    code: row.course_code,
    subject: row.subject,
    shortLabel: row.short_label,
    instructor: row.instructor ?? 'Faculty',
  }));
}

export async function createSubjectRemote(input: {
  roomId?: string;
  subject: string;
  code: string;
  shortLabel: string;
  instructor: string;
  userId: string;
}): Promise<CourseInfo> {
  const { data, error } = await supabase
    .from('room_subjects')
    .insert({
      room_id: input.roomId ?? null,
      subject: input.subject.trim(),
      course_code: input.code.trim().toUpperCase(),
      short_label: input.shortLabel.trim() || input.subject.trim(),
      instructor: input.instructor.trim() || 'Faculty',
      created_by: input.userId,
    })
    .select()
    .single();

  if (error) throw error;

  dispatchPushNotificationEvent('INSERT', 'room_subjects', data);

  return {
    id: data.id,
    roomId: data.room_id ?? undefined,
    code: data.course_code,
    subject: data.subject,
    shortLabel: data.short_label,
    instructor: data.instructor,
  };
}

export async function updateSubjectRemote(
  subjectId: string,
  input: {
    subject: string;
    code: string;
    shortLabel: string;
    instructor: string;
  }
) {
  const { data, error } = await supabase
    .from('room_subjects')
    .update({
      subject: input.subject.trim(),
      course_code: input.code.trim().toUpperCase(),
      short_label: input.shortLabel.trim() || input.subject.trim(),
      instructor: input.instructor.trim() || 'Faculty',
    })
    .eq('id', subjectId)
    .select()
    .maybeSingle();
  if (error) throw error;
  if (data) {
    dispatchPushNotificationEvent('UPDATE', 'room_subjects', data);
  }
}

export async function fetchDeadlinesForUser(
  userId: string
): Promise<DeadlineItem[]> {
  const cutoffIso = new Date(Date.now() - 24 * 60 * 60 * 1000).toISOString();
  const [deadlinesRes, completionsRes] = await Promise.all([
    supabase
      .from('deadlines')
      .select('*')
      .gte('due_at', cutoffIso)
      .order('due_at', { ascending: true })
      .limit(250),
    supabase
      .from('deadline_completions')
      .select('deadline_id')
      .eq('user_id', userId),
  ]);

  if (deadlinesRes.error) throw deadlinesRes.error;
  if (completionsRes.error) throw completionsRes.error;

  const completedSet = new Set(
    (completionsRes.data ?? []).map((r: { deadline_id: string }) => r.deadline_id)
  );

  const now = Date.now();
  return (deadlinesRes.data ?? [])
    .map((row: Record<string, any>) => ({
      id: row.id,
      roomId: row.room_id ?? undefined,
      title: row.title,
      subject: row.subject as SubjectName,
      courseCode: row.course_code,
      type: row.task_type as DeadlineItem['type'],
      dueAt: new Date(row.due_at).getTime(),
      completed: completedSet.has(row.id),
      postedBy: (row.posted_by === 'CR' ? 'CR' : 'Faculty') as 'CR' | 'Faculty',
      description: row.description ?? '',
      submissionMode: row.submission_mode ?? 'LMS Portal Upload',
    }))
    .filter((d) => d.dueAt > now);
}

export async function pruneExpiredDeadlinesRemote(): Promise<void> {
  try {
    await supabase
      .from('deadlines')
      .delete()
      .lt('due_at', new Date().toISOString());
  } catch {
    // Non-admin roles cannot delete expired rows directly; UI filters them locally
  }
}

export async function toggleDeadlineCompletionRemote(
  deadlineId: string,
  userId: string,
  nextCompleted: boolean
) {
  if (nextCompleted) {
    const { error } = await supabase
      .from('deadline_completions')
      .upsert(
        { deadline_id: deadlineId, user_id: userId },
        { onConflict: 'deadline_id,user_id' }
      );
    if (error) throw error;
  } else {
    const { error } = await supabase
      .from('deadline_completions')
      .delete()
      .eq('deadline_id', deadlineId)
      .eq('user_id', userId);
    if (error) throw error;
  }
}

export async function createDeadlineRemote(input: {
  title: string;
  subject: SubjectName;
  courseCode?: string;
  type: DeadlineItem['type'];
  dueAt?: number;
  hoursFromNow?: number;
  description: string;
  submissionMode: string;
  userId: string;
  roomId?: string;
  postedBy: 'Faculty' | 'CR';
}): Promise<DeadlineItem> {
  const dueAtMs =
    typeof input.dueAt === 'number' && input.dueAt > 0
      ? input.dueAt
      : Date.now() + (input.hoursFromNow ?? 24) * 60 * 60 * 1000;
  const dueAtIso = new Date(dueAtMs).toISOString();
  const courseCode =
    input.courseCode || SUBJECT_TO_CODE[input.subject] || 'SUBJ';

  const { data, error } = await supabase
    .from('deadlines')
    .insert({
      room_id: input.roomId ?? null,
      title: input.title.trim(),
      subject: input.subject,
      course_code: courseCode,
      task_type: input.type,
      due_at: dueAtIso,
      posted_by: input.postedBy,
      description:
        input.description.trim() ||
        'Check course syllabus guidelines and upload before cutoff.',
      submission_mode: input.submissionMode.trim() || 'LMS Portal Upload',
      created_by: input.userId,
    })
    .select()
    .single();

  if (error) throw error;

  dispatchPushNotificationEvent('INSERT', 'deadlines', data);

  return {
    id: data.id,
    roomId: data.room_id ?? undefined,
    title: data.title,
    subject: data.subject,
    courseCode: data.course_code,
    type: data.task_type,
    dueAt: new Date(data.due_at).getTime(),
    completed: false,
    postedBy: data.posted_by,
    description: data.description,
    submissionMode: data.submission_mode,
  };
}

export async function updateDeadlineRemote(
  deadlineId: string,
  input: {
    title: string;
    subject: SubjectName;
    courseCode?: string;
    type: DeadlineItem['type'];
    hoursFromNow?: number;
    dueAt?: number;
    description: string;
    submissionMode: string;
    roomId?: string;
    hasExplicitRoom?: boolean;
  }
): Promise<DeadlineItem> {
  const courseCode =
    input.courseCode || SUBJECT_TO_CODE[input.subject] || 'SUBJ';

  const patch: Record<string, any> = {
    title: input.title.trim(),
    subject: input.subject,
    course_code: courseCode,
    task_type: input.type,
    description:
      input.description.trim() ||
      'Check course syllabus guidelines and upload before cutoff.',
    submission_mode: input.submissionMode.trim() || 'LMS Portal Upload',
  };

  if (typeof input.dueAt === 'number' && input.dueAt > 0) {
    patch.due_at = new Date(input.dueAt).toISOString();
  } else if (typeof input.hoursFromNow === 'number' && input.hoursFromNow > 0) {
    patch.due_at = new Date(
      Date.now() + input.hoursFromNow * 60 * 60 * 1000
    ).toISOString();
  }

  if (input.hasExplicitRoom) {
    patch.room_id = input.roomId ?? null;
  }

  const { data, error } = await supabase
    .from('deadlines')
    .update(patch)
    .eq('id', deadlineId)
    .select()
    .maybeSingle();

  if (error) throw error;
  if (!data) {
    throw new Error(
      'Deadline could not be updated. You may not have permission to modify this deadline.'
    );
  }

  dispatchPushNotificationEvent('UPDATE', 'deadlines', data);

  return {
    id: data.id,
    roomId: data.room_id ?? undefined,
    title: data.title,
    subject: data.subject,
    courseCode: data.course_code,
    type: data.task_type,
    dueAt: new Date(data.due_at).getTime(),
    completed: false,
    postedBy: data.posted_by === 'CR' ? 'CR' : 'Faculty',
    description: data.description,
    submissionMode: data.submission_mode,
  };
}

export async function fetchAssetsRemote(
  offlineIds: Set<string>
): Promise<AssetItem[]> {
  const { data, error } = await supabase
    .from('assets')
    .select('*')
    .order('created_at', { ascending: false })
    .limit(250);

  if (error) throw error;

  return (data ?? []).map((row: Record<string, any>) => {
    const pages: DocumentPreviewPage[] =
      Array.isArray(row.preview_pages) && row.preview_pages.length > 0
        ? row.preview_pages
        : [
            {
              pageNumber: 1,
              sectionTag: `${row.course_code} • ${String(row.category).toUpperCase()}`,
              heading: row.title,
              body: row.summary || 'Uploaded academic asset.',
              bullets: [
                `Course: ${row.subject} (${row.course_code})`,
                `Format: ${row.file_type} • ${row.size_label}`,
              ],
            },
          ];

    const fileNameFromPath =
      typeof row.storage_path === 'string'
        ? row.storage_path
        : typeof row.file_url === 'string'
          ? row.file_url.split('?')[0]
          : '';
    const inferredType =
      fileNameFromPath &&
      (row.file_type === 'PDF' || row.file_type === 'DOCX' || row.file_type === 'ZIP')
        ? inferFileTypeFromFile(fileNameFromPath)
        : (row.file_type as FileType);
    const resolvedFileType: FileType =
      fileNameFromPath && inferredType !== 'FILE'
        ? inferredType
        : (row.file_type as FileType);

    return {
      id: row.id,
      roomId: row.room_id ?? undefined,
      title: row.title,
      subject: row.subject as SubjectName,
      courseCode: row.course_code,
      category: row.category as AssetCategory,
      fileType: resolvedFileType,
      uploaderRole: row.uploader_role === 'CR' ? 'CR' : 'Faculty',
      uploaderName: row.uploader_name ?? 'Faculty Desk',
      sizeLabel: row.size_label ?? '1.0 MB',
      sizeMb: Number(row.size_mb ?? 1.0),
      uploadedAt: formatRelativeTime(row.created_at),
      offlineCached: offlineIds.has(row.id),
      pageCount: row.page_count ?? pages.length,
      summary: row.summary ?? '',
      storagePath: row.storage_path ?? undefined,
      fileUrl: row.file_url ?? undefined,
      previewPages: pages,
    };
  });
}

const ACADEMIC_ASSETS_BUCKET = 'academic-assets';

function buildStorageObjectPath(courseCode: string, fileName: string): string {
  const safeCourse =
    courseCode.trim().replace(/[^a-zA-Z0-9_-]/g, '') || 'GENERAL';
  const dotIdx = fileName.lastIndexOf('.');
  const rawBase = dotIdx > 0 ? fileName.slice(0, dotIdx) : fileName;
  const rawExt = dotIdx > 0 ? fileName.slice(dotIdx) : '';
  const safeBase =
    rawBase
      .replace(/[^a-zA-Z0-9._-]/g, '-')
      .replace(/-+/g, '-')
      .slice(0, 60) || 'file';
  const safeExt = rawExt.replace(/[^a-zA-Z0-9.]/g, '').slice(0, 12);
  const nonce = Math.random().toString(36).slice(2, 8);
  return `${safeCourse}/${Date.now()}-${nonce}-${safeBase}${safeExt}`;
}

function base64ToArrayBuffer(base64: string): ArrayBuffer {
  const clean = base64.replace(/[^A-Za-z0-9+/=]/g, '');
  const chars = 'ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789+/';
  let pad = 0;
  if (clean.endsWith('==')) pad = 2;
  else if (clean.endsWith('=')) pad = 1;

  const byteLength = Math.floor((clean.length * 3) / 4) - pad;
  const bytes = new Uint8Array(Math.max(0, byteLength));

  let byteIdx = 0;
  for (let i = 0; i < clean.length; i += 4) {
    const c1 = chars.indexOf(clean[i]);
    const c2 = chars.indexOf(clean[i + 1]);
    const c3 = clean[i + 2] === '=' ? 0 : chars.indexOf(clean[i + 2]);
    const c4 = clean[i + 3] === '=' ? 0 : chars.indexOf(clean[i + 3]);
    if (c1 < 0 || c2 < 0) continue;
    const triplet = (c1 << 18) | (c2 << 12) | (Math.max(0, c3) << 6) | Math.max(0, c4);
    if (byteIdx < bytes.length) bytes[byteIdx++] = (triplet >> 16) & 0xff;
    if (byteIdx < bytes.length) bytes[byteIdx++] = (triplet >> 8) & 0xff;
    if (byteIdx < bytes.length) bytes[byteIdx++] = triplet & 0xff;
  }
  return bytes.buffer;
}

function readViaXmlHttpRequest(uri: string): Promise<ArrayBuffer> {
  return new Promise((resolve, reject) => {
    const xhr = new XMLHttpRequest();
    xhr.onerror = () =>
      reject(
        new Error('Unable to read the selected file from device storage.')
      );
    xhr.onload = () => {
      if ((xhr.status >= 200 && xhr.status < 300) || xhr.status === 0) {
        if (xhr.response instanceof ArrayBuffer) {
          resolve(xhr.response);
          return;
        }
      }
      reject(new Error('Unable to read the selected file bytes.'));
    };
    xhr.responseType = 'arraybuffer';
    xhr.open('GET', uri, true);
    xhr.send(null);
  });
}

function buildUriCandidates(uri: string): string[] {
  const candidates = [uri];
  try {
    const decoded = decodeURI(uri);
    if (decoded && decoded !== uri) candidates.push(decoded);
  } catch {
    // ignore malformed percent encoding
  }
  if (uri.startsWith('/')) {
    candidates.push(`file://${uri}`);
  }
  return Array.from(new Set(candidates.filter(Boolean)));
}

async function resolveLocalFileUriForUpload(uri: string): Promise<{
  fileUri: string | null;
  tempUri: string | null;
}> {
  for (const candidate of buildUriCandidates(uri)) {
    if (candidate.startsWith('file://')) {
      try {
        const info = await FileSystem.getInfoAsync(candidate);
        if (info.exists) {
          return { fileUri: candidate, tempUri: null };
        }
      } catch {
        // continue to copy fallback
      }
    }
  }

  if (FileSystem.cacheDirectory) {
    const tempUri = `${FileSystem.cacheDirectory}samay-upload-${Date.now()}-${Math.random()
      .toString(36)
      .slice(2, 7)}.tmp`;
    for (const candidate of buildUriCandidates(uri)) {
      try {
        await FileSystem.copyAsync({ from: candidate, to: tempUri });
        const info = await FileSystem.getInfoAsync(tempUri);
        if (info.exists && (info.size ?? 1) > 0) {
          return { fileUri: tempUri, tempUri };
        }
      } catch {
        // try next candidate
      }
    }
    await FileSystem.deleteAsync(tempUri, { idempotent: true }).catch(() => {});
  }

  return { fileUri: null, tempUri: null };
}

async function readNativeFileAsArrayBuffer(uri: string): Promise<ArrayBuffer> {
  const candidates = buildUriCandidates(uri);

  // 1) Modern Expo File API (handles file:// & content:// URIs cleanly without Base64 overhead)
  for (const candidate of candidates) {
    try {
      const expoFile = new ExpoFile(candidate);
      const bytes = await expoFile.bytes();
      if (bytes && bytes.byteLength > 0) {
        return bytes.buffer.slice(
          bytes.byteOffset,
          bytes.byteOffset + bytes.byteLength
        ) as ArrayBuffer;
      }
    } catch {
      // fall through
    }
  }

  // 2) Legacy FileSystem Base64 read across file://, SAF, and content:// URIs
  const base64Encoding = FileSystem.EncodingType?.Base64 ?? ('base64' as const);
  for (const candidate of candidates) {
    try {
      const base64 = await FileSystem.readAsStringAsync(candidate, {
        encoding: base64Encoding,
      });
      if (base64) {
        return base64ToArrayBuffer(base64);
      }
    } catch {
      // fall through
    }
  }

  // 3) Copy into app cache first and read bytes
  if (FileSystem.cacheDirectory) {
    const tempUri = `${FileSystem.cacheDirectory}samay-upload-${Date.now()}-${Math.random()
      .toString(36)
      .slice(2, 7)}.tmp`;
    try {
      for (const candidate of candidates) {
        try {
          await FileSystem.copyAsync({ from: candidate, to: tempUri });
          try {
            const tempBytes = await new ExpoFile(tempUri).bytes();
            if (tempBytes && tempBytes.byteLength > 0) {
              return tempBytes.buffer.slice(
                tempBytes.byteOffset,
                tempBytes.byteOffset + tempBytes.byteLength
              ) as ArrayBuffer;
            }
          } catch {
            // fallback to Base64 read
          }
          const base64 = await FileSystem.readAsStringAsync(tempUri, {
            encoding: base64Encoding,
          });
          if (base64) {
            return base64ToArrayBuffer(base64);
          }
        } catch {
          // continue candidates
        }
      }
    } finally {
      await FileSystem.deleteAsync(tempUri, { idempotent: true }).catch(() => {});
    }
  }

  // 4) fetch + XHR fallbacks
  for (const candidate of candidates) {
    try {
      const res = await fetch(candidate);
      if (res.ok && typeof res.arrayBuffer === 'function') {
        const buf = await res.arrayBuffer();
        if (buf.byteLength > 0) return buf;
      }
    } catch {
      // continue
    }
  }

  return readViaXmlHttpRequest(candidates[0] || uri);
}

async function uploadAssetFileToStorage(
  courseCode: string,
  pickedFile: PickedFilePayload
): Promise<{ storagePath: string; fileUrl: string }> {
  const {
    data: { session },
  } = await supabase.auth.getSession();
  if (!session?.access_token) {
    throw new Error('Authentication session expired. Please sign in again.');
  }

  const storagePath = buildStorageObjectPath(courseCode, pickedFile.name);
  const contentType = pickedFile.mimeType || 'application/octet-stream';

  let uploadedViaNativeStream = false;
  if (Platform.OS !== 'web' && typeof FileSystem.uploadAsync === 'function') {
    const { fileUri, tempUri } = await resolveLocalFileUriForUpload(pickedFile.uri);
    if (fileUri) {
      try {
        const encodedPath = storagePath
          .split('/')
          .map((seg) => encodeURIComponent(seg))
          .join('/');
        const uploadUrl = `${supabaseUrl.replace(
          /\/+$/,
          ''
        )}/storage/v1/object/${ACADEMIC_ASSETS_BUCKET}/${encodedPath}`;
        const uploadRes = await FileSystem.uploadAsync(uploadUrl, fileUri, {
          httpMethod: 'POST',
          uploadType: FileSystem.FileSystemUploadType.BINARY_CONTENT,
          headers: {
            apikey: supabasePublishableKey,
            Authorization: `Bearer ${session.access_token}`,
            'Content-Type': contentType,
            'x-upsert': 'false',
          },
        });
        if (uploadRes.status >= 200 && uploadRes.status < 300) {
          uploadedViaNativeStream = true;
        } else {
          let errMsg = `Storage upload failed (${uploadRes.status}).`;
          try {
            const parsed = JSON.parse(uploadRes.body || '{}') as {
              message?: string;
              error?: string;
            };
            if (parsed.message || parsed.error) {
              errMsg = parsed.message || parsed.error || errMsg;
            }
          } catch {
            // keep status error
          }
          throw new Error(errMsg);
        }
      } catch (err) {
        // Re-throw explicit HTTP rejections from Supabase Storage; only fall back if native stream couldn't run
        if (
          err instanceof Error &&
          err.message &&
          !err.message.toLowerCase().includes("doesn't exist") &&
          !err.message.toLowerCase().includes('isn\'t readable') &&
          !err.message.toLowerCase().includes('unsupported scheme') &&
          !err.message.toLowerCase().includes('no such file')
        ) {
          throw err;
        }
      } finally {
        if (tempUri) {
          await FileSystem.deleteAsync(tempUri, { idempotent: true }).catch(() => {});
        }
      }
    }
  }

  if (!uploadedViaNativeStream) {
    let fileBody: Blob | ArrayBuffer;
    if (Platform.OS === 'web') {
      if (pickedFile.webFile) {
        fileBody = pickedFile.webFile;
      } else {
        const fileRes = await fetch(pickedFile.uri);
        if (!fileRes.ok) {
          throw new Error('Unable to read the selected file in browser.');
        }
        fileBody = await fileRes.blob();
      }
    } else {
      fileBody = await readNativeFileAsArrayBuffer(pickedFile.uri);
    }

    const { error: uploadError } = await supabase.storage
      .from(ACADEMIC_ASSETS_BUCKET)
      .upload(storagePath, fileBody, {
        contentType,
        upsert: false,
      });

    if (uploadError) {
      throw new Error(
        uploadError.message || 'Failed to upload file to cloud storage.'
      );
    }
  }

  const { data: publicUrlData } = supabase.storage
    .from(ACADEMIC_ASSETS_BUCKET)
    .getPublicUrl(storagePath);

  if (!publicUrlData?.publicUrl) {
    throw new Error('File uploaded, but a download link could not be created.');
  }

  return {
    storagePath,
    fileUrl: publicUrlData.publicUrl,
  };
}

async function deleteAssetFileFromStorage(storagePath?: string): Promise<void> {
  if (!storagePath || storagePath.startsWith('http')) return;
  await supabase.storage
    .from(ACADEMIC_ASSETS_BUCKET)
    .remove([storagePath])
    .catch(() => {});
}

export async function createAssetRemote(input: {
  title: string;
  subject: SubjectName;
  courseCode?: string;
  category: AssetCategory;
  fileType: FileType;
  sizeLabel: string;
  summary: string;
  userId: string;
  roomId?: string;
  uploaderRole: 'Faculty' | 'CR';
  uploaderName: string;
  pickedFile?: PickedFilePayload;
}): Promise<AssetItem> {
  const courseCode =
    input.courseCode || SUBJECT_TO_CODE[input.subject] || 'SUBJ';
  const parsedSize = input.pickedFile?.size
    ? Number((input.pickedFile.size / (1024 * 1024)).toFixed(2))
    : parseFloat(input.sizeLabel) || 2.4;
  const finalSizeLabel = `${Math.max(0.1, parsedSize).toFixed(1)} MB`;

  let storagePath: string | null = null;
  let fileUrl: string | null = null;

  if (input.pickedFile) {
    const uploaded = await uploadAssetFileToStorage(courseCode, input.pickedFile);
    storagePath = uploaded.storagePath;
    fileUrl = uploaded.fileUrl;
  }

  const previewPages: DocumentPreviewPage[] = [
    {
      pageNumber: 1,
      sectionTag: `${courseCode} • ${input.category.toUpperCase()}`,
      heading: input.title.trim(),
      body:
        input.summary.trim() ||
        `Uploaded in ${input.fileType} format for ${input.subject}.`,
      bullets: [
        `Scope: ${input.subject} (${courseCode})`,
        `Format: ${input.fileType} • ${finalSizeLabel}`,
        fileUrl
          ? 'Attached original file stored in cloud storage.'
          : 'Synced metadata entry in Samay.',
      ],
    },
  ];

  const fallbackLegacyType: FileType =
    input.fileType === 'PDF' ||
    input.fileType === 'ZIP' ||
    input.fileType === 'DOCX'
      ? input.fileType
      : input.fileType === 'PPT'
        ? 'PDF'
        : 'DOCX';

  const insertPayload = {
    room_id: input.roomId ?? null,
    title: input.title.trim(),
    subject: input.subject,
    course_code: courseCode,
    category: input.category,
    file_type: input.fileType,
    uploader_role: input.uploaderRole,
    uploader_name: input.uploaderName,
    size_label: finalSizeLabel,
    size_mb: Math.max(0.1, parsedSize),
    storage_path: storagePath,
    file_url: fileUrl,
    summary:
      input.summary.trim() ||
      `Uploaded ${input.category.toLowerCase()} resource for ${input.subject}.`,
    page_count: previewPages.length,
    preview_pages: previewPages,
    created_by: input.userId,
  };

  let { data, error } = await supabase
    .from('assets')
    .insert(insertPayload)
    .select()
    .single();

  if (error?.code === '23514' && fallbackLegacyType !== input.fileType) {
    const retryRes = await supabase
      .from('assets')
      .insert({ ...insertPayload, file_type: fallbackLegacyType })
      .select()
      .single();
    data = retryRes.data;
    error = retryRes.error;
  }

  if (error) throw error;

  dispatchPushNotificationEvent('INSERT', 'assets', data);

  return {
    id: data.id,
    roomId: data.room_id ?? undefined,
    title: data.title,
    subject: data.subject,
    courseCode: data.course_code,
    category: data.category,
    fileType: input.fileType,
    uploaderRole: data.uploader_role,
    uploaderName: data.uploader_name,
    sizeLabel: data.size_label,
    sizeMb: Number(data.size_mb),
    uploadedAt: 'Just now',
    offlineCached: false,
    pageCount: data.page_count,
    summary: data.summary,
    storagePath: data.storage_path ?? undefined,
    fileUrl: data.file_url ?? undefined,
    previewPages,
  };
}

export async function updateAssetRemote(
  assetId: string,
  input: {
    title: string;
    subject: SubjectName;
    courseCode?: string;
    category: AssetCategory;
    fileType: FileType;
    sizeLabel: string;
    summary: string;
    roomId?: string;
    hasExplicitRoom?: boolean;
    existingStoragePath?: string;
    existingFileUrl?: string;
    pickedFile?: PickedFilePayload;
  }
): Promise<AssetItem> {
  const courseCode =
    input.courseCode || SUBJECT_TO_CODE[input.subject] || 'SUBJ';
  const parsedSize = input.pickedFile?.size
    ? Number((input.pickedFile.size / (1024 * 1024)).toFixed(2))
    : parseFloat(input.sizeLabel) || 1.0;
  const finalSizeLabel = `${Math.max(0.1, parsedSize).toFixed(1)} MB`;

  let storagePath: string | null = input.existingStoragePath ?? null;
  let fileUrl: string | null = input.existingFileUrl ?? null;
  let uploadedReplacement = false;

  if (input.pickedFile) {
    const uploaded = await uploadAssetFileToStorage(courseCode, input.pickedFile);
    storagePath = uploaded.storagePath;
    fileUrl = uploaded.fileUrl;
    uploadedReplacement = true;
  }

  const previewPages: DocumentPreviewPage[] = [
    {
      pageNumber: 1,
      sectionTag: `${courseCode} • ${input.category.toUpperCase()}`,
      heading: input.title.trim(),
      body:
        input.summary.trim() ||
        `Updated in ${input.fileType} format for ${input.subject}.`,
      bullets: [
        `Scope: ${input.subject} (${courseCode})`,
        `Format: ${input.fileType} • ${finalSizeLabel}`,
        fileUrl
          ? 'Attached original file stored in cloud storage.'
          : 'Synced metadata entry in Samay.',
      ],
    },
  ];

  const patch: Record<string, any> = {
    title: input.title.trim(),
    subject: input.subject,
    course_code: courseCode,
    category: input.category,
    file_type: input.fileType,
    size_label: finalSizeLabel,
    size_mb: Math.max(0.1, parsedSize),
    storage_path: storagePath,
    file_url: fileUrl,
    summary:
      input.summary.trim() ||
      `Updated ${input.category.toLowerCase()} resource for ${input.subject}.`,
    page_count: previewPages.length,
    preview_pages: previewPages,
  };

  if (input.hasExplicitRoom) {
    patch.room_id = input.roomId ?? null;
  }

  const fallbackLegacyType: FileType =
    input.fileType === 'PDF' ||
    input.fileType === 'ZIP' ||
    input.fileType === 'DOCX'
      ? input.fileType
      : input.fileType === 'PPT'
        ? 'PDF'
        : 'DOCX';

  let { data, error } = await supabase
    .from('assets')
    .update(patch)
    .eq('id', assetId)
    .select()
    .maybeSingle();

  if (error?.code === '23514' && fallbackLegacyType !== input.fileType) {
    const retryRes = await supabase
      .from('assets')
      .update({ ...patch, file_type: fallbackLegacyType })
      .eq('id', assetId)
      .select()
      .maybeSingle();
    data = retryRes.data;
    error = retryRes.error;
  }

  if (error) throw error;
  if (!data) {
    throw new Error(
      'Asset could not be updated. You may not have permission to modify this asset.'
    );
  }

  if (
    uploadedReplacement &&
    input.existingStoragePath &&
    input.existingStoragePath !== storagePath
  ) {
    await deleteAssetFileFromStorage(input.existingStoragePath);
  }

  return {
    id: data.id,
    roomId: data.room_id ?? undefined,
    title: data.title,
    subject: data.subject,
    courseCode: data.course_code,
    category: data.category,
    fileType: data.file_type,
    uploaderRole: data.uploader_role === 'CR' ? 'CR' : 'Faculty',
    uploaderName: data.uploader_name ?? 'Faculty Desk',
    sizeLabel: data.size_label ?? finalSizeLabel,
    sizeMb: Number(data.size_mb ?? parsedSize),
    uploadedAt: formatRelativeTime(data.created_at),
    offlineCached: true,
    pageCount: data.page_count ?? previewPages.length,
    summary: data.summary ?? '',
    storagePath: data.storage_path ?? undefined,
    fileUrl: data.file_url ?? undefined,
    previewPages,
  };
}

export async function deleteRoomRemote(roomId: string) {
  const { data, error } = await supabase
    .from('class_rooms')
    .delete()
    .eq('id', roomId)
    .select('id')
    .maybeSingle();
  if (error) throw error;
  if (!data) {
    throw new Error('Class room could not be removed from database.');
  }
}

export async function deleteSubjectRemote(subjectId: string) {
  const { data, error } = await supabase
    .from('room_subjects')
    .delete()
    .eq('id', subjectId)
    .select('id')
    .maybeSingle();
  if (error) throw error;
  if (!data) {
    throw new Error('Subject could not be removed from database.');
  }
}

export async function deleteDeadlineRemote(deadlineId: string) {
  const { data, error } = await supabase
    .from('deadlines')
    .delete()
    .eq('id', deadlineId)
    .select('id')
    .maybeSingle();
  if (error) throw error;
  if (!data) {
    throw new Error('Deadline could not be removed from database.');
  }
}

export async function deleteAssetRemote(assetId: string, storagePath?: string) {
  await deleteAssetFileFromStorage(storagePath);
  const { data, error } = await supabase
    .from('assets')
    .delete()
    .eq('id', assetId)
    .select('id')
    .maybeSingle();
  if (error) throw error;
  if (!data) {
    throw new Error('Asset could not be removed from database.');
  }
}

const EXPLICIT_SCHEME_RE = /^[a-z][a-z0-9+.-]*:/i;
const HTTP_SCHEME_RE = /^https?:/i;
const DEFAULT_RELEASE_URL =
  'https://github.com/awtpx/samay/releases/latest';

/**
 * Permits only valid http/https remote URLs, prepending https:// when no
 * scheme is specified and rejecting non-http schemes (e.g. javascript:, data:, file:, intent:).
 */
export function sanitizeRemoteHttpUrl(raw?: string | null): string | undefined {
  if (typeof raw !== 'string') return undefined;
  const trimmed = raw.trim();
  if (!trimmed || /[\u0000-\u001F\u007F]/.test(trimmed)) return undefined;
  if (trimmed.startsWith('//')) return undefined;
  if (EXPLICIT_SCHEME_RE.test(trimmed) && !HTTP_SCHEME_RE.test(trimmed)) {
    return undefined;
  }

  const candidate = HTTP_SCHEME_RE.test(trimmed)
    ? trimmed
    : `https://${trimmed}`;
  try {
    const parsed = new URL(candidate);
    if (parsed.protocol !== 'http:' && parsed.protocol !== 'https:') {
      return undefined;
    }
    if (parsed.username || parsed.password) return undefined;
    if (!parsed.hostname) return undefined;
    return parsed.toString();
  } catch {
    return undefined;
  }
}

function isPopupUpdateRow(row: Record<string, any> | null | undefined): boolean {
  if (!row) return false;
  const label = String(row.version_label ?? '').trim().toUpperCase();
  const url = String(row.download_url ?? '').trim();
  return (
    label.startsWith('POPUP:') ||
    url.startsWith('none://') ||
    url.startsWith('{')
  );
}

function mapAppUpdateRow(row: Record<string, any>): AppPatchUpdate {
  return {
    id: row.id,
    versionLabel: row.version_label ?? 'v1.0.1',
    title: row.title ?? 'Patch Update Available',
    message: row.message ?? '',
    downloadUrl:
      sanitizeRemoteHttpUrl(row.download_url) ?? DEFAULT_RELEASE_URL,
    createdAt: row.created_at ?? new Date().toISOString(),
  };
}

export async function fetchLatestAppUpdateRemote(): Promise<AppPatchUpdate | null> {
  const { data, error } = await supabase
    .from('app_updates')
    .select('*')
    .not('version_label', 'like', 'POPUP:%')
    .order('created_at', { ascending: false })
    .limit(5);

  if (error) {
    if (isSchemaMissingError(error)) return null;
    throw error;
  }
  const realUpdate = (data ?? []).find((row) => !isPopupUpdateRow(row));
  return realUpdate ? mapAppUpdateRow(realUpdate) : null;
}

export async function fetchAppUpdatesRemote(): Promise<AppPatchUpdate[]> {
  const { data, error } = await supabase
    .from('app_updates')
    .select('*')
    .not('version_label', 'like', 'POPUP:%')
    .order('created_at', { ascending: false })
    .limit(20);

  if (error) {
    if (isSchemaMissingError(error)) return [];
    throw error;
  }
  return (data ?? [])
    .filter((row) => !isPopupUpdateRow(row))
    .map(mapAppUpdateRow);
}

export async function publishAppUpdateRemote(input: {
  versionLabel: string;
  title: string;
  message: string;
  downloadUrl: string;
  userId: string;
}): Promise<AppPatchUpdate> {
  const rawDownloadUrl = input.downloadUrl.trim();
  const safeDownloadUrl = rawDownloadUrl
    ? sanitizeRemoteHttpUrl(rawDownloadUrl)
    : DEFAULT_RELEASE_URL;
  if (rawDownloadUrl && !safeDownloadUrl) {
    throw new Error('Download URL must be a valid http:// or https:// link.');
  }

  const { data, error } = await supabase
    .from('app_updates')
    .insert({
      version_label: input.versionLabel.trim() || 'v1.0.1',
      title: input.title.trim() || 'Patch Update Available',
      message: input.message.trim(),
      download_url: safeDownloadUrl ?? DEFAULT_RELEASE_URL,
      created_by: input.userId,
    })
    .select()
    .single();

  if (error) throw error;
  dispatchPushNotificationEvent('INSERT', 'app_updates', data);
  return mapAppUpdateRow(data);
}

export async function deleteAppUpdateRemote(updateId: string) {
  const { data, error } = await supabase
    .from('app_updates')
    .delete()
    .eq('id', updateId)
    .select('id')
    .maybeSingle();
  if (error) throw error;
  if (!data) {
    throw new Error('Patch update notice could not be deleted from database.');
  }
}

export function mapAppPopupRow(row: Record<string, any>): AdminPopupMessage {
  const sev = row.severity;
  const severity: AdminPopupSeverity =
    sev === 'urgent' || sev === 'important' ? sev : 'info';
  return {
    id: row.id,
    title: row.title ?? 'Announcement',
    message: row.message ?? '',
    severity,
    targetRoomId: row.target_room_id ?? undefined,
    targetUserId: row.target_user_id ?? undefined,
    actionLabel: row.action_label ?? undefined,
    actionUrl: sanitizeRemoteHttpUrl(row.action_url),
    imageUrl: sanitizeRemoteHttpUrl(row.image_url),
    imageStoragePath: row.image_storage_path ?? undefined,
    createdAt: row.created_at ?? new Date().toISOString(),
    source: 'popups',
  };
}

export function parseFallbackPopupRow(row: Record<string, any>): AdminPopupMessage | null {
  const rawLabel = String(row.version_label ?? '');
  if (!rawLabel.trim().toUpperCase().startsWith('POPUP:')) return null;
  const parts = rawLabel.split(':');
  const sevRaw = parts[1];
  const severity: AdminPopupSeverity =
    sevRaw === 'urgent' || sevRaw === 'important' ? sevRaw : 'info';
  const scope = parts[2] || 'ALL';
  const targetId = parts.slice(3).join(':').trim() || undefined;
  const rawDownload = String(row.download_url ?? '').trim();

  let actionUrl: string | undefined;
  let actionLabel: string | undefined;
  let imageUrl: string | undefined;
  let imageStoragePath: string | undefined;

  if (rawDownload.startsWith('{')) {
    try {
      const parsed = JSON.parse(rawDownload) as {
        u?: string;
        l?: string;
        img?: string;
        sp?: string;
      };
      if (parsed.u && !parsed.u.startsWith('none:')) {
        actionUrl = sanitizeRemoteHttpUrl(parsed.u);
      }
      if (parsed.l) actionLabel = parsed.l;
      if (parsed.img) imageUrl = sanitizeRemoteHttpUrl(parsed.img);
      if (parsed.sp) imageStoragePath = parsed.sp;
    } catch {
      // ignore malformed JSON
    }
  } else if (rawDownload && !rawDownload.startsWith('none:')) {
    actionUrl = sanitizeRemoteHttpUrl(rawDownload);
    if (actionUrl) actionLabel = 'Open Link';
  }

  return {
    id: row.id,
    title: row.title ?? 'Announcement',
    message: row.message ?? '',
    severity,
    targetRoomId: scope === 'ROOM' ? targetId : undefined,
    targetUserId: scope === 'USER' ? targetId : undefined,
    actionUrl,
    actionLabel: actionUrl ? actionLabel || 'Open Link' : undefined,
    imageUrl,
    imageStoragePath,
    createdAt: row.created_at ?? new Date().toISOString(),
    source: 'updates_fallback',
  };
}

export async function fetchAdminPopupsRemote(input: {
  userId: string;
  roomId?: string;
  isAdmin: boolean;
}): Promise<AdminPopupMessage[]> {
  const results: AdminPopupMessage[] = [];

  const { data: popupRows, error: popupErr } = await supabase
    .from('app_popups')
    .select('*')
    .order('created_at', { ascending: false })
    .limit(20);

  if (!popupErr && Array.isArray(popupRows)) {
    for (const row of popupRows) {
      results.push(mapAppPopupRow(row));
    }
  } else if (popupErr && !isSchemaMissingError(popupErr)) {
    throw popupErr;
  }

  const { data: fallbackRows, error: fallbackErr } = await supabase
    .from('app_updates')
    .select('*')
    .like('version_label', 'POPUP:%')
    .order('created_at', { ascending: false })
    .limit(20);

  if (!fallbackErr && Array.isArray(fallbackRows)) {
    for (const row of fallbackRows) {
      const parsed = parseFallbackPopupRow(row);
      if (!parsed) continue;
      const visible =
        input.isAdmin ||
        parsed.targetUserId === input.userId ||
        (!parsed.targetUserId &&
          (!parsed.targetRoomId || parsed.targetRoomId === input.roomId));
      if (visible) {
        results.push(parsed);
      }
    }
  }

  results.sort(
    (a, b) => new Date(b.createdAt).getTime() - new Date(a.createdAt).getTime()
  );
  return results;
}

export async function createAdminPopupRemote(input: {
  title: string;
  message: string;
  severity: AdminPopupSeverity;
  targetRoomId?: string;
  targetUserId?: string;
  actionLabel?: string;
  actionUrl?: string;
  imageUrl?: string;
  pickedImage?: PickedFilePayload;
  userId: string;
}): Promise<AdminPopupMessage> {
  const title = input.title.trim();
  const message = input.message.trim();
  if (!title) throw new Error('Popup title is required.');
  if (!message) throw new Error('Popup message is required.');

  const rawActionUrl = input.actionUrl?.trim();
  const actionUrl = sanitizeRemoteHttpUrl(rawActionUrl);
  if (rawActionUrl && !actionUrl) {
    throw new Error('Action URL must be a valid http:// or https:// link.');
  }

  const rawImageUrl = input.imageUrl?.trim();
  let imageUrl = sanitizeRemoteHttpUrl(rawImageUrl);
  if (rawImageUrl && !imageUrl) {
    throw new Error('Image URL must be a valid http:// or https:// link.');
  }
  let imageStoragePath: string | undefined;

  if (input.pickedImage) {
    const uploaded = await uploadAssetFileToStorage('POPUPS', input.pickedImage);
    imageUrl = sanitizeRemoteHttpUrl(uploaded.fileUrl) ?? uploaded.fileUrl;
    imageStoragePath = uploaded.storagePath;
  }

  const { data, error } = await supabase
    .from('app_popups')
    .insert({
      title,
      message,
      severity: input.severity,
      target_room_id: input.targetRoomId ?? null,
      target_user_id: input.targetUserId ?? null,
      action_label: input.actionLabel?.trim() || null,
      action_url: actionUrl ?? null,
      image_url: imageUrl ?? null,
      image_storage_path: imageStoragePath ?? null,
      created_by: input.userId,
    })
    .select()
    .single();

  if (!error && data) {
    const mapped = mapAppPopupRow(data);
    dispatchPushNotificationEvent('INSERT', 'app_popups', data);
    return mapped;
  }

  if (error && !isSchemaMissingError(error)) {
    throw error;
  }

  // Fallback seamlessly to app_updates if app_popups or image columns haven't been migrated yet
  const scope = input.targetUserId
    ? `USER:${input.targetUserId}`
    : input.targetRoomId
      ? `ROOM:${input.targetRoomId}`
      : 'ALL:';
  const fallbackLabel = `POPUP:${input.severity}:${scope}`;
  const packedMeta =
    imageUrl || input.actionLabel?.trim()
      ? JSON.stringify({
          u: actionUrl || undefined,
          l: input.actionLabel?.trim() || undefined,
          img: imageUrl,
          sp: imageStoragePath,
        })
      : actionUrl || 'none://popup';

  const { data: fbData, error: fbError } = await supabase
    .from('app_updates')
    .insert({
      version_label: fallbackLabel,
      title,
      message,
      download_url: packedMeta,
      created_by: input.userId,
    })
    .select()
    .single();

  if (fbError) throw fbError;
  dispatchPushNotificationEvent('INSERT', 'app_updates', fbData);
  return (
    parseFallbackPopupRow(fbData) ?? {
      id: fbData.id,
      title,
      message,
      severity: input.severity,
      targetRoomId: input.targetRoomId,
      targetUserId: input.targetUserId,
      imageUrl,
      imageStoragePath,
      createdAt: fbData.created_at ?? new Date().toISOString(),
      source: 'updates_fallback',
    }
  );
}

export async function deleteAdminPopupRemote(
  popupId: string,
  source?: 'popups' | 'updates_fallback',
  imageStoragePath?: string
) {
  const table = source === 'updates_fallback' ? 'app_updates' : 'app_popups';
  const { data, error } = await supabase
    .from(table)
    .delete()
    .eq('id', popupId)
    .select('id')
    .maybeSingle();

  if (error && isSchemaMissingError(error) && table === 'app_popups') {
    const { error: fbErr } = await supabase
      .from('app_updates')
      .delete()
      .eq('id', popupId);
    if (fbErr) throw fbErr;
    await deleteAssetFileFromStorage(imageStoragePath);
    return;
  }
  if (error) throw error;
  if (!data && source === undefined) {
    const { error: fbErr } = await supabase
      .from('app_updates')
      .delete()
      .eq('id', popupId);
    if (fbErr) throw fbErr;
  }
  await deleteAssetFileFromStorage(imageStoragePath);
}

export async function upsertDevicePushTokenRemote(input: {
  userId: string;
  roomId?: string;
  expoPushToken?: string | null;
  devicePushToken?: string | null;
  platform: string;
  appVersion: string;
}): Promise<void> {
  if (!input.expoPushToken && !input.devicePushToken) return;

  const { error } = await supabase.from('device_push_tokens').upsert(
    {
      user_id: input.userId,
      room_id: input.roomId ?? null,
      expo_push_token: input.expoPushToken ?? null,
      device_push_token: input.devicePushToken ?? null,
      platform: input.platform,
      app_version: input.appVersion,
      updated_at: new Date().toISOString(),
    },
    { onConflict: 'user_id,platform,device_push_token' }
  );

  if (error && !isSchemaMissingError(error)) {
    throw error;
  }
}

function mapRoomMessageRow(row: Record<string, any>): RoomMessage {
  return {
    id: String(row.id),
    roomId: String(row.room_id),
    senderId: String(row.sender_id),
    senderName: String(row.sender_name || 'Member'),
    senderRole:
      row.sender_role === 'admin' || row.sender_role === 'cr_faculty'
        ? row.sender_role
        : 'student',
    body: String(row.body || ''),
    createdAt: String(row.created_at || new Date().toISOString()),
  };
}

export async function fetchRoomMessagesRemote(
  roomId: string,
  limit = 120
): Promise<{ messages: RoomMessage[]; schemaReady: boolean }> {
  if (!roomId) return { messages: [], schemaReady: true };
  const { data, error } = await supabase
    .from('room_messages')
    .select('*')
    .eq('room_id', roomId)
    .order('created_at', { ascending: false })
    .limit(limit);

  if (error) {
    if (isSchemaMissingError(error)) {
      return { messages: [], schemaReady: false };
    }
    throw error;
  }
  const rows = (data ?? []).map(mapRoomMessageRow).reverse();
  return { messages: rows, schemaReady: true };
}

export async function sendRoomMessageRemote(input: {
  roomId: string;
  senderId: string;
  senderName: string;
  senderRole: UserRole;
  body: string;
}): Promise<RoomMessage> {
  const cleanBody = input.body.trim();
  if (!cleanBody) {
    throw new Error('Message cannot be empty.');
  }
  if (cleanBody.length > 2000) {
    throw new Error('Message must be 2000 characters or less.');
  }

  const { data, error } = await supabase
    .from('room_messages')
    .insert({
      room_id: input.roomId,
      sender_id: input.senderId,
      sender_name: input.senderName.trim() || 'Student',
      sender_role: input.senderRole,
      body: cleanBody,
    })
    .select()
    .single();

  if (error) {
    if (isSchemaMissingError(error)) {
      throw new Error(
        'Room chat table is not installed in Supabase yet. Run upgrade_v25.sql in SQL Editor.'
      );
    }
    throw error;
  }

  return mapRoomMessageRow(data);
}

export async function deleteRoomMessageRemote(
  messageId: string
): Promise<void> {
  const { error } = await supabase
    .from('room_messages')
    .delete()
    .eq('id', messageId);
  if (error && !isSchemaMissingError(error)) {
    throw error;
  }
}

export async function resetRoomMessagesRemote(
  roomId: string
): Promise<number> {
  if (!roomId) return 0;
  const { data, error } = await supabase
    .from('room_messages')
    .delete()
    .eq('room_id', roomId)
    .select('id');
  if (error) {
    if (isSchemaMissingError(error)) return 0;
    throw error;
  }
  return Array.isArray(data) ? data.length : 0;
}
