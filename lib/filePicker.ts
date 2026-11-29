import * as DocumentPicker from 'expo-document-picker';
import { File as ExpoFile } from 'expo-file-system';
import * as FileSystem from 'expo-file-system/legacy';
import { Platform } from 'react-native';
import type { PickedFilePayload } from '@/lib/network';

const STAGED_UPLOADS_DIR_NAME = 'samay-staged';

function sanitizeFileName(name: string): string {
  const clean = name.trim().replace(/[^a-zA-Z0-9._-]/g, '-').replace(/-+/g, '-');
  return clean.slice(0, 80) || `file-${Date.now()}`;
}

async function copyIntoStagedCache(
  sourceUri: string,
  fileName: string
): Promise<{ uri: string; size?: number } | null> {
  if (!FileSystem.cacheDirectory) return null;
  const base = FileSystem.cacheDirectory.endsWith('/')
    ? FileSystem.cacheDirectory
    : `${FileSystem.cacheDirectory}/`;
  const dir = `${base}${STAGED_UPLOADS_DIR_NAME}/`;
  await FileSystem.makeDirectoryAsync(dir, { intermediates: true });
  const destUri = `${dir}${Date.now()}-${Math.random().toString(36).slice(2, 7)}-${sanitizeFileName(fileName)}`;

  try {
    await FileSystem.copyAsync({ from: sourceUri, to: destUri });
    const info = await FileSystem.getInfoAsync(destUri);
    if (info.exists && (info.size ?? 1) > 0) {
      return {
        uri: destUri,
        size: typeof info.size === 'number' ? info.size : undefined,
      };
    }
  } catch {
    await FileSystem.deleteAsync(destUri, { idempotent: true }).catch(() => {});
  }

  // Fallback via ExpoFile bytes when content:// copyAsync isn't supported by provider
  try {
    const srcFile = new ExpoFile(sourceUri);
    const bytes = await srcFile.bytes();
    if (bytes && bytes.byteLength > 0) {
      const dstFile = new ExpoFile(destUri);
      dstFile.write(bytes);
      return { uri: destUri, size: bytes.byteLength };
    }
  } catch {
    await FileSystem.deleteAsync(destUri, { idempotent: true }).catch(() => {});
  }

  return null;
}

/**
 * Normalizes DocumentPicker assets into readable PickedFilePayload entries across
 * Web, Android, and iOS — eagerly staging content:// or volatile picker URIs into
 * app cache so reads never fail later when the user submits.
 */
export async function stagePickedDocuments(
  assets: DocumentPicker.DocumentPickerAsset[]
): Promise<PickedFilePayload[]> {
  const results: PickedFilePayload[] = [];

  for (const doc of assets) {
    const name = doc.name?.trim() || `file-${Date.now()}`;
    const mimeType = doc.mimeType ?? undefined;

    if (Platform.OS === 'web') {
      const webFile =
        (doc as DocumentPicker.DocumentPickerAsset & { file?: Blob }).file ??
        undefined;
      results.push({
        uri: doc.uri,
        name,
        mimeType,
        size: doc.size ?? webFile?.size ?? undefined,
        webFile,
      });
      continue;
    }

    let finalUri = doc.uri;
    let finalSize = doc.size ?? undefined;
    let verified = false;

    if (finalUri.startsWith('file://')) {
      try {
        const info = await FileSystem.getInfoAsync(finalUri);
        if (info.exists && (info.size ?? 1) > 0) {
          verified = true;
          if (!finalSize && typeof info.size === 'number') {
            finalSize = info.size;
          }
        }
      } catch {
        // Fall through to staging copy
      }
    }

    if (!verified) {
      const staged = await copyIntoStagedCache(doc.uri, name);
      if (staged) {
        finalUri = staged.uri;
        finalSize = staged.size ?? finalSize;
        verified = true;
      } else {
        // Last chance check via decoded URI or ExpoFile
        let decodedUri = doc.uri;
        try {
          decodedUri = decodeURI(doc.uri);
        } catch {
          // keep original URI
        }
        try {
          const bytes = await new ExpoFile(decodedUri).bytes();
          if (bytes && bytes.byteLength > 0) {
            finalUri = decodedUri;
            finalSize = finalSize ?? bytes.byteLength;
            verified = true;
          }
        } catch {
          // still unverified
        }
      }
    }

    if (!verified) {
      throw new Error(
        `Unable to read "${name}" from device storage. Please choose a local file.`
      );
    }

    results.push({
      uri: finalUri,
      name,
      mimeType,
      size: finalSize,
    });
  }

  return results;
}
