import Constants from 'expo-constants';
import { Platform } from 'react-native';

export interface UploadedServerFile {
  storagePath: string;
  fileUrl: string;
  sizeBytes?: number;
}

export function getFileServerBaseUrl(): string {
  const configured = (process.env.EXPO_PUBLIC_FILE_SERVER_URL ?? '')
    .trim()
    .replace(/\/+$/, '');
  if (configured) return configured;

  if (Platform.OS === 'web' && typeof window !== 'undefined') {
    const devPorts = new Set(['8081', '19006', '3000']);
    if (devPorts.has(window.location.port)) {
      return `${window.location.protocol}//${window.location.hostname}:4000`;
    }
    return window.location.origin;
  }

  const hostUri = Constants.expoConfig?.hostUri;
  if (hostUri) {
    const host = hostUri.split(':')[0];
    if (host) return `http://${host}:4000`;
  }

  return 'http://localhost:4000';
}

export async function uploadFileToServer(
  courseCode: string,
  pickedFile: {
    uri: string;
    name: string;
    mimeType?: string;
    size?: number;
  },
  accessToken: string
): Promise<UploadedServerFile> {
  const baseUrl = getFileServerBaseUrl();
  const formData = new FormData();
  formData.append('courseCode', courseCode);
  formData.append('fileName', pickedFile.name);

  if (Platform.OS === 'web') {
    const fileRes = await fetch(pickedFile.uri);
    const blob = await fileRes.blob();
    formData.append('file', blob, pickedFile.name);
  } else {
    formData.append('file', {
      uri: pickedFile.uri,
      name: pickedFile.name,
      type: pickedFile.mimeType || 'application/octet-stream',
    } as unknown as Blob);
  }

  let response: Response;
  try {
    response = await fetch(`${baseUrl}/upload`, {
      method: 'POST',
      headers: {
        Authorization: `Bearer ${accessToken}`,
      },
      body: formData,
    });
  } catch {
    throw new Error(
      `File server unreachable at ${baseUrl}. Start the file server (npm run file-server) and retry.`
    );
  }

  const payload = await response.json().catch(() => null);
  if (!response.ok) {
    const msg =
      payload && typeof payload.error === 'string'
        ? payload.error
        : `File server rejected upload (HTTP ${response.status}).`;
    throw new Error(msg);
  }

  if (!payload?.storagePath || !payload?.fileUrl) {
    throw new Error('File server returned an incomplete upload response.');
  }

  return {
    storagePath: payload.storagePath,
    fileUrl: payload.fileUrl,
    sizeBytes: payload.sizeBytes,
  };
}

export async function deleteFileFromServer(
  storagePath: string,
  accessToken: string
): Promise<void> {
  if (!storagePath || storagePath.startsWith('http')) return;

  const baseUrl = getFileServerBaseUrl();
  const encodedPath = storagePath
    .split('/')
    .filter(Boolean)
    .map((seg) => encodeURIComponent(seg))
    .join('/');

  if (!encodedPath) return;

  await fetch(`${baseUrl}/files/${encodedPath}`, {
    method: 'DELETE',
    headers: {
      Authorization: `Bearer ${accessToken}`,
    },
  }).catch(() => {});
}
