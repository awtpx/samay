// Supabase Edge Function: sync-push-dispatch
// Sends WhatsApp-style high-priority Direct FCM HTTP v1 pushes (with both notification + data payloads)
// whenever deadlines, assets, room_subjects, app_updates, app_popups, room_messages, or dm_messages change.

import { createClient } from 'https://esm.sh/@supabase/supabase-js@2';

const corsHeaders = {
  'Access-Control-Allow-Origin': '*',
  'Access-Control-Allow-Headers':
    'authorization, x-client-info, apikey, content-type, x-webhook-secret',
};

function jsonResponse(
  payload: Record<string, unknown>,
  status = 200
): Response {
  return new Response(JSON.stringify(payload), {
    status,
    headers: { ...corsHeaders, 'Content-Type': 'application/json' },
  });
}

function safeEqual(a: string, b: string): boolean {
  if (a.length === 0 || a.length !== b.length) return false;
  let diff = 0;
  for (let i = 0; i < a.length; i += 1) {
    diff |= a.charCodeAt(i) ^ b.charCodeAt(i);
  }
  return diff === 0;
}

function sanitizeHttpUrl(raw: unknown): string {
  const value = String(raw ?? '').trim();
  if (!value) return '';
  try {
    const parsed = new URL(value);
    if (parsed.protocol === 'https:' || parsed.protocol === 'http:') {
      return parsed.toString();
    }
  } catch {
    // Ignore malformed or non-HTTP(S) URLs
  }
  return '';
}

interface WebhookPayload {
  type?: 'INSERT' | 'UPDATE' | 'DELETE';
  eventType?: 'INSERT' | 'UPDATE' | 'DELETE';
  table?: string;
  schema?: string;
  record?: Record<string, any> | null;
  old_record?: Record<string, any> | null;
  name?: string;
}

interface FirebaseServiceAccount {
  project_id: string;
  client_email: string;
  private_key: string;
}

function base64UrlEncode(input: Uint8Array | string): string {
  const bytes =
    typeof input === 'string' ? new TextEncoder().encode(input) : input;
  let binary = '';
  for (let i = 0; i < bytes.length; i += 1) {
    binary += String.fromCharCode(bytes[i]);
  }
  return btoa(binary)
    .replace(/\+/g, '-')
    .replace(/\//g, '_')
    .replace(/=+$/g, '');
}

async function getFcmAccessToken(
  sa: FirebaseServiceAccount
): Promise<string> {
  const pem = sa.private_key
    .replace(/-----BEGIN PRIVATE KEY-----/g, '')
    .replace(/-----END PRIVATE KEY-----/g, '')
    .replace(/\\n/g, '')
    .replace(/\s+/g, '');

  const rawBinary = atob(pem);
  const keyBytes = new Uint8Array(rawBinary.length);
  for (let i = 0; i < rawBinary.length; i += 1) {
    keyBytes[i] = rawBinary.charCodeAt(i);
  }

  const cryptoKey = await crypto.subtle.importKey(
    'pkcs8',
    keyBytes,
    { name: 'RSASSA-PKCS1-v1_5', hash: 'SHA-256' },
    false,
    ['sign']
  );

  const now = Math.floor(Date.now() / 1000);
  const header = base64UrlEncode(JSON.stringify({ alg: 'RS256', typ: 'JWT' }));
  const claimSet = base64UrlEncode(
    JSON.stringify({
      iss: sa.client_email,
      scope: 'https://www.googleapis.com/auth/firebase.messaging',
      aud: 'https://oauth2.googleapis.com/token',
      iat: now,
      exp: now + 3600,
    })
  );

  const unsignedJwt = `${header}.${claimSet}`;
  const signature = await crypto.subtle.sign(
    'RSASSA-PKCS1-v1_5',
    cryptoKey,
    new TextEncoder().encode(unsignedJwt)
  );
  const signedJwt = `${unsignedJwt}.${base64UrlEncode(
    new Uint8Array(signature)
  )}`;

  const tokenRes = await fetch('https://oauth2.googleapis.com/token', {
    method: 'POST',
    headers: { 'Content-Type': 'application/x-www-form-urlencoded' },
    body: new URLSearchParams({
      grant_type: 'urn:ietf:params:oauth:grant-type:jwt-bearer',
      assertion: signedJwt,
    }),
  });

  if (!tokenRes.ok) {
    const errText = await tokenRes.text();
    throw new Error(`FCM OAuth token exchange failed: ${errText}`);
  }

  const tokenJson = (await tokenRes.json()) as { access_token?: string };
  if (!tokenJson.access_token) {
    throw new Error('Missing access_token in Google OAuth response');
  }
  return tokenJson.access_token;
}

const ALLOWED_WEBHOOK_TABLES = new Set([
  'deadlines',
  'assets',
  'room_subjects',
  'app_updates',
  'app_popups',
  'room_messages',
  'dm_messages',
]);

const DISPATCH_DEDUPE_TTL_MS = 20_000;
const recentDispatchCache = new Map<string, number>();

function isDuplicateDispatch(key: string): boolean {
  const now = Date.now();
  const prev = recentDispatchCache.get(key);
  if (typeof prev === 'number' && now - prev < DISPATCH_DEDUPE_TTL_MS) {
    return true;
  }
  recentDispatchCache.set(key, now);
  if (recentDispatchCache.size > 200) {
    for (const [k, ts] of recentDispatchCache) {
      if (now - ts >= DISPATCH_DEDUPE_TTL_MS) {
        recentDispatchCache.delete(k);
      }
    }
  }
  return false;
}

Deno.serve(async (req) => {
  if (req.method === 'OPTIONS') {
    return new Response('ok', { headers: corsHeaders });
  }

  try {
    const payload = ((await req.json().catch(() => ({}))) ??
      {}) as WebhookPayload;

    const firebaseSaRaw = Deno.env.get('FIREBASE_SERVICE_ACCOUNT_JSON') ?? '';
    let serviceAccount: FirebaseServiceAccount | null = null;
    if (firebaseSaRaw.trim()) {
      try {
        serviceAccount = JSON.parse(firebaseSaRaw) as FirebaseServiceAccount;
      } catch {
        serviceAccount = null;
      }
    }

    if (!payload.table && !payload.record) {
      return jsonResponse({
        ok: true,
        function: 'sync-push-dispatch',
        fcmConfigured: Boolean(serviceAccount?.private_key),
        message: 'Samay background sync dispatcher is ready.',
      });
    }

    const supabaseUrl = Deno.env.get('SUPABASE_URL') ?? '';
    const serviceRoleKey = Deno.env.get('SUPABASE_SERVICE_ROLE_KEY') ?? '';
    if (!supabaseUrl || !serviceRoleKey) {
      return jsonResponse({ error: 'Missing Supabase server credentials' }, 500);
    }

    const adminClient = createClient(supabaseUrl, serviceRoleKey);

    const eventType = payload.type ?? payload.eventType ?? 'UPDATE';
    let record = payload.record ?? null;
    const table = String(payload.table ?? '').trim();

    if (!record || eventType === 'DELETE') {
      return jsonResponse({ ok: true, skipped: true });
    }
    if (
      (table === 'dm_messages' || table === 'room_messages') &&
      (eventType !== 'INSERT' || record.is_deleted === true)
    ) {
      return jsonResponse({ ok: true, skipped: true });
    }

    const webhookSecret = Deno.env.get('PUSH_WEBHOOK_SECRET')?.trim() ?? '';
    const providedWebhookSecret =
      req.headers.get('x-webhook-secret')?.trim() ?? '';
    const authHeader = req.headers.get('authorization') ?? '';
    const bearerMatch = authHeader.match(/^Bearer\s+(.+)$/i);
    const bearerToken = bearerMatch?.[1]?.trim() ?? '';
    const looksLikeJwt = bearerToken.split('.').length === 3;

    let callerRole: 'system' | 'admin' | 'cr_faculty' | 'student' | null = null;
    let callerUserId: string | null = null;
    let callerRoomId: string | null = null;

    if (webhookSecret && safeEqual(providedWebhookSecret, webhookSecret)) {
      callerRole = 'system';
    } else if (bearerToken && safeEqual(bearerToken, serviceRoleKey)) {
      callerRole = 'system';
    } else if (looksLikeJwt) {
      const { data: userData, error: userErr } = await adminClient.auth.getUser(
        bearerToken
      );
      if (!userErr && userData?.user) {
        callerUserId = userData.user.id;
        const { data: callerProfile, error: profileErr } = await adminClient
          .from('profiles')
          .select('role, room_id')
          .eq('id', userData.user.id)
          .maybeSingle();

        if (profileErr) throw profileErr;

        const isChatTable = table === 'room_messages' || table === 'dm_messages';
        if (
          !callerProfile ||
          (!isChatTable &&
            callerProfile.role !== 'admin' &&
            callerProfile.role !== 'cr_faculty')
        ) {
          return jsonResponse(
            { error: 'Forbidden: insufficient privileges' },
            403
          );
        }

        callerRole = callerProfile.role;
        callerRoomId = callerProfile.room_id ?? null;

        // Verify chat sender directly from Postgres so no member can spoof pushes
        if (isChatTable) {
          const recId = typeof record.id === 'string' ? record.id.trim() : '';
          if (!recId) {
            return jsonResponse({ error: 'Missing message record id' }, 400);
          }
          const { data: dbMsg, error: msgErr } = await adminClient
            .from(table)
            .select('*')
            .eq('id', recId)
            .maybeSingle();
          if (msgErr || !dbMsg || String(dbMsg.sender_id ?? '') !== callerUserId) {
            return jsonResponse({ error: 'Forbidden: sender verification failed' }, 403);
          }
          record = dbMsg;
        }
      }
    }

    if (!callerRole) {
      const recordId =
        typeof record.id === 'string' ? record.id.trim() : '';
      if (!ALLOWED_WEBHOOK_TABLES.has(table) || !recordId) {
        return jsonResponse({ error: 'Unauthorized' }, 401);
      }

      const { data: dbRecord, error: dbErr } = await adminClient
        .from(table)
        .select('*')
        .eq('id', recordId)
        .maybeSingle();

      if (dbErr || !dbRecord) {
        return jsonResponse({ error: 'Unauthorized: record verification failed' }, 401);
      }

      if (eventType === 'INSERT' && dbRecord.created_at) {
        const ageMs = Date.now() - Date.parse(String(dbRecord.created_at));
        if (Number.isFinite(ageMs) && ageMs > 15 * 60 * 1000) {
          return jsonResponse({ error: 'Unauthorized: stale webhook record' }, 401);
        }
      } else if (eventType === 'UPDATE') {
        const oldRecord = payload.old_record ?? null;
        if (
          !oldRecord ||
          String(oldRecord.id ?? '').trim() !== recordId ||
          JSON.stringify(oldRecord) === JSON.stringify(dbRecord)
        ) {
          return jsonResponse({ error: 'Unauthorized: unverified update webhook' }, 401);
        }
      }

      record = dbRecord;
      callerRole = 'system';
    }

    const dedupeFingerprint = `${table}:${eventType}:${String(record.id ?? '')}:${String(
      record.updated_at ?? record.due_at ?? record.created_at ?? record.title ?? ''
    )}`;
    if (isDuplicateDispatch(dedupeFingerprint)) {
      return jsonResponse({
        ok: true,
        skipped: true,
        reason: 'duplicate_dispatch_cooldown',
      });
    }

    const rawVersionLabel = String(record.version_label ?? '').trim();
    const rawDownloadUrl = String(record.download_url ?? '').trim();
    const safeDownloadUrl = sanitizeHttpUrl(rawDownloadUrl);
    const isFallbackPopup =
      rawVersionLabel.toUpperCase().startsWith('POPUP:') ||
      rawDownloadUrl.startsWith('none://') ||
      rawDownloadUrl.startsWith('{');
    const isAnnouncementRecord =
      table === 'app_popups' ||
      isFallbackPopup ||
      ('severity' in record && !('version_label' in record));

    let popupTargetUserId: string | null = record.target_user_id ?? null;
    let popupTargetRoomId: string | null = record.target_room_id ?? null;
    let popupSeverity = String(record.severity ?? 'info').toLowerCase();
    let popupActionLabel = String(record.action_label ?? '').trim();
    let popupActionUrl = String(record.action_url ?? '').trim();
    let popupImageUrl = String(record.image_url ?? '').trim();

    if (rawVersionLabel.toUpperCase().startsWith('POPUP:')) {
      const parts = rawVersionLabel.split(':');
      popupSeverity = (parts[1] || 'info').toLowerCase();
      const scope = (parts[2] || 'ALL').toUpperCase();
      const targetId = parts.slice(3).join(':').trim() || null;
      popupTargetUserId = scope === 'USER' ? targetId : null;
      popupTargetRoomId = scope === 'ROOM' ? targetId : null;
    }

    if (isFallbackPopup && rawDownloadUrl.startsWith('{')) {
      try {
        const parsedMeta = JSON.parse(rawDownloadUrl) as {
          u?: string;
          l?: string;
          img?: string;
        };
        if (parsedMeta.u && !parsedMeta.u.startsWith('none:')) {
          popupActionUrl = parsedMeta.u;
        }
        if (parsedMeta.l) popupActionLabel = parsedMeta.l;
        if (parsedMeta.img) popupImageUrl = parsedMeta.img;
      } catch {
        // ignore malformed fallback JSON
      }
    } else if (
      isFallbackPopup &&
      rawDownloadUrl &&
      !rawDownloadUrl.startsWith('none:')
    ) {
      const safeFallbackUrl = sanitizeHttpUrl(rawDownloadUrl);
      if (safeFallbackUrl) {
        popupActionUrl = safeFallbackUrl;
        popupActionLabel = popupActionLabel || 'Open Link';
      }
    }

    popupActionUrl = sanitizeHttpUrl(popupActionUrl);
    popupImageUrl = sanitizeHttpUrl(popupImageUrl);
    if (!popupActionUrl) {
      popupActionLabel = '';
    }

    if (callerRole === 'cr_faculty') {
      if (table === 'app_updates') {
        return jsonResponse(
          { error: 'Forbidden: CR/Faculty cannot dispatch app updates' },
          403
        );
      }
      if (!callerRoomId && table !== 'dm_messages') {
        return jsonResponse(
          { error: 'Forbidden: CR/Faculty is not assigned to a room' },
          403
        );
      }
      if (popupTargetUserId) {
        return jsonResponse(
          { error: 'Forbidden: CR/Faculty cannot target individual users' },
          403
        );
      }
      if (table === 'app_popups' || isAnnouncementRecord) {
        if (!popupTargetRoomId || popupTargetRoomId !== callerRoomId) {
          return jsonResponse(
            {
              error:
                'Forbidden: CR/Faculty can only dispatch announcements to their own room',
            },
            403
          );
        }
      } else if (table !== 'dm_messages') {
        const recordRoomId =
          typeof record.room_id === 'string' ? record.room_id.trim() : '';
        if (
          !recordRoomId ||
          recordRoomId !== callerRoomId ||
          (popupTargetRoomId && popupTargetRoomId !== callerRoomId)
        ) {
          return jsonResponse(
            {
              error:
                'Forbidden: CR/Faculty can only dispatch pushes for their own room',
            },
            403
          );
        }
      }
    }

    // Resolve recipient scope for DMs and Room Chats
    let dmRecipientId: string | null = null;
    let dmSenderName = 'Class Member';
    let excludeUserId: string | null = null;

    if (table === 'dm_messages') {
      const convId = String(record.conversation_id ?? '').trim();
      const senderId = String(record.sender_id ?? '').trim();
      if (!convId || !senderId) {
        return jsonResponse({ ok: true, skipped: true });
      }
      const { data: convRow } = await adminClient
        .from('dm_conversations')
        .select('user_low, user_high')
        .eq('id', convId)
        .maybeSingle();
      if (!convRow) {
        return jsonResponse({ ok: true, skipped: true });
      }
      dmRecipientId =
        convRow.user_low === senderId
          ? String(convRow.user_high)
          : String(convRow.user_low);

      const { data: senderProfile } = await adminClient
        .from('profiles')
        .select('full_name')
        .eq('id', senderId)
        .maybeSingle();
      if (senderProfile?.full_name) {
        dmSenderName = String(senderProfile.full_name).trim();
      }
    } else if (table === 'room_messages') {
      excludeUserId = String(record.sender_id ?? '').trim() || null;
    }

    let tokenQuery = adminClient
      .from('device_push_tokens')
      .select('device_push_token, expo_push_token, user_id, room_id, app_version');

    if (dmRecipientId) {
      tokenQuery = tokenQuery.eq('user_id', dmRecipientId);
    } else if (popupTargetUserId) {
      tokenQuery = tokenQuery.eq('user_id', popupTargetUserId);
    } else if (popupTargetRoomId) {
      tokenQuery = tokenQuery.or(`room_id.eq.${popupTargetRoomId},room_id.is.null`);
    } else if (record.room_id && table !== 'app_updates' && table !== 'app_popups') {
      tokenQuery = tokenQuery.or(`room_id.eq.${record.room_id},room_id.is.null`);
    }

    const { data: rawTokenRows, error: tokenErr } = await tokenQuery;
    if (tokenErr) throw tokenErr;

    const tokenRows = (rawTokenRows ?? []).filter((r: { user_id?: string | null }) =>
      excludeUserId ? r.user_id !== excludeUserId : true
    );

    const resolveSoundChannel = (soundId: unknown): string => {
      const normalized = String(soundId ?? '').trim();
      if (normalized === 'silent') return 'deadline-alerts-silent';
      if (normalized === 'default') return 'deadline-alerts';
      if (normalized.endsWith('_bell')) return 'deadline-alerts-bell';
      if (normalized.endsWith('_pulse')) return 'deadline-alerts-pulse';
      if (normalized.endsWith('_soft')) return 'deadline-alerts-soft';
      return 'deadline-alerts-chime';
    };

    const userSoundChannelMap = new Map<string, string>();
    const targetUserIds = Array.from(
      new Set(
        tokenRows
          .map((r: { user_id?: string | null }) => r.user_id)
          .filter((id): id is string => typeof id === 'string' && id.trim().length > 0)
      )
    );
    if (targetUserIds.length > 0) {
      try {
        const { data: prefRows } = await adminClient
          .from('profiles')
          .select('id, reminder_prefs')
          .in('id', targetUserIds);
        for (const p of prefRows ?? []) {
          const sound = (p as { reminder_prefs?: { notificationSound?: string } | null })
            ?.reminder_prefs?.notificationSound;
          userSoundChannelMap.set(String((p as { id: string }).id), resolveSoundChannel(sound));
        }
      } catch {
        // fallback cleanly to default chime channel
      }
    }

    const forcedTableChannel =
      table === 'dm_messages'
        ? 'dm-messages'
        : table === 'room_messages'
          ? 'room-messages'
          : table === 'app_updates'
            ? 'app-updates'
            : null;

    const fcmChannelByToken = new Map<string, { channelId: string; explicitHint: boolean }>();
    for (const row of tokenRows as {
      device_push_token?: string | null;
      user_id?: string | null;
      app_version?: string | null;
    }[]) {
      const tok = typeof row.device_push_token === 'string' ? row.device_push_token.trim() : '';
      if (tok.length <= 20) continue;
      const versionRaw = typeof row.app_version === 'string' ? row.app_version.trim() : '';
      const rawHint = versionRaw.includes('|') ? versionRaw.split('|')[1]?.trim() ?? '' : '';
      const validHint = /^deadline-alerts(?:-[a-z0-9_-]{1,48})?$/i.test(rawHint) ? rawHint : '';
      const resolvedChannel =
        forcedTableChannel ||
        validHint ||
        (row.user_id ? userSoundChannelMap.get(row.user_id) : undefined) ||
        'deadline-alerts-chime';
      const prev = fcmChannelByToken.get(tok);
      if (!prev || (!prev.explicitHint && Boolean(validHint))) {
        fcmChannelByToken.set(tok, {
          channelId: resolvedChannel,
          explicitHint: Boolean(validHint),
        });
      }
    }

    const fcmTargets = Array.from(fcmChannelByToken.entries()).map(([token, cfg]) => ({
      token,
      channelId: cfg.channelId,
    }));

    const expoTokens = Array.from(
      new Set(
        tokenRows
          .filter((r: { device_push_token?: string | null }) => !r.device_push_token)
          .map((r: { expo_push_token?: string | null }) => r.expo_push_token)
          .filter(
            (t): t is string =>
              typeof t === 'string' && t.startsWith('ExponentPushToken')
          )
      )
    );

    if (fcmTargets.length === 0 && expoTokens.length === 0) {
      return new Response(
        JSON.stringify({ ok: true, sentFcm: 0, sentExpo: 0 }),
        { headers: { ...corsHeaders, 'Content-Type': 'application/json' } }
      );
    }

    let title = 'Samay Updated';
    let body = 'New class updates were synced in the background.';

    if (table === 'deadlines') {
      const code = record.course_code || 'COURSE';
      title =
        eventType === 'UPDATE'
          ? `Deadline Updated: ${code}`
          : `New ${record.task_type || 'Deadline'}: ${code}`;
      body = `"${record.title}" — ${record.submission_mode || 'Check details in app'}.`;
    } else if (table === 'assets') {
      const code = record.course_code || 'COURSE';
      let recentCount = 1;
      try {
        const cooldownSince = new Date(Date.now() - 10 * 60 * 1000).toISOString();
        let batchQuery = adminClient
          .from('assets')
          .select('id', { count: 'exact', head: true })
          .gte('created_at', cooldownSince);
        if (record.room_id) {
          batchQuery = batchQuery.eq('room_id', record.room_id);
        }
        const { count } = await batchQuery;
        if (typeof count === 'number' && count > 1) {
          recentCount = count;
        }
      } catch {
        // fallback to single upload message
      }

      if (recentCount > 2) {
        return new Response(
          JSON.stringify({
            ok: true,
            skipped: true,
            reason: 'asset_batch_cooldown_10m',
            recentCount,
          }),
          { headers: { ...corsHeaders, 'Content-Type': 'application/json' } }
        );
      }

      if (recentCount > 1) {
        title = `${recentCount} New ${code} Files Uploaded`;
        body = `Latest: "${record.title}" (${record.category || 'File'}) — grouped during 10m cooldown.`;
      } else {
        title = `New Resource: ${code}`;
        body = `"${record.title}" (${record.category || 'File'}) uploaded.`;
      }
    } else if (table === 'dm_messages') {
      title = dmSenderName;
      body = String(record.body ?? '').trim().slice(0, 180) || 'Sent a direct message';
    } else if (table === 'room_messages') {
      const senderName = String(record.sender_name ?? '').trim() || 'Class Member';
      title = `${senderName} • Room Chat`;
      body = String(record.body ?? '').trim().slice(0, 180) || 'New message in Room Chat';
    } else if (isAnnouncementRecord) {
      const rawTitle = String(record.title ?? '').trim() || 'Samay Announcement';
      title =
        popupSeverity === 'urgent'
          ? `Urgent Notice: ${rawTitle}`
          : popupSeverity === 'important'
            ? `Important: ${rawTitle}`
            : rawTitle;
      body =
        String(record.message ?? '').trim() ||
        'Open Samay to read this announcement.';
    } else if (table === 'app_updates') {
      title = `App Update ${rawVersionLabel}: ${record.title ?? 'New Patch'}`;
      body = record.message || 'Tap to download the latest APK release.';
    } else if (table === 'room_subjects') {
      title = `Course Updated: ${record.course_code ?? ''}`;
      body = `${record.subject ?? 'Course details'} updated.`;
    }

    const dueAtMs =
      table === 'deadlines' && record.due_at
        ? Number.isFinite(Date.parse(String(record.due_at)))
          ? Date.parse(String(record.due_at))
          : 0
        : 0;
    const canonicalDedupeKey =
      table === 'deadlines'
        ? `${String(record.id ?? '')}:${dueAtMs}:${String(record.title ?? '')}`
        : table === 'assets'
          ? `asset:${String(record.id ?? '')}`
          : table === 'dm_messages'
            ? `dm:${String(record.conversation_id ?? '')}:${String(record.created_at ?? record.id ?? '')}`
            : table === 'room_messages'
              ? `room-msg:${String(record.id ?? '')}`
              : isAnnouncementRecord
                ? `admin-popup:${String(record.id ?? '')}`
                : table === 'app_updates'
                  ? `app-update:${String(record.id ?? '')}`
                  : `${table}:${String(record.id ?? '')}`;

    const kind =
      table === 'dm_messages'
        ? 'dm-message'
        : table === 'room_messages'
          ? 'room-message'
          : isAnnouncementRecord
            ? 'admin-popup'
            : table === 'app_updates'
              ? 'app-update'
              : 'deadline-event';

    const innerBodyData = isAnnouncementRecord
      ? {
          syncRequired: true,
          table: 'app_popups',
          eventType,
          recordId: record.id ?? '',
          popupId: record.id ?? '',
          kind: 'admin-popup',
          dedupeKey: canonicalDedupeKey,
          severity: popupSeverity,
          popupTitle: String(record.title ?? '').trim() || 'Samay Announcement',
          popupMessage: body,
          actionLabel: popupActionLabel,
          actionUrl: popupActionUrl,
          imageUrl: popupImageUrl,
          title,
          message: body,
        }
      : {
          syncRequired: true,
          table,
          eventType,
          recordId: record.id ?? '',
          kind,
          dedupeKey: canonicalDedupeKey,
          dueAtMs,
          senderId: record.sender_id ? String(record.sender_id) : undefined,
          conversationId: record.conversation_id
            ? String(record.conversation_id)
            : undefined,
          roomId: record.room_id ? String(record.room_id) : undefined,
          deadlineTitle: table === 'deadlines' ? String(record.title ?? '') : undefined,
          versionLabel: rawVersionLabel,
          downloadUrl: safeDownloadUrl,
          title,
          message: body,
        };

    let sentFcm = 0;
    const staleTokens: string[] = [];
    let lastFcmError: string | null = null;

    if (fcmTargets.length > 0 && serviceAccount?.private_key) {
      const accessToken = await getFcmAccessToken(serviceAccount);
      const projectId = serviceAccount.project_id || 'samay-78a44';
      const fcmEndpoint = `https://fcm.googleapis.com/v1/projects/${projectId}/messages:send`;

      for (let i = 0; i < fcmTargets.length; i += 40) {
        const tokenBatch = fcmTargets.slice(i, i + 40);
        await Promise.all(
          tokenBatch.map(async ({ token, channelId }) => {
            const res = await fetch(fcmEndpoint, {
              method: 'POST',
              headers: {
                Authorization: `Bearer ${accessToken}`,
                'Content-Type': 'application/json',
              },
              body: JSON.stringify({
                message: {
                  token,
                  notification: {
                    title: String(title),
                    body: String(body),
                  },
                  android: {
                    priority: 'HIGH',
                    ttl: '86400s',
                    notification: {
                      channel_id: channelId,
                      tag: canonicalDedupeKey,
                      color: '#0C2F7B',
                      click_action: 'FLUTTER_NOTIFICATION_CLICK',
                    },
                  },
                  data: {
                    title: String(title),
                    message: String(body),
                    channelId,
                    tag: canonicalDedupeKey,
                    dedupeKey: canonicalDedupeKey,
                    vibrate: channelId === 'deadline-alerts-silent' ? 'false' : 'true',
                    color: '#0C2F7B',
                    kind: String(kind),
                    table: String(innerBodyData.table),
                    recordId: String(innerBodyData.recordId ?? ''),
                    senderId: String(record.sender_id ?? ''),
                    conversationId: String(record.conversation_id ?? ''),
                    roomId: String(record.room_id ?? ''),
                    body: JSON.stringify(innerBodyData),
                  },
                },
              }),
            });

            if (res.ok) {
              sentFcm += 1;
            } else {
              const errBody = await res.text().catch(() => '');
              if (errBody.includes('UNREGISTERED')) {
                staleTokens.push(token);
              } else if (!lastFcmError) {
                lastFcmError = `HTTP ${res.status}: ${errBody.slice(0, 180)}`;
              }
            }
          })
        );
      }

      if (staleTokens.length > 0) {
        await adminClient
          .from('device_push_tokens')
          .delete()
          .in('device_push_token', staleTokens);
      }
    }

    let sentExpo = 0;
    if (expoTokens.length > 0) {
      const expoMessages = expoTokens.map((to) => ({
        to,
        sound: 'default',
        priority: 'high',
        channelId: forcedTableChannel || 'deadline-alerts',
        title,
        body,
        _contentAvailable: true,
        data: innerBodyData,
      }));

      for (let i = 0; i < expoMessages.length; i += 100) {
        await fetch('https://exp.host/--/api/v2/push/send', {
          method: 'POST',
          headers: {
            Accept: 'application/json',
            'Content-Type': 'application/json',
          },
          body: JSON.stringify(expoMessages.slice(i, i + 100)),
        });
      }
      sentExpo = expoMessages.length;
    }

    return new Response(
      JSON.stringify({
        ok: true,
        sentFcm,
        sentExpo,
        cleanedStale: staleTokens.length,
        fcmConfigured: Boolean(serviceAccount?.private_key),
        ...(lastFcmError ? { lastFcmError } : {}),
      }),
      { headers: { ...corsHeaders, 'Content-Type': 'application/json' } }
    );
  } catch (err) {
    return new Response(
      JSON.stringify({ error: String(err) }),
      {
        status: 500,
        headers: { ...corsHeaders, 'Content-Type': 'application/json' },
      }
    );
  }
});
