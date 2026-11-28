import { execSync } from 'node:child_process';
import crypto from 'node:crypto';
import fs from 'node:fs';
import path from 'node:path';

const ROOT_DIR = process.cwd();
const APP_JSON_PATH = path.join(ROOT_DIR, 'app.json');
const DIST_DIR = path.join(ROOT_DIR, 'dist');

const MIME_BY_EXT = {
  '.hbc': 'application/javascript',
  '.js': 'application/javascript',
  '.json': 'application/json',
  '.png': 'image/png',
  '.jpg': 'image/jpeg',
  '.jpeg': 'image/jpeg',
  '.webp': 'image/webp',
  '.svg': 'image/svg+xml',
  '.gif': 'image/gif',
  '.ttf': 'font/ttf',
  '.otf': 'font/otf',
  '.woff': 'font/woff',
  '.woff2': 'font/woff2',
  '.xml': 'application/xml',
};

function toBase64UrlSha256(buffer) {
  return crypto
    .createHash('sha256')
    .update(buffer)
    .digest('base64')
    .replace(/\+/g, '-')
    .replace(/\//g, '_')
    .replace(/=+$/g, '');
}

function toHexMd5(buffer) {
  return crypto.createHash('md5').update(buffer).digest('hex');
}

function toHexSha256(buffer) {
  return crypto.createHash('sha256').update(buffer).digest('hex');
}

function getContentType(extWithDot) {
  return MIME_BY_EXT[extWithDot.toLowerCase()] || 'application/octet-stream';
}

function buildAdminHeaders(serviceKey, extra = {}) {
  return {
    apikey: serviceKey,
    Authorization: `Bearer ${serviceKey}`,
    ...extra,
  };
}

async function ensurePublicBucket(supabaseUrl, serviceKey, bucketName) {
  const res = await fetch(`${supabaseUrl}/storage/v1/bucket/${bucketName}`, {
    headers: buildAdminHeaders(serviceKey),
  });
  if (res.ok) return true;

  const createRes = await fetch(`${supabaseUrl}/storage/v1/bucket`, {
    method: 'POST',
    headers: buildAdminHeaders(serviceKey, {
      'Content-Type': 'application/json',
    }),
    body: JSON.stringify({ id: bucketName, name: bucketName, public: true }),
  });
  return createRes.ok;
}

async function uploadStorageFile(
  supabaseUrl,
  serviceKey,
  bucketName,
  objectPath,
  fileBuffer,
  contentType
) {
  const uploadUrl = `${supabaseUrl}/storage/v1/object/${bucketName}/${objectPath}`;
  const res = await fetch(uploadUrl, {
    method: 'POST',
    headers: buildAdminHeaders(serviceKey, {
      'Content-Type': contentType,
      'x-upsert': 'true',
      'cache-control': '31536000',
    }),
    body: fileBuffer,
  });

  if (!res.ok) {
    const errText = await res.text();
    throw new Error(`Storage upload failed (${objectPath}): ${errText}`);
  }

  return `${supabaseUrl}/storage/v1/object/public/${bucketName}/${objectPath}`;
}

async function main() {
  const args = process.argv.slice(2);
  const skipExport = args.includes('--skip-export');
  const keepDist = args.includes('--keep-dist');

  const supabaseUrl = (
    process.env.EXPO_PUBLIC_SUPABASE_URL ||
    process.env.SUPABASE_URL ||
    ''
  )
    .trim()
    .replace(/\/+$/g, '');
  const serviceKey = (process.env.SUPABASE_SERVICE_ROLE_KEY || '')
    .trim()
    .replace(/^['"]|['"]$/g, '');
  if (serviceKey.startsWith('sbp_')) {
    throw new Error(
      'SUPABASE_SERVICE_ROLE_KEY is an Account Access Token (sbp_...). Replace it with your project Secret key (sb_secret_...) or legacy service_role JWT (eyJ...) from Supabase Dashboard -> Settings -> API Keys.'
    );
  }
  const versionLabel = (
    process.env.OTA_VERSION_LABEL ||
    `ota-${new Date().toISOString().slice(0, 16).replace(/[:T]/g, '-')}`
  ).trim();
  const releaseNotes = (
    process.env.OTA_RELEASE_NOTES || 'Over-the-air Vuhoo patch update.'
  ).trim();

  if (!supabaseUrl || !serviceKey) {
    throw new Error(
      'Missing SUPABASE_URL / EXPO_PUBLIC_SUPABASE_URL or SUPABASE_SERVICE_ROLE_KEY.'
    );
  }

  const appConfig = JSON.parse(fs.readFileSync(APP_JSON_PATH, 'utf8'));
  const expoConfig = appConfig.expo;
  const runtimeVersion = String(
    expoConfig.runtimeVersion || expoConfig.version || '2.2.0'
  );
  const updatesUrl = String(expoConfig.updates?.url || supabaseUrl);
  const scopeKey = new URL(updatesUrl).origin;

  if (!skipExport) {
    console.log('Exporting Android JS bundle & assets...');
    execSync('npx expo export --platform android --max-workers 1', {
      cwd: ROOT_DIR,
      stdio: 'inherit',
    });
  }

  const metadataPath = path.join(DIST_DIR, 'metadata.json');
  if (!fs.existsSync(metadataPath)) {
    throw new Error('dist/metadata.json not found. Run expo export first.');
  }

  const metadata = JSON.parse(fs.readFileSync(metadataPath, 'utf8'));
  const androidMeta = metadata?.fileMetadata?.android;
  if (!androidMeta?.bundle) {
    throw new Error('metadata.json is missing fileMetadata.android.bundle');
  }

  const updateId = crypto.randomUUID();
  const bucketReady = await ensurePublicBucket(
    supabaseUrl,
    serviceKey,
    'ota-bundles'
  );
  const bucketName = bucketReady ? 'ota-bundles' : 'academic-assets';
  const baseFolder = `ota/android/${runtimeVersion}/${updateId}`;

  console.log(
    `Publishing OTA update ${updateId} (runtimeVersion=${runtimeVersion}, bucket=${bucketName})...`
  );

  // Upload launch bundle (.hbc)
  const bundleRelPath = androidMeta.bundle.replace(/^\/+/, '');
  const bundleAbsPath = path.join(DIST_DIR, bundleRelPath);
  const bundleBytes = fs.readFileSync(bundleAbsPath);
  const bundleHash = toBase64UrlSha256(bundleBytes);
  const bundleKey = toHexSha256(bundleBytes);
  const bundleExt = path.extname(bundleRelPath) || '.hbc';
  const bundleUrl = await uploadStorageFile(
    supabaseUrl,
    serviceKey,
    bucketName,
    `${baseFolder}/bundle-${bundleKey}${bundleExt}`,
    bundleBytes,
    'application/javascript'
  );

  // Upload & deduplicate assets
  const rawAssets = Array.isArray(androidMeta.assets) ? androidMeta.assets : [];
  const manifestAssets = [];
  const seenKeys = new Set();

  for (const entry of rawAssets) {
    const assetRelPath = String(entry.path || '').replace(/^\/+/, '');
    if (!assetRelPath) continue;
    const assetAbsPath = path.join(DIST_DIR, assetRelPath);
    if (!fs.existsSync(assetAbsPath)) continue;

    const rawExt = String(entry.ext || path.extname(assetRelPath) || 'bin')
      .replace(/^\.+/, '')
      .toLowerCase();
    const extWithDot = `.${rawExt}`;
    const bytes = fs.readFileSync(assetAbsPath);
    const hash = toBase64UrlSha256(bytes);
    // Metro/expo-asset indexes localAssets by 32-char MD5 hex hash (matching metadata.json path basename)
    const entryBase = path.basename(assetRelPath, path.extname(assetRelPath));
    const key = /^[a-f0-9]{32}$/i.test(entryBase)
      ? entryBase.toLowerCase()
      : toHexMd5(bytes);

    if (seenKeys.has(`${key}${extWithDot}`)) continue;
    seenKeys.add(`${key}${extWithDot}`);

    const contentType = getContentType(extWithDot);
    const uploadedUrl = await uploadStorageFile(
      supabaseUrl,
      serviceKey,
      bucketName,
      `${baseFolder}/assets/${key}${extWithDot}`,
      bytes,
      contentType
    );

    manifestAssets.push({
      hash,
      key,
      contentType,
      fileExtension: extWithDot,
      url: uploadedUrl,
    });
  }

  const manifest = {
    id: updateId,
    createdAt: new Date().toISOString(),
    runtimeVersion,
    launchAsset: {
      hash: bundleHash,
      key: bundleKey,
      contentType: 'application/javascript',
      url: bundleUrl,
    },
    assets: manifestAssets,
    metadata: {
      versionLabel,
    },
    extra: {
      expoClient: expoConfig,
      scopeKey,
    },
  };

  const insertRes = await fetch(`${supabaseUrl}/rest/v1/ota_releases`, {
    method: 'POST',
    headers: buildAdminHeaders(serviceKey, {
      'Content-Type': 'application/json',
      Prefer: 'return=representation',
    }),
    body: JSON.stringify({
      update_id: updateId,
      runtime_version: runtimeVersion,
      platform: 'android',
      version_label: versionLabel,
      release_notes: releaseNotes,
      manifest,
      is_active: true,
    }),
  });

  if (!insertRes.ok) {
    const errText = await insertRes.text();
    throw new Error(`Failed to record ota_releases row: ${errText}`);
  }

  if (!keepDist && !skipExport && fs.existsSync(DIST_DIR)) {
    fs.rmSync(DIST_DIR, { recursive: true, force: true });
  }

  console.log(
    `OTA update published! updateId=${updateId}, assets=${manifestAssets.length}, runtimeVersion=${runtimeVersion}`
  );
}

main().catch((err) => {
  console.error(err);
  process.exit(1);
});
