import AsyncStorage from '@react-native-async-storage/async-storage';
import * as FileSystem from 'expo-file-system/legacy';
import { Platform } from 'react-native';
import {
  AssetItem,
  FileType,
  inferMimeTypeFromAsset,
} from '@/constants/mockData';

const OFFLINE_ASSETS_DIR_NAME = 'vuhoo-assets';
const OFFLINE_ASSETS_INDEX_KEY = '@vuhoo:offline-assets:v1';

const inFlightDownloads = new Map<
  string,
  Promise<{
    record: OfflineAssetRecord | null;
    fromCache: boolean;
    remoteFallbackUrl?: string;
  }>
>();

export interface OfflineAssetRecord {
  assetId: string;
  localUri: string;
  fileName: string;
  mimeType: string;
  downloadedAt: number;
  sourceUrl?: string;
}

function getAssetsDirectory(): string | null {
  if (Platform.OS === 'web' || !FileSystem.documentDirectory) return null;
  const base = FileSystem.documentDirectory.endsWith('/')
    ? FileSystem.documentDirectory
    : `${FileSystem.documentDirectory}/`;
  return `${base}${OFFLINE_ASSETS_DIR_NAME}/`;
}

function defaultExtensionForType(fileType: FileType): string {
  switch (fileType) {
    case 'PDF':
      return '.pdf';
    case 'ZIP':
      return '.zip';
    case 'DOCX':
      return '.docx';
    case 'PPT':
      return '.pptx';
    case 'VIDEO':
      return '.mp4';
    case 'IMAGE':
      return '.jpg';
    default:
      return '.bin';
  }
}

function buildLocalFileName(asset: AssetItem): string {
  const fromPath = asset.storagePath?.split('/').pop();
  const fromUrl = asset.fileUrl?.split('?')[0]?.split('/').pop();
  const candidate = fromPath || fromUrl || '';
  const dotIdx = candidate.lastIndexOf('.');
  const ext =
    dotIdx > 0 && candidate.length - dotIdx <= 10
      ? candidate.slice(dotIdx).replace(/[^a-zA-Z0-9.]/g, '')
      : defaultExtensionForType(asset.fileType);

  const safeTitle =
    asset.title
      .replace(/[^a-zA-Z0-9._-]/g, '-')
      .replace(/-+/g, '-')
      .slice(0, 48) || 'asset';
  const safeId = asset.id.replace(/[^a-zA-Z0-9_-]/g, '').slice(0, 24);
  return `${safeId}-${safeTitle}${ext}`;
}

async function readIndexMap(): Promise<Record<string, OfflineAssetRecord>> {
  try {
    const raw = await AsyncStorage.getItem(OFFLINE_ASSETS_INDEX_KEY);
    if (!raw) return {};
    const parsed = JSON.parse(raw) as Record<string, OfflineAssetRecord>;
    return parsed && typeof parsed === 'object' ? parsed : {};
  } catch {
    return {};
  }
}

async function writeIndexMap(
  map: Record<string, OfflineAssetRecord>
): Promise<void> {
  try {
    await AsyncStorage.setItem(OFFLINE_ASSETS_INDEX_KEY, JSON.stringify(map));
  } catch {
    // ignore storage quota errors
  }
}

export async function getCachedAssetIds(): Promise<Set<string>> {
  if (Platform.OS === 'web') return new Set();
  const map = await readIndexMap();
  const verifiedIds = new Set<string>();
  let mutated = false;

  for (const [id, rec] of Object.entries(map)) {
    if (!rec?.localUri) {
      delete map[id];
      mutated = true;
      continue;
    }
    try {
      const info = await FileSystem.getInfoAsync(rec.localUri);
      if (info.exists && (info.size ?? 1) > 0) {
        verifiedIds.add(id);
      } else {
        delete map[id];
        mutated = true;
      }
    } catch {
      delete map[id];
      mutated = true;
    }
  }

  if (mutated) {
    await writeIndexMap(map);
  }
  return verifiedIds;
}

export async function getCachedAssetRecord(
  assetId: string
): Promise<OfflineAssetRecord | null> {
  if (Platform.OS === 'web') return null;
  const map = await readIndexMap();
  const rec = map[assetId];
  if (!rec?.localUri) return null;

  try {
    const info = await FileSystem.getInfoAsync(rec.localUri);
    if (info.exists && (info.size ?? 1) > 0) {
      return rec;
    }
  } catch {
    // fall through
  }

  delete map[assetId];
  await writeIndexMap(map);
  return null;
}

export async function ensureAssetDownloadedOffline(
  asset: AssetItem
): Promise<{
  record: OfflineAssetRecord | null;
  fromCache: boolean;
  remoteFallbackUrl?: string;
}> {
  const mimeType = inferMimeTypeFromAsset(
    asset.fileType,
    asset.storagePath || asset.fileUrl || asset.title
  );

  if (Platform.OS === 'web') {
    return {
      record: null,
      fromCache: false,
      remoteFallbackUrl: asset.fileUrl,
    };
  }

  const existing = await getCachedAssetRecord(asset.id);
  if (existing) {
    return {
      record: existing,
      fromCache: true,
    };
  }

  if (!asset.fileUrl) {
    return {
      record: null,
      fromCache: false,
    };
  }

  const pendingDownload = inFlightDownloads.get(asset.id);
  if (pendingDownload) {
    return pendingDownload;
  }

  const dir = getAssetsDirectory();
  if (!dir) {
    return {
      record: null,
      fromCache: false,
      remoteFallbackUrl: asset.fileUrl,
    };
  }

  const runDownload = async (): Promise<{
    record: OfflineAssetRecord | null;
    fromCache: boolean;
    remoteFallbackUrl?: string;
  }> => {
    await FileSystem.makeDirectoryAsync(dir, { intermediates: true });
    const fileName = buildLocalFileName(asset);
    const destUri = `${dir}${fileName}`;
    const tempUri = `${destUri}.tmp`;

    await FileSystem.deleteAsync(tempUri, { idempotent: true }).catch(() => {});
    const downloadRes = await FileSystem.downloadAsync(asset.fileUrl!, tempUri);
    if (downloadRes.status < 200 || downloadRes.status >= 300) {
      await FileSystem.deleteAsync(tempUri, { idempotent: true }).catch(() => {});
      throw new Error(
        `Failed to download file from server (HTTP ${downloadRes.status}).`
      );
    }

    const info = await FileSystem.getInfoAsync(tempUri);
    if (!info.exists || (info.size ?? 0) === 0) {
      await FileSystem.deleteAsync(tempUri, { idempotent: true }).catch(() => {});
      throw new Error('Downloaded file is empty or unreadable.');
    }

    await FileSystem.deleteAsync(destUri, { idempotent: true }).catch(() => {});
    await FileSystem.moveAsync({ from: tempUri, to: destUri });

    const record: OfflineAssetRecord = {
      assetId: asset.id,
      localUri: destUri,
      fileName,
      mimeType,
      downloadedAt: Date.now(),
      sourceUrl: asset.fileUrl,
    };

    const map = await readIndexMap();
    map[asset.id] = record;
    await writeIndexMap(map);

    return {
      record,
      fromCache: false,
    };
  };

  const promise = runDownload().finally(() => {
    if (inFlightDownloads.get(asset.id) === promise) {
      inFlightDownloads.delete(asset.id);
    }
  });
  inFlightDownloads.set(asset.id, promise);
  return promise;
}

export async function removeCachedAssetFile(assetId: string): Promise<void> {
  if (Platform.OS === 'web') return;
  const map = await readIndexMap();
  const rec = map[assetId];
  if (rec?.localUri) {
    await FileSystem.deleteAsync(rec.localUri, { idempotent: true }).catch(
      () => {}
    );
  }
  if (rec) {
    delete map[assetId];
    await writeIndexMap(map);
  }
}
