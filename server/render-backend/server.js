import express from 'express';
import cors from 'cors';
import fetch from 'node-fetch';
import crypto from 'crypto';
import { S3Client, PutObjectCommand } from '@aws-sdk/client-s3';
import dotenv from 'dotenv';

dotenv.config();

const app = express();
app.use(cors());
app.use(express.json({ limit: '2mb' }));

const PORT = process.env.PORT || 3000;

const R2_ACCOUNT_ID = process.env.R2_ACCOUNT_ID || '';
const R2_ACCESS_KEY_ID = process.env.R2_ACCESS_KEY_ID || '';
const R2_SECRET_ACCESS_KEY = process.env.R2_SECRET_ACCESS_KEY || '';
const R2_BUCKET_NAME = process.env.R2_BUCKET_NAME || 'song';
const WORKER_URL = process.env.WORKER_URL || 'https://link-sever.baniarohan009.workers.dev';
const JWT_SECRET = process.env.JWT_SECRET || '';
const RENDER_API_TOKEN = process.env.RENDER_API_TOKEN || '';

let s3Client = null;
if (R2_ACCOUNT_ID && R2_ACCESS_KEY_ID && R2_SECRET_ACCESS_KEY) {
  s3Client = new S3Client({
    region: 'auto',
    endpoint: `https://${R2_ACCOUNT_ID}.r2.cloudflarestorage.com`,
    credentials: {
      accessKeyId: R2_ACCESS_KEY_ID,
      secretAccessKey: R2_SECRET_ACCESS_KEY,
    },
  });
}

function sanitizeKey(str) {
  return String(str || 'lecture')
    .toLowerCase()
    .replace(/[^a-z0-9]+/g, '_')
    .replace(/^_+|_+$/g, '')
    .substring(0, 80);
}

function isPrivateOrBlockedHost(hostname) {
  const host = (hostname || '').toLowerCase().trim().replace(/^\[|\]$/g, '');
  if (!host) return true;
  if (
    host === 'localhost' ||
    host.endsWith('.localhost') ||
    host.endsWith('.local') ||
    host.endsWith('.internal') ||
    host === 'metadata.google.internal'
  ) {
    return true;
  }
  const m = host.match(/^(\d{1,3})\.(\d{1,3})\.(\d{1,3})\.(\d{1,3})$/);
  if (m) {
    const [a, b] = [parseInt(m[1], 10), parseInt(m[2], 10)];
    if (a === 0 || a === 10 || a === 127 || (a === 169 && b === 254)) return true;
    if (a === 172 && b >= 16 && b <= 31) return true;
    if (a === 192 && b === 168) return true;
    if (a === 100 && b >= 64 && b <= 127) return true;
    if (a >= 224) return true;
  }
  return false;
}

function validateSafeUrl(rawUrl) {
  try {
    const parsed = new URL(String(rawUrl).trim());
    if (parsed.protocol !== 'http:' && parsed.protocol !== 'https:') return false;
    if (parsed.username || parsed.password) return false;
    if (isPrivateOrBlockedHost(parsed.hostname)) return false;
    return true;
  } catch (_) {
    return false;
  }
}

function verifyHs256Jwt(token, secret) {
  if (!token || !secret) return null;
  const parts = token.split('.');
  if (parts.length !== 3) return null;
  const [h, p, s] = parts;
  const expected = crypto
    .createHmac('sha256', secret)
    .update(`${h}.${p}`)
    .digest('base64')
    .replace(/\+/g, '-')
    .replace(/\//g, '_')
    .replace(/=+$/, '');
  const a = Buffer.from(s);
  const b = Buffer.from(expected);
  if (a.length !== b.length || !crypto.timingSafeEqual(a, b)) return null;
  try {
    const payload = JSON.parse(Buffer.from(p, 'base64url').toString('utf8'));
    if (typeof payload.exp === 'number' && payload.exp < Math.floor(Date.now() / 1000)) {
      return null;
    }
    return payload;
  } catch (_) {
    return null;
  }
}

function requireAuthMiddleware(req, res, next) {
  const authHeader = req.headers.authorization || '';
  const bearer = authHeader.startsWith('Bearer ') ? authHeader.slice(7).trim() : '';

  if (RENDER_API_TOKEN && req.headers['x-api-token'] === RENDER_API_TOKEN) {
    return next();
  }
  if (JWT_SECRET) {
    const claims = verifyHs256Jwt(bearer, JWT_SECRET);
    if (claims && claims.uid) {
      req.user = claims;
      req.authToken = bearer;
      return next();
    }
    return res.status(401).json({ success: false, message: 'Authentication required' });
  }
  if (!bearer) {
    return res.status(401).json({ success: false, message: 'Authorization Bearer token required' });
  }
  req.authToken = bearer;
  return next();
}

async function putObjectToR2(key, bodyBuffer, contentType, authToken = '') {
  if (s3Client) {
    await s3Client.send(
      new PutObjectCommand({
        Bucket: R2_BUCKET_NAME,
        Key: key,
        Body: bodyBuffer,
        ContentType: contentType,
      })
    );
    return `${WORKER_URL.replace(/\/$/, '')}/r2-stream?key=${encodeURIComponent(key)}`;
  }

  const uploadWorkerUri = `${WORKER_URL.replace(/\/$/, '')}/upload-binary-r2?key=${encodeURIComponent(key)}&contentType=${encodeURIComponent(contentType)}`;
  const headers = { 'Content-Type': contentType };
  if (authToken) headers.Authorization = `Bearer ${authToken}`;
  const upRes = await fetch(uploadWorkerUri, {
    method: 'POST',
    headers,
    body: bodyBuffer,
  });
  if (!upRes.ok) {
    throw new Error(`Worker upload failed with HTTP ${upRes.status}`);
  }
  const upData = await upRes.json();
  return upData.r2Url || `${WORKER_URL.replace(/\/$/, '')}/r2-stream?key=${encodeURIComponent(key)}`;
}

app.get('/', (req, res) => {
  res.send('Link Saver Render High-Speed HLS to R2 Server is Running 🚀');
});

// Helper function: Uploads native HLS (.m3u8 + .ts segments) to R2 without concatenating raw TS into RAM as fake MP4
async function processSingleLectureUpload(videoUrl, title, thumbnailUrl, authToken = '') {
  if (!videoUrl || !validateSafeUrl(videoUrl)) return null;
  const cleanTitle = title || 'VidCloud Lecture';
  const cleanName = sanitizeKey(cleanTitle);
  const hlsFolder = `videos/${cleanName}`;
  const playlistKey = `${hlsFolder}/playlist.m3u8`;
  const thumbKey = `thumbnails/${cleanName}.jpg`;

  console.log(`[Render Server] Processing HLS to R2: ${cleanTitle}`);

  const m3u8Url = videoUrl.replace(/\.mpd(?=[?#]|$)/, '.m3u8');
  const masterRes = await fetch(m3u8Url, {
    headers: {
      'User-Agent': 'Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36',
      Referer: 'https://vidcloud.eu.org/',
    },
  });

  if (!masterRes.ok) return null;
  const masterText = await masterRes.text();
  let variantUrl = m3u8Url;
  const variantMatch = masterText.match(/media-\d+\/stream\.m3u8/);
  if (variantMatch) {
    variantUrl = new URL(variantMatch[0], m3u8Url).href;
  }

  const varRes = await fetch(variantUrl, {
    headers: {
      'User-Agent': 'Mozilla/5.0 (Windows NT 10.0; Win64; x64)',
      Referer: 'https://vidcloud.eu.org/',
    },
  });
  if (!varRes.ok) return null;
  const varText = await varRes.text();
  const lines = varText.split('\n');

  // Collect segment entries and rewrite playlist lines to point directly to R2 segment streams
  const segmentTasks = [];
  const rewrittenLines = [];
  let segIndex = 0;
  const workerBase = WORKER_URL.replace(/\/$/, '');

  for (const rawLine of lines) {
    const trimmed = rawLine.trim();
    if (!trimmed || trimmed.startsWith('#')) {
      rewrittenLines.push(rawLine);
      continue;
    }
    const segFileName = `seg_${String(segIndex++).padStart(5, '0')}.ts`;
    const segKey = `${hlsFolder}/${segFileName}`;
    const segSourceUrl = new URL(trimmed, variantUrl).href;
    if (!validateSafeUrl(segSourceUrl)) continue;
    segmentTasks.push({ segSourceUrl, segKey });
    rewrittenLines.push(`${workerBase}/r2-stream?key=${encodeURIComponent(segKey)}`);
  }

  if (segmentTasks.length === 0) return null;

  let totalBytes = 0;
  const batchSize = 8; // Bounded concurrency — each segment buffer is GC'd after upload

  for (let i = 0; i < segmentTasks.length; i += batchSize) {
    const batch = segmentTasks.slice(i, i + batchSize);
    await Promise.all(
      batch.map(async ({ segSourceUrl, segKey }) => {
        try {
          const segRes = await fetch(segSourceUrl, {
            headers: {
              'User-Agent': 'Mozilla/5.0 (Windows NT 10.0; Win64; x64)',
              Referer: 'https://vidcloud.eu.org/',
            },
          });
          if (!segRes.ok) return;
          const segBuf = Buffer.from(await segRes.arrayBuffer());
          totalBytes += segBuf.length;
          await putObjectToR2(segKey, segBuf, 'video/mp2t', authToken);
        } catch (_) {}
      })
    );
  }

  const playlistBuffer = Buffer.from(rewrittenLines.join('\n'), 'utf8');
  const r2VideoUrl = await putObjectToR2(
    playlistKey,
    playlistBuffer,
    'application/vnd.apple.mpegurl',
    authToken
  );

  // Upload Thumbnail Image as well
  let r2ThumbUrl = '';
  if (thumbnailUrl && validateSafeUrl(thumbnailUrl)) {
    try {
      const imgRes = await fetch(thumbnailUrl, {
        headers: { Referer: 'https://vidcloud.eu.org/' },
      });
      if (imgRes.ok) {
        const imgBuf = Buffer.from(await imgRes.arrayBuffer());
        r2ThumbUrl = await putObjectToR2(thumbKey, imgBuf, 'image/jpeg', authToken);
      }
    } catch (_) {}
  }

  const totalMb = (totalBytes / (1024 * 1024)).toFixed(1);
  console.log(`[Render Server] SAVED HLS TO R2 (${totalMb} MB): ${cleanTitle}`);
  return {
    success: true,
    title: cleanTitle,
    r2VideoUrl,
    r2ThumbnailUrl: r2ThumbUrl,
    fileSizeMb: parseFloat(totalMb),
    contentType: 'application/vnd.apple.mpegurl',
  };
}

// Endpoint 1: Single High-speed HLS Upload
app.post('/upload-hls-r2', requireAuthMiddleware, async (req, res) => {
  const { videoUrl, title, thumbnailUrl } = req.body;
  if (!videoUrl || !validateSafeUrl(videoUrl)) {
    return res.status(400).json({ success: false, message: 'Missing or invalid videoUrl parameter' });
  }

  try {
    const result = await processSingleLectureUpload(videoUrl, title, thumbnailUrl, req.authToken);
    return res.json(result || { success: false, message: 'Upload failed' });
  } catch (err) {
    return res.status(500).json({ success: false, error: err.message });
  }
});

// Endpoint 2: Server-Side Background Uploader Endpoint
app.post('/background-batch-r2', requireAuthMiddleware, (req, res) => {
  const { lectures } = req.body;
  const authToken = req.authToken;

  res.json({
    success: true,
    message: 'Server-side background R2 upload task started successfully 🚀',
    totalItems: Array.isArray(lectures) ? lectures.length : 0,
  });

  (async () => {
    try {
      const itemsToUpload = Array.isArray(lectures) ? lectures : [];
      for (const item of itemsToUpload) {
        try {
          const videoUrl = item.videoUrl || item.originalVideoUrl || item.url;
          if (!videoUrl || !validateSafeUrl(videoUrl)) continue;
          await processSingleLectureUpload(videoUrl, item.title, item.thumbnailUrl, authToken);
        } catch (e) {
          console.error(`[Render Server Background] Warning for ${item.title}:`, e.message);
        }
      }
    } catch (err) {
      console.error('[Render Server Background] Error in background task:', err);
    }
  })();
});

app.listen(PORT, () => {
  console.log(`Render HLS to R2 server running on port ${PORT}`);
});
