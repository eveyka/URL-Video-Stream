import express from 'express';
import cors from 'cors';
import fetch from 'node-fetch';
import { S3Client, PutObjectCommand } from '@aws-sdk/client-s3';
import dotenv from 'dotenv';

dotenv.config();

const app = express();
app.use(cors());
app.use(express.json());

const PORT = process.env.PORT || 3000;

const R2_ACCOUNT_ID = process.env.R2_ACCOUNT_ID || '';
const R2_ACCESS_KEY_ID = process.env.R2_ACCESS_KEY_ID || '';
const R2_SECRET_ACCESS_KEY = process.env.R2_SECRET_ACCESS_KEY || '';
const R2_BUCKET_NAME = process.env.R2_BUCKET_NAME || 'song';
const WORKER_URL = process.env.WORKER_URL || 'https://link-sever.baniarohan009.workers.dev';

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
  return str
    .toLowerCase()
    .replace(/[^a-z0-9]+/g, '_')
    .replace(/^_+|_+$/g, '')
    .substring(0, 80);
}

app.get('/', (req, res) => {
  res.send('Link Saver Render High-Speed HLS to R2 Server is Running 🚀');
});

// Helper function to process single video upload
async function processSingleLectureUpload(videoUrl, title, thumbnailUrl) {
  if (!videoUrl) return null;
  const cleanTitle = title || 'VidCloud Lecture';
  const cleanName = sanitizeKey(cleanTitle);
  const videoKey = `videos/${cleanName}.mp4`;
  const thumbKey = `thumbnails/${cleanName}.jpg`;

  console.log(`[Render Server] Processing: ${cleanTitle}`);

  const m3u8Url = videoUrl.replace(/\.mpd(?=[?#]|$)/, '.m3u8');
  const masterRes = await fetch(m3u8Url, {
    headers: {
      'User-Agent': 'Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36',
      'Referer': 'https://vidcloud.eu.org/',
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
      'Referer': 'https://vidcloud.eu.org/',
    },
  });
  const varText = await varRes.text();
  const segments = varText
    .split('\n')
    .map(l => l.trim())
    .filter(l => l.length > 0 && !l.startsWith('#'));

  const buffers = [];
  let totalBytes = 0;
  const batchSize = 16;

  for (let i = 0; i < segments.length; i += batchSize) {
    const batch = segments.slice(i, i + batchSize);
    const batchPromises = batch.map(async segPath => {
      const segUrl = new URL(segPath, variantUrl).href;
      try {
        const segRes = await fetch(segUrl, {
          headers: {
            'User-Agent': 'Mozilla/5.0 (Windows NT 10.0; Win64; x64)',
            'Referer': 'https://vidcloud.eu.org/',
          },
        });
        if (segRes.ok) {
          const arrayBuf = await segRes.arrayBuffer();
          return Buffer.from(arrayBuf);
        }
      } catch (_) {}
      return null;
    });

    const results = await Promise.all(batchPromises);
    for (const buf of results) {
      if (buf) {
        buffers.push(buf);
        totalBytes += buf.length;
      }
    }
  }

  const fullVideoBuffer = Buffer.concat(buffers);
  const totalMb = (totalBytes / (1024 * 1024)).toFixed(1);

  let r2VideoUrl = '';
  if (s3Client) {
    await s3Client.send(
      new PutObjectCommand({
        Bucket: R2_BUCKET_NAME,
        Key: videoKey,
        Body: fullVideoBuffer,
        ContentType: 'video/mp4',
      })
    );
    r2VideoUrl = `${WORKER_URL.replace(/\/$/, '')}/r2-stream?key=${encodeURIComponent(videoKey)}`;
  } else {
    const uploadWorkerUri = `${WORKER_URL.replace(/\/$/, '')}/upload-binary-r2?key=${encodeURIComponent(videoKey)}&contentType=video/mp4`;
    const upRes = await fetch(uploadWorkerUri, {
      method: 'POST',
      headers: { 'Content-Type': 'video/mp4' },
      body: fullVideoBuffer,
    });
    const upData = await upRes.json();
    r2VideoUrl = upData.r2Url || `${WORKER_URL.replace(/\/$/, '')}/r2-stream?key=${encodeURIComponent(videoKey)}`;
  }

  // Upload Thumbnail Image as well
  let r2ThumbUrl = '';
  if (thumbnailUrl) {
    try {
      const imgRes = await fetch(thumbnailUrl, {
        headers: { 'Referer': 'https://vidcloud.eu.org/' },
      });
      if (imgRes.ok) {
        const imgBuf = Buffer.from(await imgRes.arrayBuffer());
        if (s3Client) {
          await s3Client.send(
            new PutObjectCommand({
              Bucket: R2_BUCKET_NAME,
              Key: thumbKey,
              Body: imgBuf,
              ContentType: 'image/jpeg',
            })
          );
        } else {
          const tUri = `${WORKER_URL.replace(/\/$/, '')}/upload-binary-r2?key=${encodeURIComponent(thumbKey)}&contentType=image/jpeg`;
          await fetch(tUri, { method: 'POST', body: imgBuf });
        }
        r2ThumbUrl = `${WORKER_URL.replace(/\/$/, '')}/r2-stream?key=${encodeURIComponent(thumbKey)}`;
      }
    } catch (_) {}
  }

  console.log(`[Render Server] SAVED TO R2 (${totalMb} MB): ${cleanTitle}`);
  return {
    success: true,
    title: cleanTitle,
    r2VideoUrl: r2VideoUrl,
    r2ThumbnailUrl: r2ThumbUrl,
    fileSizeMb: parseFloat(totalMb),
  };
}

// Endpoint 1: Single High-speed HLS Upload
app.post('/upload-hls-r2', async (req, res) => {
  const { videoUrl, title, thumbnailUrl } = req.body;
  if (!videoUrl) {
    return res.status(400).json({ success: false, message: 'Missing videoUrl parameter' });
  }

  try {
    const result = await processSingleLectureUpload(videoUrl, title, thumbnailUrl);
    return res.json(result || { success: false, message: 'Upload failed' });
  } catch (err) {
    return res.status(500).json({ success: false, error: err.message });
  }
});

// Endpoint 2: INSTANT Fire & Forget Server-Side Background Uploader Endpoint
app.post('/background-batch-r2', (req, res) => {
  const { lectures } = req.body;

  // Return IMMEDIATE 200 OK response to App (100 ms execution time!)
  res.json({
    success: true,
    message: 'Server-side background R2 upload task started successfully 🚀',
    totalItems: lectures ? lectures.length : 0,
  });

  // Run full batch processing in asynchronous background process on Render server
  (async () => {
    try {
      console.log(`[Render Server Background] Processing batch upload for ${lectures ? lectures.length : 0} items...`);
      const itemsToUpload = lectures && Array.isArray(lectures) ? lectures : [];

      for (const item of itemsToUpload) {
        try {
          const videoUrl = item.videoUrl || item.originalVideoUrl || item.url;
          await processSingleLectureUpload(videoUrl, item.title, item.thumbnailUrl);
        } catch (e) {
          console.error(`[Render Server Background] Warning for ${item.title}:`, e.message);
        }
      }
      console.log(`[Render Server Background] ALL LECTURES SAVED TO R2 SILENTLY! 🎉`);
    } catch (err) {
      console.error('[Render Server Background] Error in background task:', err);
    }
  })();
});

app.listen(PORT, () => {
  console.log(`Render HLS to R2 server running on port ${PORT}`);
});
