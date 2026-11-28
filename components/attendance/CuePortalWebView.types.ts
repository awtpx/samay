import type { AttendanceSnapshot } from '@/lib/attendance';
import type { CueWebViewBridgeMessage } from '@/lib/cueExtractor';

export interface CuePortalWebViewHandle {
  reload: () => void;
  goBack: () => void;
  navigateToAttendance: () => void;
  scanNow: () => void;
  inspectDom: () => void;
}

export interface CuePortalWebViewProps {
  url: string;
  silent?: boolean;
  savedCredentials?: { username: string; password: string } | null;
  onStatusChange?: (
    status:
      | 'loading'
      | 'auth_required'
      | 'cloudflare_check'
      | 'redirecting_attendance'
      | 'authenticated_browsing'
  ) => void;
  onUrlChange?: (url: string) => void;
  onAttendanceExtracted: (snapshot: AttendanceSnapshot) => void;
  onCredentialsCaptured?: (creds: { username: string; password: string }) => void;
  onAutoLoginFailed?: (reason?: string) => void;
  onDomInspect?: (
    info: Extract<CueWebViewBridgeMessage, { type: 'DOM_INSPECT' }>
  ) => void;
  onLoadError?: (message: string) => void;
  userId: string;
}
