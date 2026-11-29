import { DeviceEventEmitter, NativeModules, Platform } from 'react-native';

export interface ApkInstallOutcome {
  status: 'installer_launched' | 'permission_required' | 'unsupported' | 'error';
  filePath?: string;
  error?: string;
}

interface NativeApkUpdaterInterface {
  canRequestPackageInstalls?: () => Promise<boolean>;
  openInstallUnknownAppsSettings?: () => Promise<boolean>;
  downloadAndInstallApk?: (
    urlString: string,
    fileName: string
  ) => Promise<{ status: string; filePath?: string }>;
  installApkFile?: (
    filePath: string
  ) => Promise<{ status: string; filePath?: string }>;
  openLocalFile?: (fileUriOrPath: string, mimeType: string) => Promise<boolean>;
}

function getNativeApkUpdater(): NativeApkUpdaterInterface | null {
  if (Platform.OS !== 'android') return null;
  const mod = NativeModules?.ApkUpdater as NativeApkUpdaterInterface | undefined;
  return mod && typeof mod.downloadAndInstallApk === 'function' ? mod : null;
}

export function isInAppApkInstallerSupported(): boolean {
  return Boolean(getNativeApkUpdater());
}

const TRUSTED_APK_HOSTS = new Set([
  'github.com',
  'objects.githubusercontent.com',
  'release-assets.githubusercontent.com',
  'github-releases.githubusercontent.com',
  'ynqykzhfetywtfekjgri.supabase.co',
]);

function isTrustedApkHost(hostname: string, pathAndQuery: string): boolean {
  const normalized = hostname.trim().toLowerCase().replace(/\.+$/, '');
  if (!normalized || !TRUSTED_APK_HOSTS.has(normalized)) return false;
  if (normalized === 'github.com') {
    const pathname = pathAndQuery.split('?')[0] ?? '';
    const segments = pathname.split('/');
    if (segments.includes('..') || segments.includes('.')) return false;
    return /^\/awtpx\/samay(\/|$)/i.test(pathAndQuery);
  }
  return true;
}

function isTrustedHttpsApkHostUrl(rawUrl: string): boolean {
  const trimmed = rawUrl.trim();
  const match = trimmed.match(/^https:\/\/([^/?#]+)(\/[^#]*)?(?:#.*)?$/i);
  if (!match) return false;

  const authority = match[1];
  const pathAndQuery = match[2] ?? '/';
  if (authority.includes('@')) return false;

  const colonIdx = authority.indexOf(':');
  const hostname =
    colonIdx >= 0 ? authority.slice(0, colonIdx) : authority;
  const port = colonIdx >= 0 ? authority.slice(colonIdx + 1) : '';
  if (port && port !== '443') return false;

  return isTrustedApkHost(hostname, pathAndQuery);
}

export function isDirectApkDownloadUrl(url: string): boolean {
  if (!isTrustedHttpsApkHostUrl(url)) {
    return false;
  }
  const clean = url.trim().toLowerCase();
  return (
    clean.endsWith('.apk') ||
    clean.includes('.apk?') ||
    clean.includes('/releases/download/') ||
    clean.includes('/releases/latest')
  );
}

export async function canInstallUnknownApps(): Promise<boolean> {
  const nativeUpdater = getNativeApkUpdater();
  if (!nativeUpdater?.canRequestPackageInstalls) return false;
  try {
    return await nativeUpdater.canRequestPackageInstalls();
  } catch {
    return false;
  }
}

export async function openInstallUnknownAppsSettings(): Promise<boolean> {
  const nativeUpdater = getNativeApkUpdater();
  if (!nativeUpdater?.openInstallUnknownAppsSettings) return false;
  try {
    return await nativeUpdater.openInstallUnknownAppsSettings();
  } catch {
    return false;
  }
}

export async function downloadAndInstallApk(
  url: string,
  versionLabel?: string,
  onProgress?: (progress: number) => void,
  updateId?: string
): Promise<ApkInstallOutcome> {
  if (!isTrustedHttpsApkHostUrl(url)) {
    return {
      status: 'error',
      error: 'APK download must use a trusted HTTPS URL.',
    };
  }

  const nativeUpdater = getNativeApkUpdater();
  if (!nativeUpdater?.downloadAndInstallApk) {
    return { status: 'unsupported' };
  }

  const sub = DeviceEventEmitter.addListener(
    'ApkDownloadProgress',
    (event: { progress?: number }) => {
      if (typeof event?.progress === 'number' && onProgress) {
        onProgress(Math.max(0, Math.min(1, event.progress)));
      }
    }
  );

  try {
    const cleanVer = (versionLabel || 'latest').replace(/[^a-zA-Z0-9._-]/g, '_');
    const cleanId = (updateId || '')
      .replace(/[^a-zA-Z0-9]/g, '')
      .slice(0, 8);
    const fileName = cleanId
      ? `Samay-${cleanVer}-${cleanId}.apk`
      : `Samay-${cleanVer}.apk`;
    const res = await nativeUpdater.downloadAndInstallApk(url.trim(), fileName);
    if (res?.status === 'permission_required') {
      return { status: 'permission_required', filePath: res.filePath };
    }
    return { status: 'installer_launched', filePath: res?.filePath };
  } catch (err) {
    return {
      status: 'error',
      error:
        err instanceof Error && err.message
          ? err.message
          : 'Failed to download APK update.',
    };
  } finally {
    sub.remove();
  }
}

export async function installDownloadedApkFile(
  filePath: string
): Promise<ApkInstallOutcome> {
  const nativeUpdater = getNativeApkUpdater();
  if (!nativeUpdater?.installApkFile) {
    return { status: 'unsupported' };
  }
  try {
    const res = await nativeUpdater.installApkFile(filePath);
    if (res?.status === 'permission_required') {
      return { status: 'permission_required', filePath: res.filePath };
    }
    return { status: 'installer_launched', filePath: res?.filePath };
  } catch (err) {
    return {
      status: 'error',
      error:
        err instanceof Error && err.message
          ? err.message
          : 'Failed to launch Android APK installer.',
    };
  }
}

export async function openOfflineLocalFile(
  localUriOrPath: string,
  mimeType: string
): Promise<boolean> {
  if (Platform.OS !== 'android') return false;
  const nativeUpdater = NativeModules?.ApkUpdater as
    | NativeApkUpdaterInterface
    | undefined;
  if (!nativeUpdater?.openLocalFile) return false;
  return Boolean(await nativeUpdater.openLocalFile(localUriOrPath, mimeType));
}
