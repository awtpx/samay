import * as Updates from 'expo-updates';
import { Platform } from 'react-native';

export interface OtaCheckOutcome {
  supported: boolean;
  available: boolean;
  downloaded: boolean;
  manifestId?: string;
  versionLabel?: string;
  error?: string;
}

export interface OtaServerHealth {
  ok: boolean;
  hasActiveRelease: boolean;
  latestUpdateId: string | null;
  versionLabel: string | null;
}

export function isOtaSupported(): boolean {
  return Platform.OS !== 'web' && !__DEV__ && Updates.isEnabled;
}

function extractManifestVersionLabel(manifest: unknown): string | undefined {
  if (!manifest || typeof manifest !== 'object') return undefined;
  const meta = (manifest as { metadata?: Record<string, unknown> }).metadata;
  if (meta && typeof meta.versionLabel === 'string' && meta.versionLabel.trim()) {
    return meta.versionLabel.trim();
  }
  return undefined;
}

export function getOtaRuntimeSummary(): {
  supported: boolean;
  runtimeVersion: string | null;
  updateId: string | null;
  isEmbeddedLaunch: boolean;
} {
  return {
    supported: isOtaSupported(),
    runtimeVersion: Updates.runtimeVersion ?? null,
    updateId: Updates.updateId ?? null,
    isEmbeddedLaunch: Updates.isEmbeddedLaunch,
  };
}

export async function fetchLiveOtaServerStatus(
  runtimeVersion = '2.2.0'
): Promise<OtaServerHealth | null> {
  const supabaseUrl = process.env.EXPO_PUBLIC_SUPABASE_URL?.trim();
  const publishableKey = process.env.EXPO_PUBLIC_SUPABASE_PUBLISHABLE_KEY?.trim();
  if (!supabaseUrl || !publishableKey) return null;

  try {
    const cleanUrl = supabaseUrl.replace(/\/+$/g, '');
    const res = await fetch(
      `${cleanUrl}/functions/v1/ota-manifest?health=1&platform=android&runtimeVersion=${encodeURIComponent(
        runtimeVersion
      )}`,
      {
        headers: {
          apikey: publishableKey,
        },
      }
    );
    if (!res.ok) return null;
    return (await res.json()) as OtaServerHealth;
  } catch {
    return null;
  }
}

export async function checkForRemoteOtaAvailability(): Promise<{
  supported: boolean;
  available: boolean;
  manifestId?: string;
  versionLabel?: string;
  error?: string;
}> {
  if (!isOtaSupported()) {
    return { supported: false, available: false };
  }

  try {
    const check = await Updates.checkForUpdateAsync();
    if (!check.isAvailable) {
      return { supported: true, available: false };
    }
    return {
      supported: true,
      available: true,
      manifestId: check.manifest?.id,
      versionLabel: extractManifestVersionLabel(check.manifest),
    };
  } catch (err) {
    return {
      supported: true,
      available: false,
      error:
        err instanceof Error && err.message
          ? err.message
          : 'Unable to check for updates.',
    };
  }
}

export async function fetchRemoteOtaPackage(): Promise<{
  downloaded: boolean;
  manifestId?: string;
  versionLabel?: string;
  error?: string;
}> {
  if (!isOtaSupported()) {
    return { downloaded: false };
  }

  try {
    const fetchResult = await Updates.fetchUpdateAsync();
    return {
      downloaded: Boolean(fetchResult.isNew),
      manifestId: fetchResult.manifest?.id,
      versionLabel: extractManifestVersionLabel(fetchResult.manifest),
    };
  } catch (err) {
    return {
      downloaded: false,
      error:
        err instanceof Error && err.message
          ? err.message
          : 'Unable to download the update package.',
    };
  }
}

export async function checkAndFetchOtaPatch(): Promise<OtaCheckOutcome> {
  const availability = await checkForRemoteOtaAvailability();
  if (!availability.supported || !availability.available || availability.error) {
    return {
      supported: availability.supported,
      available: false,
      downloaded: false,
      error: availability.error,
    };
  }

  const fetched = await fetchRemoteOtaPackage();
  return {
    supported: true,
    available: true,
    downloaded: fetched.downloaded,
    manifestId: fetched.manifestId ?? availability.manifestId,
    versionLabel: fetched.versionLabel ?? availability.versionLabel,
    error: fetched.error,
  };
}

export async function applyDownloadedOtaPatch(): Promise<boolean> {
  if (!isOtaSupported()) return false;
  try {
    await Updates.reloadAsync();
    return true;
  } catch {
    return false;
  }
}
