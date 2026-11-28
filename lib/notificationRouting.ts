import {
  AdminPopupMessage,
  AdminPopupSeverity,
  AppPatchUpdate,
} from '@/constants/mockData';

export type NotificationTapAction =
  | { type: 'admin-popup'; popup: AdminPopupMessage }
  | { type: 'app-update'; update: AppPatchUpdate }
  | { type: 'none' };

function cleanString(value: unknown): string {
  return typeof value === 'string' ? value.trim() : '';
}

function sanitizeExternalHttpUrl(value: unknown): string | undefined {
  const cleaned = cleanString(value);
  if (
    !cleaned ||
    cleaned.toLowerCase().startsWith('none:') ||
    /[\u0000-\u001F\u007F]/.test(cleaned) ||
    !/^https?:\/\//i.test(cleaned)
  ) {
    return undefined;
  }
  try {
    const parsed = new URL(cleaned);
    if (parsed.protocol === 'http:' || parsed.protocol === 'https:') {
      return parsed.toString();
    }
  } catch {
    // Reject malformed URLs
  }
  return undefined;
}

function normalizeSeverity(value: unknown): AdminPopupSeverity {
  const s = cleanString(value).toLowerCase();
  if (s === 'urgent' || s === 'important') return s;
  return 'info';
}

function stripLegacyPopupTitlePrefix(rawTitle: string): string {
  const cleaned = rawTitle.trim();
  if (!cleaned) return 'Samay Announcement';
  const match = cleaned.match(/^App Update POPUP:[^:]+:(?:[^:]*:)+\s*(.+)$/i);
  if (match && match[1]) {
    return match[1].trim() || 'Samay Announcement';
  }
  return cleaned;
}

function parsePopupVersionParts(versionLabel: string): {
  severity: AdminPopupSeverity;
  targetRoomId?: string;
  targetUserId?: string;
} {
  const parts = versionLabel.trim().split(':');
  const severity = normalizeSeverity(parts[1]);
  const scope = (parts[2] || 'ALL').toUpperCase();
  const targetId = parts.slice(3).join(':').trim() || undefined;
  return {
    severity,
    targetRoomId: scope === 'ROOM' ? targetId : undefined,
    targetUserId: scope === 'USER' ? targetId : undefined,
  };
}

function parsePackedActionMeta(rawDownloadUrl: string): {
  actionUrl?: string;
  actionLabel?: string;
  imageUrl?: string;
  imageStoragePath?: string;
} {
  const trimmed = rawDownloadUrl.trim();
  if (!trimmed || trimmed.startsWith('none:')) {
    return {};
  }
  if (trimmed.startsWith('{')) {
    try {
      const parsed = JSON.parse(trimmed) as {
        u?: string;
        l?: string;
        img?: string;
        sp?: string;
      };
      return {
        actionUrl: sanitizeExternalHttpUrl(parsed.u),
        actionLabel: parsed.l || undefined,
        imageUrl: parsed.img || undefined,
        imageStoragePath: parsed.sp || undefined,
      };
    } catch {
      return {};
    }
  }
  const safeActionUrl = sanitizeExternalHttpUrl(trimmed);
  return {
    actionUrl: safeActionUrl,
    actionLabel: safeActionUrl ? 'Open Link' : undefined,
  };
}

/**
 * Unwraps nested FCM `data.body` JSON payloads so top-level fields and
 * `innerBodyData` fields are uniformly readable regardless of delivery channel.
 */
export function unwrapNotificationData(
  rawData?: Record<string, unknown> | null
): Record<string, unknown> | null {
  if (!rawData || typeof rawData !== 'object') return null;

  const rawBody = rawData.body;
  if (typeof rawBody === 'string' && rawBody.trim().startsWith('{')) {
    try {
      const parsed = JSON.parse(rawBody);
      if (parsed && typeof parsed === 'object' && !Array.isArray(parsed)) {
        return {
          ...rawData,
          ...(parsed as Record<string, unknown>),
        };
      }
    } catch {
      // Ignore non-JSON body text
    }
  }

  return rawData;
}

export function isAnnouncementNotificationPayload(
  data?: Record<string, unknown> | null
): boolean {
  if (!data) return false;

  const kind = cleanString(data.kind).toLowerCase();
  const table = cleanString(data.table).toLowerCase();
  const versionLabel = cleanString(
    data.versionLabel ?? data.version_label
  ).toUpperCase();
  const downloadUrl = cleanString(
    data.downloadUrl ?? data.download_url
  ).toLowerCase();
  const title = cleanString(data.title);
  const severity = cleanString(data.severity).toLowerCase();
  const popupId = cleanString(data.popupId);

  return (
    kind === 'admin-popup' ||
    table === 'app_popups' ||
    Boolean(popupId) ||
    severity === 'info' ||
    severity === 'important' ||
    severity === 'urgent' ||
    versionLabel.startsWith('POPUP:') ||
    downloadUrl.startsWith('none://') ||
    downloadUrl.startsWith('{') ||
    /^App Update POPUP:/i.test(title)
  );
}

export function resolveNotificationTapAction(
  rawData?: Record<string, unknown> | null
): NotificationTapAction {
  const data = unwrapNotificationData(rawData);
  if (!data) return { type: 'none' };

  if (isAnnouncementNotificationPayload(data)) {
    const versionLabel = cleanString(data.versionLabel ?? data.version_label);
    const parsedVersion = versionLabel.toUpperCase().startsWith('POPUP:')
      ? parsePopupVersionParts(versionLabel)
      : { severity: 'info' as AdminPopupSeverity };

    const rawDownloadUrl = cleanString(data.downloadUrl ?? data.download_url);
    const packedMeta = parsePackedActionMeta(rawDownloadUrl);

    const popupTitle = stripLegacyPopupTitlePrefix(
      cleanString(data.popupTitle) ||
        cleanString(data.title) ||
        'Samay Announcement'
    );
    const rawMsg =
      cleanString(data.popupMessage) ||
      cleanString(data.message) ||
      (typeof data.body === 'string' && !data.body.trim().startsWith('{')
        ? data.body.trim()
        : '');

    return {
      type: 'admin-popup',
      popup: {
        id:
          cleanString(data.popupId) ||
          cleanString(data.recordId) ||
          'notif-popup',
        title: popupTitle,
        message: rawMsg || 'Open Samay to view this announcement.',
        severity: data.severity
          ? normalizeSeverity(data.severity)
          : parsedVersion.severity,
        targetRoomId:
          cleanString(data.targetRoomId) || parsedVersion.targetRoomId,
        targetUserId:
          cleanString(data.targetUserId) || parsedVersion.targetUserId,
        actionLabel: cleanString(data.actionLabel) || packedMeta.actionLabel,
        actionUrl: sanitizeExternalHttpUrl(data.actionUrl) || packedMeta.actionUrl,
        imageUrl: cleanString(data.imageUrl) || packedMeta.imageUrl,
        imageStoragePath: packedMeta.imageStoragePath,
        createdAt: new Date().toISOString(),
        source: versionLabel.toUpperCase().startsWith('POPUP:')
          ? 'updates_fallback'
          : 'popups',
      },
    };
  }

  const kind = cleanString(data.kind).toLowerCase();
  if (kind === 'app-update') {
    const downloadUrl =
      sanitizeExternalHttpUrl(data.downloadUrl ?? data.download_url) ||
      'https://github.com/awtpx/samay/releases/latest';
    return {
      type: 'app-update',
      update: {
        id: cleanString(data.updateId) || cleanString(data.recordId) || 'notif-update',
        versionLabel: cleanString(data.versionLabel ?? data.version_label) || 'New',
        title: cleanString(data.title) || 'Patch Update Available',
        message:
          cleanString(data.message) ||
          'A new APK update is available on GitHub Releases.',
        downloadUrl,
        createdAt: new Date().toISOString(),
      },
    };
  }

  return { type: 'none' };
}

export function formatAdminPopupAlertContent(
  popup: Pick<AdminPopupMessage, 'title' | 'message' | 'severity'>
): { title: string; body: string } {
  const cleanTitle = popup.title.trim() || 'Samay Announcement';
  const title =
    popup.severity === 'urgent'
      ? `Urgent Notice: ${cleanTitle}`
      : popup.severity === 'important'
        ? `Important: ${cleanTitle}`
        : cleanTitle;
  const body = popup.message.trim() || 'Open Samay to read this announcement.';
  return { title, body };
}
