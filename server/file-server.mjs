import crypto from 'node:crypto';
import fs from 'node:fs';
import http from 'node:http';
import path from 'node:path';
import { fileURLToPath } from 'node:url';

const __filename = fileURLToPath(import.meta.url);
const __dirname = path.dirname(__filename);
const PROJECT_ROOT = path.resolve(__dirname, '..');
const UPLOADS_DIR = path.join(__dirname, 'uploads');
const DIST_DIR = path.join(PROJECT_ROOT, 'dist');

function loadEnvLocal() {
  const envPath = path.join(PROJECT_ROOT, '.env.local');
  if (!fs.existsSync(envPath)) return;
  const lines = fs.readFileSync(envPath, 'utf8').split(/\r?\n/);
  for (const raw of lines) {
    const trimmed = raw.trim();
    if (!trimmed || trimmed.startsWith('#')) continue;
    const eqIdx = trimmed.indexOf('=');
    if (eqIdx === -1) continue;
    const key = trimmed.slice(0, eqIdx).trim();
    const val = trimmed.slice(eqIdx + 1).trim();
    if (key && !(key in process.env)) {
      process.env[key] = val;
    }
  }
}

loadEnvLocal();
fs.mkdirSync(UPLOADS_DIR, { recursive: true });

const PORT = Number(process.env.PORT || process.env.FILE_SERVER_PORT || 4000);
const HOST = process.env.FILE_SERVER_HOST || '0.0.0.0';
const MAX_UPLOAD_BYTES = 50 * 1024 * 1024; // 50 MB
const MAX_MULTIPART_HEADER_BYTES = 16_384;
const MAX_MULTIPART_PARTS = 64;
const SUPABASE_URL = (process.env.EXPO_PUBLIC_SUPABASE_URL || '').replace(/\/+$/, '');
const SUPABASE_KEY = process.env.EXPO_PUBLIC_SUPABASE_PUBLISHABLE_KEY || '';

const BLOCKED_UPLOAD_EXTENSIONS = new Set([
  '.html',
  '.htm',
  '.xhtml',
  '.svg',
  '.svgz',
  '.js',
  '.mjs',
  '.cjs',
  '.xml',
  '.xsl',
  '.xslt',
  '.swf',
  '.php',
  '.jsp',
  '.asp',
  '.aspx',
  '.sh',
  '.bat',
  '.cmd',
  '.ps1',
  '.exe',
  '.dll',
]);

// MIME types safe to serve inline from /files/ user uploads (excludes active web content like HTML/JS/SVG).
const SAFE_UPLOAD_MIME_TYPES = {
  '.pdf': 'application/pdf',
  '.docx':
    'application/vnd.openxmlformats-officedocument.wordprocessingml.document',
  '.doc': 'application/msword',
  '.ppt': 'application/vnd.ms-powerpoint',
  '.pptx':
    'application/vnd.openxmlformats-officedocument.presentationml.presentation',
  '.odp': 'application/vnd.oasis.opendocument.presentation',
  '.key': 'application/vnd.apple.keynote',
  '.xls': 'application/vnd.ms-excel',
  '.xlsx':
    'application/vnd.openxmlformats-officedocument.spreadsheetml.sheet',
  '.csv': 'text/csv; charset=utf-8',
  '.txt': 'text/plain; charset=utf-8',
  '.mp4': 'video/mp4',
  '.m4v': 'video/mp4',
  '.mov': 'video/quicktime',
  '.mkv': 'video/x-matroska',
  '.webm': 'video/webm',
  '.avi': 'video/x-msvideo',
  '.3gp': 'video/3gpp',
  '.png': 'image/png',
  '.jpg': 'image/jpeg',
  '.jpeg': 'image/jpeg',
  '.webp': 'image/webp',
  '.gif': 'image/gif',
  '.heic': 'image/heic',
};

// Full static asset MIME types for the Expo Web bundle served from DIST_DIR.
const MIME_TYPES = {
  ...SAFE_UPLOAD_MIME_TYPES,
  '.html': 'text/html; charset=utf-8',
  '.js': 'application/javascript; charset=utf-8',
  '.mjs': 'application/javascript; charset=utf-8',
  '.css': 'text/css; charset=utf-8',
  '.json': 'application/json; charset=utf-8',
  '.map': 'application/json; charset=utf-8',
  '.svg': 'image/svg+xml',
  '.ico': 'image/x-icon',
  '.wasm': 'application/wasm',
  '.ttf': 'font/ttf',
  '.otf': 'font/otf',
  '.woff': 'font/woff',
  '.woff2': 'font/woff2',
  '.zip': 'application/zip',
};

function sendJson(res, statusCode, payload) {
  const body = JSON.stringify(payload);
  res.writeHead(statusCode, {
    'Content-Type': 'application/json; charset=utf-8',
    'Content-Length': Buffer.byteLength(body),
    'X-Content-Type-Options': 'nosniff',
    'Referrer-Policy': 'no-referrer',
    'Access-Control-Allow-Origin': '*',
    'Access-Control-Allow-Methods': 'GET, HEAD, POST, DELETE, OPTIONS',
    'Access-Control-Allow-Headers':
      'Authorization, Content-Type, X-File-Name, X-Course-Code, X-Mime-Type',
  });
  res.end(body);
}

function setCorsHeaders(res) {
  res.setHeader('Access-Control-Allow-Origin', '*');
  res.setHeader(
    'Access-Control-Allow-Methods',
    'GET, HEAD, POST, DELETE, OPTIONS'
  );
  res.setHeader(
    'Access-Control-Allow-Headers',
    'Authorization, Content-Type, X-File-Name, X-Course-Code, X-Mime-Type'
  );
  res.setHeader('X-Content-Type-Options', 'nosniff');
  res.setHeader('Referrer-Policy', 'no-referrer');
}

async function verifyPublisherRole(req) {
  if (!SUPABASE_URL || !SUPABASE_KEY) {
    return { ok: false, status: 500, error: 'Server missing Supabase config.' };
  }
  const authHeader = req.headers.authorization || '';
  const match = /^Bearer\s+(.+)$/i.exec(authHeader);
  const token = match ? match[1].trim() : '';
  if (!token) {
    return {
      ok: false,
      status: 401,
      error: 'Authentication required to manage server files.',
    };
  }

  const userRes = await fetch(`${SUPABASE_URL}/auth/v1/user`, {
    headers: {
      apikey: SUPABASE_KEY,
      Authorization: `Bearer ${token}`,
    },
  });

  if (!userRes.ok) {
    return { ok: false, status: 401, error: 'Invalid or expired session token.' };
  }

  const userData = await userRes.json();
  const userId = userData?.id;
  if (!userId) {
    return { ok: false, status: 401, error: 'Unable to resolve user identity.' };
  }

  const profRes = await fetch(
    `${SUPABASE_URL}/rest/v1/profiles?id=eq.${encodeURIComponent(userId)}&select=role,room_id`,
    {
      headers: {
        apikey: SUPABASE_KEY,
        Authorization: `Bearer ${token}`,
      },
    }
  );

  if (!profRes.ok) {
    return {
      ok: false,
      status: 403,
      error: 'Unable to verify user permissions.',
    };
  }

  const rows = await profRes.json();
  const profile = Array.isArray(rows) ? rows[0] : null;
  const userRole = profile?.role ?? null;
  if (userRole !== 'admin' && userRole !== 'cr_faculty') {
    return {
      ok: false,
      status: 403,
      error: 'Only Admins or CR / Faculty can upload or delete server files.',
    };
  }

  return {
    ok: true,
    userId,
    role: userRole,
    roomId: profile?.room_id ?? null,
    token,
  };
}

function readRequestBody(req, maxBytes) {
  return new Promise((resolve, reject) => {
    const contentLength = Number(req.headers['content-length']);
    if (Number.isFinite(contentLength) && contentLength > maxBytes) {
      reject(Object.assign(new Error('File exceeds 50 MB limit.'), { status: 413 }));
      req.destroy();
      return;
    }

    const chunks = [];
    let total = 0;
    let settled = false;

    const fail = (err) => {
      if (settled) return;
      settled = true;
      reject(err);
    };

    req.on('data', (chunk) => {
      if (settled) return;
      total += chunk.length;
      if (total > maxBytes) {
        fail(Object.assign(new Error('File exceeds 50 MB limit.'), { status: 413 }));
        req.destroy();
        return;
      }
      chunks.push(chunk);
    });

    req.on('end', () => {
      if (settled) return;
      settled = true;
      resolve(Buffer.concat(chunks));
    });
    req.on('aborted', () => {
      fail(Object.assign(new Error('Upload aborted by client.'), { status: 400 }));
    });
    req.on('error', fail);
  });
}

function parseMultipart(buffer, boundary) {
  if (!boundary || boundary.length > 256) {
    throw Object.assign(new Error('Invalid multipart boundary.'), { status: 400 });
  }

  const boundaryBuf = Buffer.from(`--${boundary}`);
  const headerSep = Buffer.from('\r\n\r\n');
  let pos = buffer.indexOf(boundaryBuf);
  const fields = Object.create(null);
  let file = null;
  let partCount = 0;

  while (pos !== -1) {
    pos += boundaryBuf.length;
    if (buffer.subarray(pos, pos + 2).equals(Buffer.from('--'))) break;
    if (buffer.subarray(pos, pos + 2).equals(Buffer.from('\r\n'))) pos += 2;

    partCount += 1;
    if (partCount > MAX_MULTIPART_PARTS) {
      throw Object.assign(new Error('Too many multipart parts.'), { status: 400 });
    }

    const headerEnd = buffer.indexOf(headerSep, pos);
    if (headerEnd === -1) break;
    if (headerEnd - pos > MAX_MULTIPART_HEADER_BYTES) {
      throw Object.assign(new Error('Multipart part headers too large.'), {
        status: 400,
      });
    }

    const headerStr = buffer.subarray(pos, headerEnd).toString('utf8');
    if (headerStr.length > MAX_MULTIPART_HEADER_BYTES) {
      throw Object.assign(new Error('Multipart part headers too large.'), {
        status: 400,
      });
    }

    const dataStart = headerEnd + headerSep.length;
    const nextBoundary = buffer.indexOf(boundaryBuf, dataStart);
    if (nextBoundary === -1) break;

    let dataEnd = nextBoundary;
    if (
      dataEnd - dataStart >= 2 &&
      buffer[dataEnd - 2] === 13 &&
      buffer[dataEnd - 1] === 10
    ) {
      dataEnd -= 2;
    }

    const nameMatch = /name="([^"]{1,256})"/i.exec(headerStr);
    const fileMatch = /filename="([^"]{0,512})"/i.exec(headerStr);
    const typeMatch = /content-type:[ \t]*([^\r\n;]{1,256})/i.exec(headerStr);
    const fieldName = nameMatch ? nameMatch[1] : '';
    const partBuf =
      dataEnd > dataStart ? buffer.subarray(dataStart, dataEnd) : Buffer.alloc(0);

    if (fileMatch) {
      file = {
        fieldName,
        fileName: fileMatch[1] || 'upload.bin',
        mimeType: typeMatch ? typeMatch[1].trim() : 'application/octet-stream',
        data: partBuf,
      };
    } else if (fieldName && partBuf.length <= MAX_MULTIPART_HEADER_BYTES) {
      fields[fieldName] = partBuf.toString('utf8');
    }

    pos = nextBoundary;
  }

  return { fields, file };
}

function resolvePublicBaseUrl(req) {
  const envUrl = (process.env.EXPO_PUBLIC_FILE_SERVER_URL || '')
    .trim()
    .replace(/\/+$/, '');
  if (envUrl) return envUrl;

  const trustProxy = process.env.TRUST_PROXY === 'true';
  const rawProto = trustProxy
    ? String(req.headers['x-forwarded-proto'] || '')
        .split(',')[0]
        .trim()
        .toLowerCase()
    : 'http';
  const proto = rawProto === 'https' || rawProto === 'http' ? rawProto : 'http';

  const rawHost = String(
    (trustProxy ? req.headers['x-forwarded-host'] : '') || req.headers.host || ''
  )
    .split(',')[0]
    .trim();

  if (rawHost && /^[a-zA-Z0-9.-]+(:\d{1,5})?$/.test(rawHost)) {
    return `${proto}://${rawHost}`;
  }
  return `http://localhost:${PORT}`;
}

function resolveSafePath(rootDir, relPath) {
  let decoded;
  try {
    decoded = relPath
      .split('/')
      .filter(Boolean)
      .map((seg) => decodeURIComponent(seg))
      .join(path.sep);
  } catch {
    return null;
  }
  if (decoded.includes('\0')) return null;

  const fullPath = path.resolve(rootDir, decoded);
  const normalizedRoot = path.resolve(rootDir) + path.sep;
  if (fullPath !== path.resolve(rootDir) && !fullPath.startsWith(normalizedRoot)) {
    return null;
  }
  return fullPath;
}

function serveStaticFile(req, res, filePath, cacheControl) {
  const stat = fs.statSync(filePath);
  const ext = path.extname(filePath).toLowerCase();
  const mime = MIME_TYPES[ext] || 'application/octet-stream';

  res.writeHead(200, {
    'Content-Type': mime,
    'Content-Length': stat.size,
    'Cache-Control': cacheControl,
    'X-Content-Type-Options': 'nosniff',
    'Referrer-Policy': 'no-referrer',
  });

  if (req.method === 'HEAD') {
    res.end();
    return;
  }

  fs.createReadStream(filePath).pipe(res);
}

const server = http.createServer(async (req, res) => {
  try {
    setCorsHeaders(res);
    if (req.method === 'OPTIONS') {
      res.writeHead(204);
      res.end();
      return;
    }

    const parsedUrl = new URL(req.url || '/', `http://localhost:${PORT}`);
    const pathname = parsedUrl.pathname;

    if ((req.method === 'GET' || req.method === 'HEAD') && pathname === '/health') {
      const payload = {
        ok: true,
        service: 'academics-file-server',
        uploadsDir: UPLOADS_DIR,
        webDistReady: fs.existsSync(path.join(DIST_DIR, 'index.html')),
      };
      if (req.method === 'HEAD') {
        const body = JSON.stringify(payload);
        res.writeHead(200, {
          'Content-Type': 'application/json; charset=utf-8',
          'Content-Length': Buffer.byteLength(body),
          'X-Content-Type-Options': 'nosniff',
          'Referrer-Policy': 'no-referrer',
        });
        res.end();
        return;
      }
      sendJson(res, 200, payload);
      return;
    }

    if (req.method === 'POST' && pathname === '/upload') {
      const auth = await verifyPublisherRole(req);
      if (!auth.ok) {
        sendJson(res, auth.status, { error: auth.error });
        return;
      }

      const rawBody = await readRequestBody(req, MAX_UPLOAD_BYTES);
      const contentType = String(req.headers['content-type'] || '');
      let fileBuffer = null;
      let originalName = String(req.headers['x-file-name'] || 'document.bin');
      let courseCodeRaw = String(req.headers['x-course-code'] || 'GEN');

      if (contentType.toLowerCase().includes('multipart/form-data')) {
        const boundaryMatch = /boundary=(?:"([^"]+)"|([^;\s]+))/i.exec(
          contentType
        );
        if (!boundaryMatch) {
          sendJson(res, 400, { error: 'Missing multipart boundary header.' });
          return;
        }
        const boundary = boundaryMatch[1] || boundaryMatch[2];
        const parsed = parseMultipart(rawBody, boundary);
        if (!parsed.file || !parsed.file.data.length) {
          sendJson(res, 400, { error: 'No uploaded file found in request.' });
          return;
        }
        fileBuffer = parsed.file.data;
        originalName = parsed.fields.fileName || parsed.file.fileName;
        courseCodeRaw = parsed.fields.courseCode || courseCodeRaw;
      } else {
        if (!rawBody.length) {
          sendJson(res, 400, { error: 'Empty upload payload.' });
          return;
        }
        fileBuffer = rawBody;
      }

      const cleanCourseCode =
        courseCodeRaw.replace(/[^a-zA-Z0-9_-]/g, '').toUpperCase() || 'GEN';
      const rawBaseName = path
        .basename(String(originalName || ''))
        .trim()
        .replace(/\.+$/, '');
      const safeName =
        rawBaseName.replace(/[^a-zA-Z0-9._-]/g, '_') || 'upload.bin';
      const uploadExt = path.extname(safeName).toLowerCase();
      if (BLOCKED_UPLOAD_EXTENSIONS.has(uploadExt)) {
        sendJson(res, 415, { error: 'Unsupported or unsafe file type.' });
        return;
      }

      const randHex = crypto.randomBytes(6).toString('hex');
      const savedFileName = `${Date.now()}-${randHex}-${safeName}`;
      const targetDir = path.join(UPLOADS_DIR, cleanCourseCode);
      fs.mkdirSync(targetDir, { recursive: true });

      const diskPath = path.join(targetDir, savedFileName);
      fs.writeFileSync(diskPath, fileBuffer);

      const storagePath = `${cleanCourseCode}/${savedFileName}`;
      const fileUrl = `${resolvePublicBaseUrl(req)}/files/${storagePath}`;

      sendJson(res, 201, {
        storagePath,
        fileUrl,
        sizeBytes: fileBuffer.length,
        fileName: savedFileName,
      });
      return;
    }

    if (pathname.startsWith('/files/')) {
      const relPath = pathname.slice('/files/'.length);
      const diskPath = resolveSafePath(UPLOADS_DIR, relPath);
      if (!diskPath) {
        sendJson(res, 400, { error: 'Invalid file path.' });
        return;
      }

      if (req.method === 'DELETE') {
        const decodedRelPath = path
          .relative(UPLOADS_DIR, diskPath)
          .split(path.sep)
          .join('/');
        if (!decodedRelPath || decodedRelPath.startsWith('..')) {
          sendJson(res, 400, { error: 'Invalid file path.' });
          return;
        }

        const auth = await verifyPublisherRole(req);
        if (!auth.ok) {
          sendJson(res, auth.status, { error: auth.error });
          return;
        }
        if (auth.role !== 'admin') {
          const assetRes = await fetch(
            `${SUPABASE_URL}/rest/v1/assets?storage_path=eq.${encodeURIComponent(decodedRelPath)}&select=room_id,created_by`,
            {
              headers: {
                apikey: SUPABASE_KEY,
                Authorization: `Bearer ${auth.token}`,
              },
            }
          );
          if (!assetRes.ok) {
            sendJson(res, 403, { error: 'Unable to verify file ownership.' });
            return;
          }
          const assets = await assetRes.json();
          const hasAccess =
            Array.isArray(assets) &&
            assets.some(
              (asset) =>
                asset.created_by === auth.userId ||
                (auth.roomId && asset.room_id === auth.roomId)
            );
          if (!hasAccess) {
            sendJson(res, 403, {
              error: 'You do not have permission to delete this file.',
            });
            return;
          }
        }
        if (fs.existsSync(diskPath) && fs.statSync(diskPath).isFile()) {
          fs.unlinkSync(diskPath);
        }
        sendJson(res, 200, { deleted: true });
        return;
      }

      if (req.method === 'GET' || req.method === 'HEAD') {
        if (!fs.existsSync(diskPath) || !fs.statSync(diskPath).isFile()) {
          sendJson(res, 404, { error: 'File not found on server.' });
          return;
        }
        const stat = fs.statSync(diskPath);
        const ext = path.extname(diskPath).toLowerCase();
        const safeMime = SAFE_UPLOAD_MIME_TYPES[ext];
        const mime = safeMime || 'application/octet-stream';
        const disposition = safeMime ? 'inline' : 'attachment';
        const safeDispName =
          path.basename(diskPath).replace(/[\x00-\x1f\x7f"\\;]/g, '_') || 'file';

        res.writeHead(200, {
          'Content-Type': mime,
          'Content-Length': stat.size,
          'Content-Disposition': `${disposition}; filename="${safeDispName}"`,
          'Cache-Control': 'public, max-age=3600',
          'X-Content-Type-Options': 'nosniff',
          'Referrer-Policy': 'no-referrer',
        });

        if (req.method === 'HEAD') {
          res.end();
          return;
        }

        fs.createReadStream(diskPath).pipe(res);
        return;
      }
    }

    if (
      (req.method === 'GET' || req.method === 'HEAD') &&
      fs.existsSync(DIST_DIR)
    ) {
      const relDistPath = pathname.replace(/^\/+/, '');
      const candidatePath = resolveSafePath(DIST_DIR, relDistPath);
      if (
        candidatePath &&
        fs.existsSync(candidatePath) &&
        fs.statSync(candidatePath).isFile()
      ) {
        const ext = path.extname(candidatePath).toLowerCase();
        const cache =
          ext === '.html'
            ? 'no-cache'
            : pathname.startsWith('/_expo/')
            ? 'public, max-age=31536000, immutable'
            : 'public, max-age=3600';
        serveStaticFile(req, res, candidatePath, cache);
        return;
      }

      const indexPath = path.join(DIST_DIR, 'index.html');
      if (!path.extname(pathname) && fs.existsSync(indexPath)) {
        serveStaticFile(req, res, indexPath, 'no-cache');
        return;
      }
    }

    sendJson(res, 404, { error: 'Endpoint not found.' });
  } catch (err) {
    const status = err?.status || 500;
    sendJson(res, status, {
      error: err?.message || 'Unexpected file server error.',
    });
  }
});

server.listen(PORT, HOST, () => {
  console.log(
    `AcademicHub File Server listening on http://${HOST}:${PORT} (uploads: ${UPLOADS_DIR})`
  );
});
