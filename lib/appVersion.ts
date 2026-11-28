import * as Application from 'expo-application';
import Constants, { ExecutionEnvironment } from 'expo-constants';
import * as Updates from 'expo-updates';
import { Platform } from 'react-native';
import appConfig from '@/app.json';
import packageConfig from '@/package.json';

function readConfiguredVersion(): string {
  const fromExpoConfig = Constants.expoConfig?.version;
  const fromAppJson = (appConfig as { expo?: { version?: string } })?.expo?.version;
  const fromPkg = (packageConfig as { version?: string })?.version;
  const raw = (fromExpoConfig || fromAppJson || fromPkg || '0.0.0').trim();
  return raw.replace(/^v/i, '') || '0.0.0';
}

function readConfiguredBuildCode(): number {
  const fromExpoConfig = Number(Constants.expoConfig?.android?.versionCode);
  if (Number.isFinite(fromExpoConfig) && fromExpoConfig > 0) {
    return fromExpoConfig;
  }
  const fromAppJson = Number(
    (appConfig as { expo?: { android?: { versionCode?: number } } })?.expo?.android
      ?.versionCode
  );
  if (Number.isFinite(fromAppJson) && fromAppJson > 0) {
    return fromAppJson;
  }
  return 1;
}

export function getInstalledAppVersion(): string {
  const isExpoGo =
    Constants.executionEnvironment === ExecutionEnvironment.StoreClient;
  const nativeVer =
    Platform.OS !== 'web' && !isExpoGo
      ? Application.nativeApplicationVersion || Constants.nativeAppVersion
      : null;
  const chosen = (nativeVer || readConfiguredVersion()).trim();
  return chosen.replace(/^v/i, '') || readConfiguredVersion();
}

export function getActiveOtaPatchLabel(): string | null {
  if (
    Platform.OS === 'web' ||
    !Updates.isEnabled ||
    Updates.isEmbeddedLaunch
  ) {
    return null;
  }

  const manifestObj = Updates.manifest as
    | { metadata?: Record<string, unknown> }
    | undefined;
  const metaLabel =
    typeof manifestObj?.metadata?.versionLabel === 'string'
      ? manifestObj.metadata.versionLabel.trim()
      : '';
  if (metaLabel) {
    return metaLabel.replace(/^v/i, '');
  }
  if (Updates.updateId) {
    return `ota.${Updates.updateId.slice(0, 6)}`;
  }
  return 'ota';
}

export function getInstalledAppDisplayVersion(): string {
  const baseVersion = getInstalledAppVersion();
  const otaLabel = getActiveOtaPatchLabel();
  if (!otaLabel) return baseVersion;
  if (otaLabel.startsWith(baseVersion)) return otaLabel;
  return `${baseVersion}-${otaLabel}`;
}

export function getInstalledBuildCode(): number {
  const isExpoGo =
    Constants.executionEnvironment === ExecutionEnvironment.StoreClient;
  const nativeBuildRaw =
    Platform.OS !== 'web' && !isExpoGo
      ? Application.nativeBuildVersion ?? Constants.nativeBuildVersion
      : null;
  const nativeBuild = Number(nativeBuildRaw);
  if (Number.isFinite(nativeBuild) && nativeBuild > 0) {
    return nativeBuild;
  }
  return readConfiguredBuildCode();
}

export function parseVersionParts(versionStr: string): number[] {
  const cleaned = versionStr.trim().replace(/^v/i, '').split('-')[0] || '0';
  const parts = cleaned.split('.').map((seg) => {
    const match = seg.match(/\d+/);
    return match ? Number(match[0]) : 0;
  });
  while (parts.length < 3) parts.push(0);
  return parts.slice(0, 4);
}

/**
 * Returns > 0 if versionA > versionB, 0 if equal, < 0 if versionA < versionB.
 */
export function compareVersions(versionA: string, versionB: string): number {
  const a = parseVersionParts(versionA);
  const b = parseVersionParts(versionB);
  const maxLen = Math.max(a.length, b.length);
  for (let i = 0; i < maxLen; i += 1) {
    const av = a[i] ?? 0;
    const bv = b[i] ?? 0;
    if (av > bv) return 1;
    if (av < bv) return -1;
  }
  return 0;
}

/**
 * Returns true if a version label actually encodes a fallback Admin announcement popup.
 */
export function isPopupVersionLabel(label?: string | null): boolean {
  if (typeof label !== 'string') return false;
  return label.trim().toUpperCase().startsWith('POPUP:');
}

/**
 * Only returns true when the published patch version is strictly newer
 * than the currently installed app version.
 */
export function isRemoteUpdateNewer(
  remoteVersionLabel: string,
  remoteBuildCode?: number
): boolean {
  const cleaned = (remoteVersionLabel || '').trim();
  if (!cleaned || isPopupVersionLabel(cleaned) || !/^v?\d+/i.test(cleaned)) {
    return false;
  }
  const installedVersion = getInstalledAppVersion();
  const cmp = compareVersions(cleaned, installedVersion);
  if (cmp > 0) return true;
  if (cmp < 0) return false;
  if (typeof remoteBuildCode === 'number' && remoteBuildCode > 0) {
    return remoteBuildCode > getInstalledBuildCode();
  }
  return false;
}
