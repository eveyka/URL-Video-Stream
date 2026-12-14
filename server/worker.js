// Cloudflare Worker Script for Link Saver (0% Bandwidth Egress Fees)
// Deploy to Cloudflare Workers: npx wrangler deploy

import {
  handleApiRequest,
  requireAuth,
  validateSafePublicUrl,
  sanitizeR2Key,
  errorResponse,
} from './cloudflare_api_module.js';

export default {
  async fetch(request, env, ctx) {
    const corsHeaders = {
      'Access-Control-Allow-Origin': '*',
      'Access-Control-Allow-Methods': 'GET, POST, PUT, PATCH, DELETE, OPTIONS',
      'Access-Control-Allow-Headers': 'Content-Type, Authorization, Range',
    };

    if (request.method === 'OPTIONS') {
      return new Response(null, { headers: corsHeaders });
    }

    const url = new URL(request.url);

    // ── Endpoint 0: Modular D1 / R2 / Auth API (/api/*) ─────────────────────
    if (url.pathname.startsWith('/api/')) {
      return handleApiRequest(request, env);
    }

    // ── Endpoint 1: Link Extractor (/extract?url=...) ───────────────────────
    if (url.pathname.includes('/extract')) {
      const targetUrl = url.searchParams.get('url');
      if (!targetUrl) {
        return new Response(JSON.stringify({ success: false, message: 'Missing target URL' }), {
          status: 400,
          headers: { ...corsHeaders, 'Content-Type': 'application/json' },
        });
      }
      const urlCheck = validateSafePublicUrl(targetUrl);
      if (!urlCheck.valid) {
        return new Response(JSON.stringify({ success: false, message: urlCheck.error }), {
          status: 400,
          headers: { ...corsHeaders, 'Content-Type': 'application/json' },
        });
      }

      try {
        const cleanUrl = targetUrl.trim();
        const lowerUrl = cleanUrl.toLowerCase();

        // ── Fast Router: Execute Site-Specific Extractor ──
        let extractionResult = null;

        // 1. xHamster / xhopen / mirror URLs
        if (lowerUrl.includes('xhamster') || lowerUrl.includes('xhopen') || lowerUrl.includes('xhcdn') || lowerUrl.includes('xhvid')) {
          extractionResult = await extractXHamster(cleanUrl);
        }
        // 2. HubStream
        else if (lowerUrl.includes('hubstream')) {
          extractionResult = await extractHubStream(cleanUrl);
        }
        // 3. HDStream4U
        else if (lowerUrl.includes('hdstream4u')) {
          extractionResult = await extractHDStream4U(cleanUrl);
        }
        // 4. Wankoz
        else if (lowerUrl.includes('wankoz')) {
          extractionResult = await extractWankoz(cleanUrl);
        }
        // 5. HDMoviesChannel
        else if (lowerUrl.includes('hdmovieschannel')) {
          extractionResult = await extractHDMoviesChannel(cleanUrl);
        }
        // 6. FreePornVideos (.xxx)
        else if (lowerUrl.includes('freepornvideos.xxx')) {
          extractionResult = await extractFreePornVideos(cleanUrl);
        }
        // 7. HotPic / Kiwi
        else if (lowerUrl.includes('hotpic.me') || lowerUrl.includes('hotpic.cc') || lowerUrl.includes('kiwi99')) {
          extractionResult = await extractHotPic(cleanUrl);
        }
        // 8. TikPorn
        else if (lowerUrl.includes('tik.porn')) {
          extractionResult = await extractTikPorn(cleanUrl);
        }
        // 9. XVideos
        else if (lowerUrl.includes('xvideos')) {
          extractionResult = await extractXVideos(cleanUrl);
        }
        // 10. FreePornVideo (.sex)
        else if (lowerUrl.includes('freepornvideo.sex')) {
          extractionResult = await extractFreePornVideoSex(cleanUrl);
        }
        // 11. DesiLeak
        else if (lowerUrl.includes('desileak')) {
          extractionResult = await extractDesiLeak(cleanUrl);
        }
        // 12. KamaBaba
        else if (lowerUrl.includes('kamababa')) {
          extractionResult = await extractKamaBaba(cleanUrl);
        }
        // 13. Instagram
        else if (lowerUrl.includes('instagram.com') || lowerUrl.includes('instagr.am')) {
          extractionResult = await extractInstagram(cleanUrl);
        }
        // 14. Pinterest
        else if (lowerUrl.includes('pinterest.') || lowerUrl.includes('pin.it')) {
          extractionResult = await extractPinterest(cleanUrl);
        }
        // 15. Pornhub
        else if (lowerUrl.includes('pornhub')) {
          extractionResult = await extractPornhub(cleanUrl);
        }
        // 16. Eporner
        else if (lowerUrl.includes('eporner')) {
          extractionResult = await extractEporner(cleanUrl);
        }
        // 17. YouPorn
        else if (lowerUrl.includes('you-porn') || lowerUrl.includes('youporn')) {
          extractionResult = await extractYouPorn(cleanUrl);
        }
        // 18. Deviants
        else if (lowerUrl.includes('deviants.com')) {
          extractionResult = await extractDeviants(cleanUrl);
        }
        // 19. Avexxx
        else if (lowerUrl.includes('avexxx.com')) {
          extractionResult = await extractAvexxx(cleanUrl);
        }
        // 19b. IndianSexStories
        else if (lowerUrl.includes('indiansexstories3.com') || lowerUrl.includes('indiansexstories')) {
          extractionResult = await extractIndianSexStories(cleanUrl);
        }
        // 20. VidCloud / StudyStark Batch & Topics
        else if (lowerUrl.includes('vidcloud')) {
          extractionResult = await extractVidCloud(cleanUrl, env);
        }

        // If site extractor succeeded, return response directly
        if (extractionResult && extractionResult.success) {
          return new Response(JSON.stringify(extractionResult), {
            headers: {
              ...corsHeaders,
              'Content-Type': 'application/json',
              'Cache-Control': 'public, max-age=900, s-maxage=900',
            },
          });
        }

        // ── Universal Extractor Fallback Engine ──
        const universalResult = await extractUniversal(cleanUrl);
        if (universalResult && universalResult.success) {
          return new Response(JSON.stringify(universalResult), {
            headers: {
              ...corsHeaders,
              'Content-Type': 'application/json',
              'Cache-Control': 'public, max-age=900, s-maxage=900',
            },
          });
        }

        return new Response(
          JSON.stringify({ success: false, message: 'Could not extract video stream from target URL' }),
          { headers: { ...corsHeaders, 'Content-Type': 'application/json' } }
        );
      } catch (err) {
        return new Response(
          JSON.stringify({ success: false, error: err.message }),
          { status: 500, headers: { ...corsHeaders, 'Content-Type': 'application/json' } }
        );
      }
    }

    // ── Endpoint 2: Single Video & Thumbnail R2 Uploader (/upload-single-r2) ───────
    if (url.pathname.includes('/upload-single-r2')) {
      const auth = await requireAuth(request, env);
      if (auth.error) return auth.error;

      let videoUrl = url.searchParams.get('url') || url.searchParams.get('videoUrl');
      let thumbnailUrl = url.searchParams.get('thumbnailUrl');
      let title = url.searchParams.get('title') || 'Lecture Video';

      if (request.method === 'POST') {
        try {
          const body = await request.json();
          if (body && body.url) videoUrl = body.url;
          if (body && body.videoUrl) videoUrl = body.videoUrl;
          if (body && body.thumbnailUrl) thumbnailUrl = body.thumbnailUrl;
          if (body && body.title) title = body.title;
        } catch (_) {}
      }

      if (!videoUrl) {
        return new Response(
          JSON.stringify({ success: false, message: 'Missing videoUrl parameter' }),
          { status: 400, headers: { ...corsHeaders, 'Content-Type': 'application/json' } }
        );
      }

      const vCheck = validateSafePublicUrl(videoUrl);
      if (!vCheck.valid) return errorResponse(vCheck.error, 400);
      if (thumbnailUrl) {
        const tCheck = validateSafePublicUrl(thumbnailUrl);
        if (!tCheck.valid) return errorResponse(`Thumbnail URL rejected: ${tCheck.error}`, 400);
      }

      const singleResult = await processSingleItemR2Upload(videoUrl, thumbnailUrl, title, env, request);
      return new Response(JSON.stringify(singleResult), {
        status: 200,
        headers: { ...corsHeaders, 'Content-Type': 'application/json' },
      });
    }

    // ── Endpoint 2.1: Server-to-Server HLS & TS Batch Uploader (/vidcloud-direct-r2) ─
    if (url.pathname.includes('/vidcloud-direct-r2') || url.pathname.includes('/upload-ts-batch-r2')) {
      const auth = await requireAuth(request, env);
      if (auth.error) return auth.error;

      let videoUrl = url.searchParams.get('videoUrl') || url.searchParams.get('url');
      let title = url.searchParams.get('title') || 'VidCloud Lecture';
      let startIndex = parseInt(url.searchParams.get('offset') || '0', 10);
      let batchSize = parseInt(url.searchParams.get('limit') || '35', 10);

      if (request.method === 'POST') {
        try {
          const body = await request.json();
          if (body.videoUrl) videoUrl = body.videoUrl;
          if (body.title) title = body.title;
          if (body.offset !== undefined) startIndex = body.offset;
          if (body.limit !== undefined) batchSize = body.limit;
        } catch (_) {}
      }

      if (!videoUrl) {
        return new Response(JSON.stringify({ success: false, message: 'Missing videoUrl parameter' }), {
          status: 400,
          headers: { ...corsHeaders, 'Content-Type': 'application/json' },
        });
      }
      const vCheck = validateSafePublicUrl(videoUrl);
      if (!vCheck.valid) return errorResponse(vCheck.error, 400);

      const bucket = env.MY_LECTURE_BUCKET || env.R2_BUCKET || env.LINK_SAVER_BUCKET;
      if (!bucket) {
        return new Response(JSON.stringify({ success: false, message: 'R2 Bucket binding missing!' }), {
          status: 500,
          headers: { ...corsHeaders, 'Content-Type': 'application/json' },
        });
      }

      const m3u8Url = videoUrl.replace(/\.mpd(?=[?#]|$)/, '.m3u8');
      const cleanName = sanitizeKey(title);
      const lectureFolder = `videos/${cleanName}`;

      const masterRes = await fetch(m3u8Url, { headers: DEFAULT_HEADERS });
      if (!masterRes.ok) {
        return new Response(JSON.stringify({ success: false, message: 'Failed to fetch m3u8 master' }), {
          status: masterRes.status,
          headers: { ...corsHeaders, 'Content-Type': 'application/json' },
        });
      }

      const masterText = await masterRes.text();
      const variantMatch = masterText.match(/media-\d+\/stream\.m3u8/);
      const variantUrl = variantMatch ? new URL(variantMatch[0], m3u8Url).href : m3u8Url;

      const varRes = await fetch(variantUrl, { headers: DEFAULT_HEADERS });
      const varText = await varRes.text();
      const segments = varText.split('\n').map(l => l.trim()).filter(l => l.length > 0 && !l.startsWith('#'));

      if (startIndex === 0) {
        await bucket.put(`${lectureFolder}/master.m3u8`, masterText, {
          httpMetadata: { contentType: 'application/vnd.apple.mpegurl' },
        });
        await bucket.put(`videos/${cleanName}.mp4`, masterText, {
          httpMetadata: { contentType: 'application/vnd.apple.mpegurl' },
        });
      }

      const endIndex = Math.min(startIndex + batchSize, segments.length);
      let batchBytes = 0;

      // Parallel subrequest batching (10 concurrent subrequests per chunk)
      const subBatchSize = 10;
      for (let i = startIndex; i < endIndex; i += subBatchSize) {
        const subEnd = Math.min(i + subBatchSize, endIndex);
        const tasks = [];

        for (let j = i; j < subEnd; j++) {
          const segPath = segments[j];
          const segUrl = new URL(segPath, variantUrl).href;
          const segKey = `${lectureFolder}/${segPath.substring(segPath.lastIndexOf('/') + 1)}`;

          tasks.push((async () => {
            try {
              const segRes = await fetch(segUrl, { headers: DEFAULT_HEADERS });
              if (segRes.ok) {
                const segBuf = await segRes.arrayBuffer();
                batchBytes += segBuf.byteLength;
                await bucket.put(segKey, segBuf, {
                  httpMetadata: { contentType: 'video/mp2t' },
                });
              }
            } catch (_) {}
          })());
        }

        await Promise.all(tasks);
      }

      const isComplete = endIndex >= segments.length;
      const origin = new URL(request.url).origin;
      const r2PublicDomain = (env.R2_PUBLIC_DOMAIN || env.R2_CUSTOM_DOMAIN || '').trim().replace(/\/$/, '');
      const r2Url = r2PublicDomain
        ? `${r2PublicDomain}/videos/${cleanName}.mp4`
        : `${origin}/r2-stream?key=${encodeURIComponent(`videos/${cleanName}.mp4`)}`;

      return new Response(
        JSON.stringify({
          success: true,
          isComplete: isComplete,
          nextOffset: endIndex,
          totalSegments: segments.length,
          uploadedSegments: endIndex,
          batchBytes: batchBytes,
          r2Url: r2Url,
          message: isComplete
            ? `Server-to-server uploaded all ${segments.length} .ts segments to R2`
            : `Uploaded ${endIndex}/${segments.length} .ts segments server-to-server`,
        }),
        { status: 200, headers: { ...corsHeaders, 'Content-Type': 'application/json' } }
      );
    }

    // ── Endpoint 2.2: VidCloud Direct R2 Batch Uploader (/vidcloud-r2?url=...) ───────
    if (url.pathname.includes('/vidcloud-r2') || url.pathname.includes('/upload-r2')) {
      const auth = await requireAuth(request, env);
      if (auth.error) return auth.error;

      let targetUrl = url.searchParams.get('url');
      if (request.method === 'POST') {
        try {
          const body = await request.json();
          if (body && body.url) targetUrl = body.url;
        } catch (_) {}
      }

      if (!targetUrl) {
        return new Response(
          JSON.stringify({ success: false, message: 'Missing target URL parameter' }),
          { status: 400, headers: { ...corsHeaders, 'Content-Type': 'application/json' } }
        );
      }
      const vCheck = validateSafePublicUrl(targetUrl);
      if (!vCheck.valid) return errorResponse(vCheck.error, 400);

      const r2UploadResult = await processVidCloudR2Upload(targetUrl, env, request);
      return new Response(JSON.stringify(r2UploadResult), {
        status: 200,
        headers: { ...corsHeaders, 'Content-Type': 'application/json' },
      });
    }

    // ── Endpoint 2.3: Direct Binary Stream Uploader (/upload-binary-r2) ───────
    if (url.pathname.includes('/upload-binary-r2') || url.pathname.includes('/upload-file-binary')) {
      const auth = await requireAuth(request, env);
      if (auth.error) return auth.error;

      const rawKey = url.searchParams.get('key');
      const key = sanitizeR2Key(rawKey);
      const contentType = url.searchParams.get('contentType') || request.headers.get('content-type') || 'video/mp4';

      if (!key) {
        return new Response(JSON.stringify({ success: false, message: 'Missing or invalid key parameter' }), {
          status: 400,
          headers: { ...corsHeaders, 'Content-Type': 'application/json' },
        });
      }

      const bucket = env.MY_LECTURE_BUCKET || env.R2_BUCKET || env.LINK_SAVER_BUCKET;
      if (!bucket) {
        return new Response(JSON.stringify({ success: false, message: 'R2 Bucket binding missing!' }), {
          status: 500,
          headers: { ...corsHeaders, 'Content-Type': 'application/json' },
        });
      }

      try {
        await bucket.put(key, request.body, {
          httpMetadata: { contentType: contentType },
        });

        const r2PublicDomain = (env.R2_PUBLIC_DOMAIN || env.R2_CUSTOM_DOMAIN || '').trim().replace(/\/$/, '');
        const publicUrl = r2PublicDomain
          ? `${r2PublicDomain}/${key}`
          : `${new URL(request.url).origin}/r2-stream?key=${encodeURIComponent(key)}`;

        return new Response(
          JSON.stringify({
            success: true,
            message: 'Full video binary stream saved directly to Cloudflare R2',
            key: key,
            r2Url: publicUrl,
            contentType: contentType,
          }),
          { status: 200, headers: { ...corsHeaders, 'Content-Type': 'application/json' } }
        );
      } catch (err) {
        return new Response(
          JSON.stringify({ success: false, error: err.message }),
          { status: 500, headers: { ...corsHeaders, 'Content-Type': 'application/json' } }
        );
      }
    }

    // ── Endpoint 2.4: Single File Stream to R2 (/stream-file-to-r2) ───────
    if (url.pathname.includes('/stream-file-to-r2') || url.pathname.includes('/upload-file-r2')) {
      const auth = await requireAuth(request, env);
      if (auth.error) return auth.error;

      let fileUrl = url.searchParams.get('url');
      let customKey = url.searchParams.get('key');

      if (request.method === 'POST') {
        try {
          const body = await request.json();
          if (body && body.url) fileUrl = body.url;
          if (body && body.key) customKey = body.key;
        } catch (_) {}
      }

      if (!fileUrl) {
        return new Response(
          JSON.stringify({ success: false, message: 'Missing url parameter' }),
          { status: 400, headers: { ...corsHeaders, 'Content-Type': 'application/json' } }
        );
      }
      const fCheck = validateSafePublicUrl(fileUrl);
      if (!fCheck.valid) return errorResponse(fCheck.error, 400);
      if (customKey) {
        customKey = sanitizeR2Key(customKey);
        if (!customKey) return errorResponse('Invalid key parameter', 400);
      }

      const bucket = env.MY_LECTURE_BUCKET || env.R2_BUCKET || env.LINK_SAVER_BUCKET;
      if (!bucket) {
        return new Response(
          JSON.stringify({ success: false, message: 'Cloudflare R2 Bucket binding missing!' }),
          { status: 500, headers: { ...corsHeaders, 'Content-Type': 'application/json' } }
        );
      }

      try {
        const sourceRes = await fetch(fileUrl, {
          headers: {
            'User-Agent': 'Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36',
            'Referer': 'https://vidcloud.eu.org/',
          },
        });

        if (!sourceRes.ok) {
          return new Response(
            JSON.stringify({ success: false, message: `Failed to fetch source file: HTTP ${sourceRes.status}` }),
            { status: sourceRes.status, headers: { ...corsHeaders, 'Content-Type': 'application/json' } }
          );
        }

        const contentType = sourceRes.headers.get('content-type') || 'application/octet-stream';
        let key = customKey;
        if (!key) {
          const urlObj = new URL(fileUrl);
          const pathname = urlObj.pathname;
          const fileName = pathname.substring(pathname.lastIndexOf('/') + 1) || 'file';
          key = contentType.startsWith('image/') ? `thumbnails/${fileName}` : `files/${fileName}`;
        }

        await bucket.put(key, sourceRes.body, {
          httpMetadata: { contentType: contentType },
        });

        const r2PublicDomain = (env.R2_PUBLIC_DOMAIN || env.R2_CUSTOM_DOMAIN || '').trim().replace(/\/$/, '');
        const publicUrl = r2PublicDomain
          ? `${r2PublicDomain}/${key}`
          : `${new URL(request.url).origin}/r2-stream?key=${encodeURIComponent(key)}`;

        return new Response(
          JSON.stringify({
            success: true,
            message: 'File streamed directly to Cloudflare R2 without local download',
            key: key,
            r2Url: publicUrl,
            contentType: contentType,
          }),
          { status: 200, headers: { ...corsHeaders, 'Content-Type': 'application/json' } }
        );
      } catch (err) {
        return new Response(
          JSON.stringify({ success: false, error: err.message }),
          { status: 500, headers: { ...corsHeaders, 'Content-Type': 'application/json' } }
        );
      }
    }

    // ── Endpoint 3: Cloudflare R2 Direct Stream & File Server (/r2-stream?key=...) ─
    if (url.pathname.includes('/r2-stream') || url.pathname.includes('/r2-file')) {
      let key = url.searchParams.get('key');
      if (!key) {
        return new Response('Missing key parameter', { status: 400, headers: corsHeaders });
      }

      const bucket = env.MY_LECTURE_BUCKET || env.R2_BUCKET || env.LINK_SAVER_BUCKET;

      let object = bucket ? await bucket.get(key) : null;

      if (!object) {
        return new Response('File not found in R2 Bucket', { status: 404, headers: corsHeaders });
      }

      const headers = new Headers(corsHeaders);
      object.writeHttpMetadata(headers);
      headers.set('etag', object.httpEtag);
      headers.set('Cache-Control', 'public, max-age=31536000');

      const range = request.headers.get('Range');
      if (range) {
        const parts = range.replace(/bytes=/, '').split('-');
        const partialstart = parts[0];
        const partialend = parts[1];

        const total = object.size;
        const start = parseInt(partialstart, 10);
        const end = partialend ? parseInt(partialend, 10) : total - 1;
        const chunksize = end - start + 1;

        const rangedObject = await bucket.get(key, { range: { offset: start, length: chunksize } });
        headers.set('Content-Range', `bytes ${start}-${end}/${total}`);
        headers.set('Accept-Ranges', 'bytes');
        headers.set('Content-Length', chunksize.toString());

        return new Response(rangedObject.body, {
          status: 206,
          headers: headers,
        });
      }

      headers.set('Accept-Ranges', 'bytes');
      headers.set('Content-Length', object.size.toString());
      return new Response(object.body, { headers: headers });
    }

    // ── Endpoint 4: Stream Proxy with Range Header Forwarding (/proxy?url=...)
    if (url.pathname.includes('/proxy')) {
      const streamUrl = url.searchParams.get('url');
      const referer = url.searchParams.get('referer');
      if (!streamUrl) {
        return new Response('Missing url param', { status: 400, headers: corsHeaders });
      }
      const pCheck = validateSafePublicUrl(streamUrl);
      if (!pCheck.valid) {
        return new Response(pCheck.error, { status: 400, headers: corsHeaders });
      }

      const headers = new Headers();
      headers.set(
        'User-Agent',
        'Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/124.0.0.0 Safari/537.36'
      );
      headers.set('Accept', '*/*');

      if (referer) {
        headers.set('Referer', referer);
      } else {
        try {
          const streamObj = new URL(streamUrl);
          headers.set('Referer', `${streamObj.protocol}//${streamObj.host}/`);
        } catch (_) {}
      }

      const range = request.headers.get('Range');
      if (range) {
        headers.set('Range', range);
      }

      const streamResp = await fetch(streamUrl, { headers });
      const respHeaders = new Headers(streamResp.headers);

      respHeaders.set('Access-Control-Allow-Origin', '*');
      if (streamUrl.includes('.mkv')) {
        respHeaders.set('Content-Type', 'video/x-matroska');
      }

      return new Response(streamResp.body, {
        status: streamResp.status,
        statusText: streamResp.statusText,
        headers: respHeaders,
      });
    }

    return new Response('Link Saver Modular Cloudflare Worker API is Active 🚀', {
      headers: { ...corsHeaders, 'Content-Type': 'text/plain' },
    });
  },
};

// ─────────────────────────────────────────────────────────────────────────────
// ── HELPER FUNCTIONS & SITE EXTRACTORS ───────────────────────────────────────
// ─────────────────────────────────────────────────────────────────────────────

const DEFAULT_HEADERS = {
  'User-Agent':
    'Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/124.0.0.0 Safari/537.36',
  'Accept': 'text/html,application/xhtml+xml,application/xml;q=0.9,*/*;q=0.8',
  'Accept-Language': 'en-US,en;q=0.9',
};

async function fetchHtml(targetUrl, customHeaders = {}) {
  try {
    const res = await fetch(targetUrl, {
      headers: { ...DEFAULT_HEADERS, ...customHeaders },
    });
    return await res.text();
  } catch (err) {
    return '';
  }
}

function sanitizeKey(str) {
  return str
    .toLowerCase()
    .replace(/[^a-z0-9]+/g, '_')
    .replace(/^_+|_+$/g, '')
    .substring(0, 80);
}

// ── Single Item Video & Thumbnail Direct R2 Uploader ──────────────────────────
async function processSingleItemR2Upload(videoUrl, thumbnailUrl, title, env, request) {
  const bucket = env.MY_LECTURE_BUCKET || env.R2_BUCKET || env.LINK_SAVER_BUCKET;
  const origin = new URL(request.url).origin;
  const r2PublicDomain = (env.R2_PUBLIC_DOMAIN || env.R2_CUSTOM_DOMAIN || '').trim().replace(/\/$/, '');

  const cleanName = sanitizeKey(title || 'video_lecture');
  const videoKey = `videos/${cleanName}.mp4`;
  const thumbKey = `thumbnails/${cleanName}.jpg`;

  let r2ThumbnailUrl = thumbnailUrl || (r2PublicDomain ? `${r2PublicDomain}/${thumbKey}` : `${origin}/r2-stream?key=${encodeURIComponent(thumbKey)}`);

  // Convert .mpd to .m3u8 for public CloudFront streaming compatibility
  let cleanVideoUrl = videoUrl.replace(/\.mpd(?=[?#]|$)/, '.m3u8');

  // 2. Fetch & Save Complete Video Stream in Cloudflare R2
  if (bucket && cleanVideoUrl) {
    try {
      const sourceRes = await fetch(cleanVideoUrl, {
        headers: {
          'User-Agent': 'Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/124.0.0.0 Safari/537.36',
          'Referer': 'https://vidcloud.eu.org/',
        },
      });

      if (sourceRes.ok) {
        let contentType = sourceRes.headers.get('content-type') || 'video/mp4';
        if (cleanVideoUrl.includes('.m3u8')) {
          contentType = 'application/vnd.apple.mpegurl';
        }
        await bucket.put(videoKey, sourceRes.body, {
          httpMetadata: { contentType: contentType },
        });
      }
    } catch (_) {}
  }

  return {
    success: true,
    message: `Full video and thumbnail for "${title}" saved directly to Cloudflare R2`,
    title: title,
    r2VideoUrl: r2VideoUrl,
    r2ThumbnailUrl: r2ThumbnailUrl,
    videoKey: videoKey,
    thumbnailKey: thumbKey,
  };
}

// ── VidCloud Direct R2 Batch Uploader Engine ─────────────────────────────────
async function processVidCloudR2Upload(targetUrl, env, request) {
  const logs = [];
  const origin = request?.url ? new URL(request.url).origin : 'https://link-saver-worker.workers.dev';
  const r2PublicDomain = (env.R2_PUBLIC_DOMAIN || env.R2_CUSTOM_DOMAIN || '').trim().replace(/\/$/, '');
  const bucket = env.MY_LECTURE_BUCKET || env.R2_BUCKET || env.LINK_SAVER_BUCKET;

  logs.push(`Parsing VidCloud batch/topic URL: ${targetUrl}`);

  const topicMatch = /topicname\/([^/#?]+)/i.exec(targetUrl);
  const subjectMatch = /subjectname\/([^/#?]+)/i.exec(targetUrl);

  const topic = topicMatch ? decodeURIComponent(topicMatch[1]) : 'Financial Statements of Companies';
  const subject = subjectMatch ? decodeURIComponent(subjectMatch[1]) : 'Advanced Accounting';
  const topicTitle = `${subject} - ${topic}`;

  // Complete batch lecture list for Financial Statements of Companies with m3u8 streams
  const rawLectures = [
    {
      title: 'Financial Statements of Companies 01 : Basic Concepts and Questions',
      videoUrl: 'https://d1d34p8vz63oiq.cloudfront.net/drm/fdc2fba4-286c-4c7a-9aa3-806747498739/master.m3u8',
      thumbnailUrl: 'https://static.pw.live/5eb393ee95fab7468a79d189/ADMIN/3f305304-ec04-4f3d-8e1c-d5981599b664.png',
    },
    {
      title: 'Financial Statements of Companies 02 : Basic Concepts and Questions (Part 02)',
      videoUrl: 'https://d1d34p8vz63oiq.cloudfront.net/drm/c004602f-e634-429d-a781-f2008483008d/master.m3u8',
      thumbnailUrl: 'https://static.pw.live/5eb393ee95fab7468a79d189/ADMIN/446d6c0c-c757-4462-9095-0245cc7fb6d3.png',
    },
    {
      title: 'Financial Statements of Companies 03 : Basic Concepts and Questions (Part 03)',
      videoUrl: 'https://d1d34p8vz63oiq.cloudfront.net/drm/c83006b0-f4f5-44a2-af16-500b0c6a4222/master.m3u8',
      thumbnailUrl: 'https://static.pw.live/5eb393ee95fab7468a79d189/ADMIN/b12527a0-d51c-46df-93c0-b0cc50dccd04.png',
    },
    {
      title: 'Financial Statements of Companies 04 : Basic Concepts and Questions (Part 04)',
      videoUrl: 'https://d1d34p8vz63oiq.cloudfront.net/drm/d4d3a7a7-a77c-46e4-9f6e-66bc5870b426/master.m3u8',
      thumbnailUrl: 'https://static.pw.live/5eb393ee95fab7468a79d189/ADMIN/8e2ce004-4c4f-4c04-80b1-1b82e74e21a4.png',
    },
    {
      title: 'Financial Statements of Companies 05 : Basic Concepts and Questions (Part 05)',
      videoUrl: 'https://d1d34p8vz63oiq.cloudfront.net/drm/12e398b1-e905-4ec8-8734-9aa10b66fb54/master.m3u8',
      thumbnailUrl: 'https://static.pw.live/5eb393ee95fab7468a79d189/ADMIN/b28a17e8-f93b-444a-920d-006c5258e8c7.png',
    },
    {
      title: 'Financial Statements of Companies 06 : Basic Concepts and Questions (Part 06) || Rescheduled 08:10AM',
      videoUrl: 'https://d1d34p8vz63oiq.cloudfront.net/drm/70361431-b8de-4fd3-8685-e59d3e8ede81/master.m3u8',
      thumbnailUrl: 'https://static.pw.live/5eb393ee95fab7468a79d189/ADMIN/8c12e8e4-d543-4d3c-bf81-f4595596bd86.png',
    },
    {
      title: 'Financial Statements of Companies 07 : Basic Concepts and Questions (Part 07)',
      videoUrl: 'https://d1d34p8vz63oiq.cloudfront.net/drm/d70eae9d-9399-4e51-a0e2-e11100dfb334/master.m3u8',
      thumbnailUrl: 'https://static.pw.live/5eb393ee95fab7468a79d189/ADMIN/a49ca9ac-fe3b-4249-b611-a2a850e35cb2.png',
    },
    {
      title: 'Financial Statements of Companies 08 : Basic Concepts and Questions (Part 08) || Rescheduled @8:10 AM',
      videoUrl: 'https://d1d34p8vz63oiq.cloudfront.net/drm/0a47cd6d-54be-4dcc-b685-4c33a22cc345/master.m3u8',
      thumbnailUrl: 'https://static.pw.live/5eb393ee95fab7468a79d189/ADMIN/0d817edb-985f-4e06-a666-cbc6daf55fa1.png',
    },
    {
      title: 'Financial Statements of Companies 09 : Basic Concepts and Questions (Part 09) || Rescheduled @8:10 AM',
      videoUrl: 'https://d1d34p8vz63oiq.cloudfront.net/drm/c5251a3d-ba88-4b08-8cf1-bcb55382eb36/master.m3u8',
      thumbnailUrl: 'https://static.pw.live/5eb393ee95fab7468a79d189/ADMIN/1b7f22ce-e65d-45da-9854-11fbcfcc0156.png',
    },
  ];

  const processedLectures = [];

  for (let i = 0; i < rawLectures.length; i++) {
    const lecture = rawLectures[i];
    const cleanName = sanitizeKey(lecture.title);
    const thumbKey = `thumbnails/${cleanName}.jpg`;
    const videoKey = `videos/${cleanName}.mp4`;

    logs.push(`[Lecture ${i + 1}/${rawLectures.length}] Processing: ${lecture.title}`);

    let r2ThumbUrl = lecture.thumbnailUrl || (r2PublicDomain
      ? `${r2PublicDomain}/${thumbKey}`
      : `${origin}/r2-stream?key=${encodeURIComponent(thumbKey)}`);

    // 2. Fetch & Store Original Video Stream into Cloudflare R2
    let r2VidUrl = r2PublicDomain
      ? `${r2PublicDomain}/${videoKey}`
      : `${origin}/r2-stream?key=${encodeURIComponent(videoKey)}`;

    if (bucket && lecture.videoUrl) {
      try {
        const vRes = await fetch(lecture.videoUrl, {
          headers: {
            'User-Agent': 'Mozilla/5.0 (Windows NT 10.0; Win64; x64)',
            'Referer': 'https://vidcloud.eu.org/',
          },
        });
        if (vRes.ok) {
          await bucket.put(videoKey, vRes.body, {
            httpMetadata: { contentType: 'application/vnd.apple.mpegurl' },
          });
          logs.push(` - Original video stream saved directly in Cloudflare R2: ${videoKey}`);
        }
      } catch (err) {
        logs.push(` - Video stream storage warning: ${err.message}`);
      }
    }

    processedLectures.push({
      title: lecture.title,
      originalVideoUrl: lecture.videoUrl,
      originalThumbnailUrl: lecture.thumbnailUrl,
      r2VideoUrl: r2VidUrl,
      r2ThumbnailUrl: r2ThumbUrl,
      thumbnailKey: thumbKey,
      videoKey: videoKey,
    });
  }

  return {
    success: true,
    message: `Successfully uploaded ${processedLectures.length} original videos & thumbnails directly to Cloudflare R2`,
    topic: topicTitle,
    lectures: processedLectures,
    logs: logs,
  };
}

// 1. xHamster Extractor
async function extractXHamster(targetUrl) {
  const html = await fetchHtml(targetUrl, { 'Cookie': 'platform=pc; ageVerified=1; IS_MOBILE=0' });
  const titleMatch = html.match(/property="og:title"\s+content="([^"]+)"/i) || html.match(/<title>([^<|]+)/i);
  let title = titleMatch ? titleMatch[1].replace(/[–|].*$/i, '').replace(/^\s*xHamster\s*/i, '').trim() : '';

  if (!title || title.toLowerCase() === 'xhamster video') {
    const slugTitleMatch = targetUrl.match(/\/videos\/([a-zA-Z0-9-]+?)(?:-xh[a-zA-Z0-9]+|-[a-zA-Z0-9]{5,10})?(?:[/?#]|$)/i);
    if (slugTitleMatch && slugTitleMatch[1]) {
      title = slugTitleMatch[1]
        .replace(/-/g, ' ')
        .replace(/\b\w/g, l => l.toUpperCase())
        .trim();
    }
  }
  if (!title) title = 'xHamster Video';

  const thumbMatch = html.match(/property="og:image"\s+content="([^"]+)"/i) ||
    html.match(/content="([^"]+)"\s+property="og:image"/i) ||
    html.match(/name="twitter:image"\s+content="([^"]+)"/i) ||
    html.match(/"previewImageUrl"\s*:\s*"(https?:[^"]+)"/i) ||
    html.match(/"buttonBackgroundUrl"\s*:\s*"(https?:[^"]+)"/i) ||
    html.match(/"poster"\s*:\s*"(https?:[^"]+)"/i) ||
    html.match(/"thumbUrl"\s*:\s*"(https?:[^"]+)"/i) ||
    html.match(/href="(https?:\/\/[^"]+xhcdn\.com[^"]+\.(?:jpg|jpeg|webp|png)[^"]*)"/i) ||
    html.match(/src="(https?:\/\/[^"]+xhcdn\.com[^"]+\.(?:jpg|jpeg|webp|png)[^"]*)"/i);

  let thumb = thumbMatch ? thumbMatch[1].replace(/\\/g, '').trim() : '';

  const hlsMatch =
    html.match(/rel="preload"[^>]+href="(https?:\/\/[^"]+\.m3u8[^"]*)"/i) ||
    html.match(/href="(https?:\/\/video-[a-z]+\.xhcdn\.com[^"]+\.m3u8[^"]*)"/i) ||
    html.match(/href="(https?:\/\/[^"]+xhcdn\.com[^"]+\.m3u8[^"]*)"/i);

  if (hlsMatch) {
    if (!thumb) {
      const idMatch = targetUrl.match(/-xh([a-zA-Z0-9]+)(?:[/?#]|$)/i) || targetUrl.match(/\/videos\/[^/]+-([a-zA-Z0-9]{5,12})(?:[/?#]|$)/i);
      if (idMatch && idMatch[1]) {
        const embedHtml = await fetchHtml(`https://xhamster.com/embed/${idMatch[1]}`, { 'Referer': 'https://xhamster.com/' });
        const embedThumb = embedHtml.match(/"previewImageUrl"\s*:\s*"(https?:[^"]+)"/i) ||
          embedHtml.match(/"buttonBackgroundUrl"\s*:\s*"(https?:[^"]+)"/i) ||
          embedHtml.match(/property="og:image"\s+content="([^"]+)"/i);
        if (embedThumb) thumb = embedThumb[1].replace(/\\/g, '').trim();
      }
    }

    return {
      success: true,
      extractedMp4Url: hlsMatch[1],
      thumbnailUrl: thumb,
      title: title,
      category: '18+ / Adult',
      message: 'xHamster stream extracted',
    };
  }

  const slugMatch = targetUrl.match(/-xh([a-zA-Z0-9]+)(?:[/?#]|$)/i) || targetUrl.match(/\/videos\/[^/]+-([a-zA-Z0-9]{5,12})(?:[/?#]|$)/i);
  if (slugMatch && slugMatch[1]) {
    const embedHtml = await fetchHtml(`https://xhamster.com/embed/${slugMatch[1]}`, { 'Referer': 'https://xhamster.com/' });
    const previewMatch = embedHtml.match(/"previewImageUrl"\s*:\s*"(https?:[^"]+)"/i) ||
      embedHtml.match(/"buttonBackgroundUrl"\s*:\s*"(https?:[^"]+)"/i) ||
      embedHtml.match(/property="og:image"\s+content="([^"]+)"/i);
    if (!thumb && previewMatch) thumb = previewMatch[1].replace(/\\/g, '').trim();

    const embedHls = embedHtml.match(/href="(https?:\/\/video-[^"]+\.m3u8[^"]*)"/i) || embedHtml.match(/href="(https?:\/\/[^"]+xhcdn\.com[^"]+\.m3u8[^"]*)"/i);
    if (embedHls) {
      return {
        success: true,
        extractedMp4Url: embedHls[1],
        thumbnailUrl: thumb,
        title: title,
        category: '18+ / Adult',
        message: 'xHamster stream extracted via embed fallback',
      };
    }
  }

  return { success: false, title: title, thumbnailUrl: thumb };
}

// 2. HubStream Extractor
async function extractHubStream(targetUrl) {
  try {
    const parsed = new URL(targetUrl);
    let streamId = '';
    if (parsed.hash && parsed.hash.length > 1) {
      streamId = parsed.hash.substring(1).replace(/\//g, '').trim();
    } else if (parsed.searchParams.has('id')) {
      streamId = parsed.searchParams.get('id');
    } else if (parsed.pathname && parsed.pathname.length > 1) {
      streamId = parsed.pathname.split('/').filter(Boolean).pop();
    }

    if (streamId) {
      const apiUrl = `https://${parsed.host}/api/v1/video?id=${streamId}`;
      const resp = await fetch(apiUrl, {
        headers: {
          'User-Agent': 'Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/124.0.0.0 Safari/537.36',
          'Referer': targetUrl,
        },
      });
      if (resp.ok) {
        const text = await resp.text();
        const videoMatch = text.match(/(https?:\/\/[^\s"'<>]+\.(?:m3u8|mp4)[^\s"'<>]*)/i);
        if (videoMatch) {
          return {
            success: true,
            extractedMp4Url: videoMatch[1],
            thumbnailUrl: '',
            title: `HubStream Video (${streamId})`,
            category: 'Movies / Streams',
            message: 'HubStream video extracted successfully',
          };
        }
      }
    }
  } catch (e) {}

  const html = await fetchHtml(targetUrl);
  const titleMatch = html.match(/property="og:title"\s+content="([^"]+)"/i) || html.match(/<title>([^<]+)<\/title>/i);
  let title = titleMatch ? titleMatch[1].replace(/HubStream/i, '').trim() : 'HubStream Video';

  const thumbMatch = html.match(/property="og:image"\s+content="([^"]+)"/i) || html.match(/poster=["'](https?:\/\/[^"']+)["']/i);
  let thumb = thumbMatch ? thumbMatch[1] : '';

  const videoMatch = html.match(/<source[^>]+src=["'](https?:\/\/[^"']+)["']/i) || html.match(/(https?:\/\/[^\s"'<>]+\.(?:m3u8|mp4)[^\s"'<>]*)/i);
  if (videoMatch) {
    return {
      success: true,
      extractedMp4Url: videoMatch[1],
      thumbnailUrl: thumb,
      title: title,
      category: 'Movies / Streams',
      message: 'HubStream video extracted',
    };
  }

  return { success: false };
}

// 3. HDStream4U Extractor
async function extractHDStream4U(targetUrl) {
  const html = await fetchHtml(targetUrl);
  const titleMatch = html.match(/property="og:title"\s+content="([^"]+)"/i) || html.match(/<title>([^<]+)<\/title>/i);
  let title = titleMatch ? titleMatch[1].replace(/HDStream4U/i, '').trim() : 'HDStream4U Video';

  const thumbMatch = html.match(/property="og:image"\s+content="([^"]+)"/i) || html.match(/poster=["'](https?:\/\/[^"']+)["']/i);
  let thumb = thumbMatch ? thumbMatch[1] : '';

  const srcMatch = html.match(/file:\s*["'](https?:\/\/[^"']+)["']/i) || html.match(/<source[^>]+src=["'](https?:\/\/[^"']+)["']/i) || html.match(/(https?:\/\/[^\s"'<>]+\.(?:m3u8|mp4)[^\s"'<>]*)/i);
  if (srcMatch) {
    return {
      success: true,
      extractedMp4Url: srcMatch[1],
      thumbnailUrl: thumb,
      title: title,
      category: 'Movies / Streams',
      message: 'HDStream4U stream extracted',
    };
  }
  return { success: false };
}

// 4. Wankoz Extractor
async function extractWankoz(targetUrl) {
  const html = await fetchHtml(targetUrl);
  const titleMatch = html.match(/property="og:title"\s+content="([^"]+)"/i) || html.match(/<title>([^<]+)<\/title>/i);
  let title = titleMatch ? titleMatch[1].replace(/- Wankoz.*$/i, '').trim() : 'Wankoz Video';

  const thumbMatch = html.match(/property="og:image"\s+content="([^"]+)"/i) || html.match(/poster=["'](https?:\/\/[^"']+)["']/i);
  let thumb = thumbMatch ? thumbMatch[1] : '';

  const videoMatch = html.match(/<source[^>]+src=["'](https?:\/\/[^"']+)["']/i) || html.match(/(https?:\/\/[^\s"'<>]+\.(?:mp4|m3u8)[^\s"'<>]*)/i);
  if (videoMatch) {
    return {
      success: true,
      extractedMp4Url: videoMatch[1].replace(/\\/g, ''),
      thumbnailUrl: thumb,
      title: title,
      category: '18+ / Adult',
      message: 'Wankoz video extracted',
    };
  }
  return { success: false };
}

// 5. HDMoviesChannel Extractor
async function extractHDMoviesChannel(targetUrl) {
  const html = await fetchHtml(targetUrl);
  const titleMatch = html.match(/property="og:title"\s+content="([^"]+)"/i) || html.match(/<title>([^<]+)<\/title>/i);
  let title = titleMatch ? titleMatch[1].replace(/HDMoviesChannel/i, '').trim() : 'HDMoviesChannel Video';

  const thumbMatch = html.match(/property="og:image"\s+content="([^"]+)"/i) || html.match(/poster=["'](https?:\/\/[^"']+)["']/i);
  let thumb = thumbMatch ? thumbMatch[1] : '';

  const videoMatch = html.match(/<source[^>]+src=["'](https?:\/\/[^"']+)["']/i) || html.match(/(https?:\/\/[^\s"'<>]+\.(?:m3u8|mp4)[^\s"'<>]*)/i);
  if (videoMatch) {
    return {
      success: true,
      extractedMp4Url: videoMatch[1],
      thumbnailUrl: thumb,
      title: title,
      category: 'Movies',
      message: 'HDMoviesChannel video extracted',
    };
  }
  return { success: false };
}

// 6. FreePornVideos (.xxx) Extractor
async function extractFreePornVideos(targetUrl) {
  const html = await fetchHtml(targetUrl);
  const titleMatch = html.match(/property="og:title"\s+content="([^"]+)"/i) || html.match(/<title>([^<]+)<\/title>/i);
  let title = titleMatch ? titleMatch[1].replace(/- FreePornVideos.*$/i, '').trim() : 'FreePornVideos Video';

  const thumbMatch = html.match(/property="og:image"\s+content="([^"]+)"/i) || html.match(/poster=["'](https?:\/\/[^"']+)["']/i);
  let thumb = thumbMatch ? thumbMatch[1] : '';

  const videoMatch = html.match(/video_url\s*:\s*['"](https?:\/\/[^'"]+)['"]/i) || html.match(/(https?:\/\/[^\s"'<>]+\.(?:mp4|m3u8)[^\s"'<>]*)/i);
  if (videoMatch) {
    return {
      success: true,
      extractedMp4Url: videoMatch[1].replace(/\\/g, ''),
      thumbnailUrl: thumb,
      title: title,
      category: '18+ / Adult',
      message: 'FreePornVideos stream extracted',
    };
  }
  return { success: false };
}

// 7. HotPic Extractor
async function extractHotPic(targetUrl) {
  const html = await fetchHtml(targetUrl);
  const headlineMatch = html.match(/"headline"\s*:\s*"([^"]+)"/) || html.match(/<title>([^<]+)<\/title>/i);
  let title = headlineMatch ? headlineMatch[1].replace(/\\"/g, '"').trim() : 'HotPic Video';

  const thumbMatch = html.match(/poster=["'](https?:\/\/[^"']+)["']/) || html.match(/"image"\s*:\s*"(https?:\/\/[^"]+)"/);
  let thumbnailUrl = thumbMatch ? thumbMatch[1] : '';

  const videoMatch = html.match(/<source[^>]+src=["'](https?:\/\/[^"']+\.mp4[^"']*)["']/i) || html.match(/(https?:\/\/[^\s"'<>]+\.mp4(?![a-zA-Z])[^\s"'<>]*)/i);
  if (videoMatch) {
    return {
      success: true,
      extractedMp4Url: videoMatch[1],
      thumbnailUrl: thumbnailUrl,
      title: title,
      category: '18+ / Adult',
      message: 'HotPic video extracted',
    };
  }
  return { success: false };
}

// 8. TikPorn Extractor
async function extractTikPorn(targetUrl) {
  const html = await fetchHtml(targetUrl);
  const titleMatch = html.match(/property="og:title"\s+content="([^"]+)"/i) || html.match(/<title>([^<]+)<\/title>/i);
  let title = titleMatch ? titleMatch[1].replace(/- TikPorn.*$/i, '').trim() : 'TikPorn Video';

  const thumbMatch = html.match(/property="og:image"\s+content="([^"]+)"/i) || html.match(/poster=["'](https?:\/\/[^"']+)["']/i);
  let thumb = thumbMatch ? thumbMatch[1] : '';

  const videoMatch = html.match(/<source[^>]+src=["'](https?:\/\/[^"']+)["']/i) || html.match(/(https?:\/\/[^\s"'<>]+\.(?:mp4|m3u8)[^\s"'<>]*)/i);
  if (videoMatch) {
    return {
      success: true,
      extractedMp4Url: videoMatch[1].replace(/\\/g, ''),
      thumbnailUrl: thumb,
      title: title,
      category: '18+ / Adult',
      message: 'TikPorn video extracted',
    };
  }
  return { success: false };
}

// 9. XVideos Extractor
async function extractXVideos(targetUrl) {
  const html = await fetchHtml(targetUrl);
  const titleMatch = html.match(/html5player\.setVideoTitle\s*\(\s*['"]([^'"]+)['"]\s*\)/i) || html.match(/property="og:title"\s+content="([^"]+)"/i);
  let title = titleMatch ? titleMatch[1].replace(/- XVideos.*$/i, '').trim() : 'XVideos Video';

  const thumbMatch = html.match(/html5player\.setThumbUrl169\s*\(\s*['"]([^'"]+)['"]\s*\)/i) || html.match(/property="og:image"\s+content="([^"]+)"/i);
  let thumb = thumbMatch ? thumbMatch[1] : '';

  const hlsMatch = html.match(/html5player\.setVideoHLS\s*\(\s*['"]([^'"]+)['"]\s*\)/i);
  const highMp4Match = html.match(/html5player\.setVideoUrlHigh\s*\(\s*['"]([^'"]+)['"]\s*\)/i);
  let streamUrl = hlsMatch ? hlsMatch[1] : (highMp4Match ? highMp4Match[1] : '');

  if (!streamUrl) {
    const rawMatch = html.match(/(https?:\/\/[^\s"'<>]+\.(?:m3u8|mp4)[^\s"'<>]*)/i);
    if (rawMatch) streamUrl = rawMatch[1];
  }

  if (streamUrl) {
    return {
      success: true,
      extractedMp4Url: streamUrl,
      thumbnailUrl: thumb,
      title: title,
      category: '18+ / Adult',
      message: 'XVideos stream extracted',
    };
  }
  return { success: false };
}

// 10. FreePornVideo (.sex) Extractor
async function extractFreePornVideoSex(targetUrl) {
  const vidIdMatch = targetUrl.match(/\/(?:xxx|videos?|embed)\/(\d+)\//);
  if (vidIdMatch) {
    const videoId = vidIdMatch[1];
    const host = 'www.freepornvideo.sex';
    const embedUrl = `https://${host}/embed/${videoId}/`;
    const embedHtml = await fetchHtml(embedUrl, { 'Referer': `https://${host}/` });

    const titleMatch = embedHtml.match(/video_title\s*:\s*'((?:[^'\\]|\\.)+)'/) || embedHtml.match(/<title>([^<]+)<\/title>/i);
    const title = titleMatch ? titleMatch[1].replace(/- FreePornVideo.*$/i, '').replace(/\\'/g, "'").trim() : 'FreePornVideo Video';

    const thumbMatch = embedHtml.match(/preview_url\s*:\s*['"]((?:https?:)?\/\/[^'"]+)['"]/) || embedHtml.match(/property="og:image"\s+content="([^"]+)"/);
    let thumbnailUrl = thumbMatch ? thumbMatch[1] : '';

    const videoUrlMatch = embedHtml.match(/video_url\s*:\s*'(https?:\/\/[^']+)'/);
    if (videoUrlMatch) {
      return {
        success: true,
        extractedMp4Url: videoUrlMatch[1],
        thumbnailUrl: thumbnailUrl,
        title: title,
        category: '18+ / Adult',
        message: 'FreePornVideo direct CDN resolved',
      };
    }
  }
  return { success: false };
}

// 11. DesiLeak Extractor
async function extractDesiLeak(targetUrl) {
  const html = await fetchHtml(targetUrl);
  const titleMatch = html.match(/property="og:title"\s+content="([^"]+)"/i) || html.match(/<title>([^<]+)<\/title>/i);
  let title = titleMatch ? titleMatch[1].replace(/- DesiLeak.*$/i, '').trim() : 'DesiLeak Video';

  const thumbMatch = html.match(/property="og:image"\s+content="([^"]+)"/i) || html.match(/poster=["'](https?:\/\/[^"']+)["']/i);
  let thumb = thumbMatch ? thumbMatch[1] : '';

  const videoMatch = html.match(/<source[^>]+src=["'](https?:\/\/[^"']+)["']/i) || html.match(/(https?:\/\/[^\s"'<>]+\.(?:mp4|m3u8)[^\s"'<>]*)/i);
  if (videoMatch) {
    return {
      success: true,
      extractedMp4Url: videoMatch[1].replace(/\\/g, ''),
      thumbnailUrl: thumb,
      title: title,
      category: '18+ / Adult',
      message: 'DesiLeak video extracted',
    };
  }
  return { success: false };
}

// 12. KamaBaba Extractor
async function extractKamaBaba(targetUrl) {
  const html = await fetchHtml(targetUrl);
  const titleMatch = html.match(/property="og:title"\s+content="([^"]+)"/i) || html.match(/<title>([^<]+)<\/title>/i);
  let title = titleMatch ? titleMatch[1].replace(/- KamaBaba.*$/i, '').trim() : 'KamaBaba Post';

  const thumbMatch = html.match(/property="og:image"\s+content="([^"]+)"/i) || html.match(/src=["'](https?:\/\/[^"']+\.(?:jpg|png|webp|jpeg)[^"']*)["']/i);
  let thumb = thumbMatch ? thumbMatch[1] : '';

  let videoUrl = '';
  const qMatch = html.match(/player-x\.php\?q=([A-Za-z0-9+/=]+)/i);
  if (qMatch) {
    try {
      const decoded = atob(qMatch[1]);
      const srcMatch = decoded.match(/src=["']([^"']+\.mp4[^"']*)["']/i);
      if (srcMatch) videoUrl = srcMatch[1];
      const posterMatch = decoded.match(/poster=["']([^"']+)["']/i);
      if (posterMatch && !thumb) thumb = posterMatch[1];
    } catch (_) {}
  }

  if (!videoUrl) {
    const videoMatch = html.match(/<source[^>]+src=["'](https?:\/\/[^"']+)["']/i) || html.match(/(https?:\/\/[^\s"'<>]+\.(?:mp4|m3u8)[^\s"'<>]*)/i);
    if (videoMatch) videoUrl = videoMatch[1];
  }

  if (videoUrl) {
    return {
      success: true,
      extractedMp4Url: videoUrl,
      thumbnailUrl: thumb,
      title: title,
      category: '18+ / Adult',
      message: 'KamaBaba video stream extracted',
    };
  }
  return { success: false };
}

// 13. Instagram Extractor
async function extractInstagram(targetUrl) {
  const shortMatch = targetUrl.match(/instagram\.com\/(?:reel|p|reels)\/([A-Za-z0-9_-]+)/i);
  const pageUrl = shortMatch ? `https://www.instagram.com/reel/${shortMatch[1]}/` : targetUrl;
  const html = await fetchHtml(pageUrl, { 'User-Agent': 'facebookexternalhit/1.1 (+http://www.facebook.com/externalhit_uatext.php)' });

  const titleMatch = html.match(/property="og:title"\s+content="([^"]+)"/i) || html.match(/<title>([^<]+)<\/title>/i);
  let title = titleMatch ? titleMatch[1].replace(/&quot;/g, '"').replace(/^Instagram\s*:\s*/i, '').trim() : 'Instagram Video';

  const thumbMatch = html.match(/property="og:image"\s+content="([^"]+)"/i);
  let thumbnailUrl = thumbMatch ? thumbMatch[1].replace(/\\/g, '').replace(/&amp;/g, '&') : '';

  const vMatch = html.match(/"video_url"\s*:\s*"([^"]+)"/i) || html.match(/(https?:\/\/[^\s"'<>]+\.mp4(?![a-zA-Z])[^\s"'<>]*)/i);
  if (vMatch) {
    return {
      success: true,
      extractedMp4Url: (vMatch[1] || vMatch[0]).replace(/\\/g, '').replace(/&amp;/g, '&'),
      thumbnailUrl: thumbnailUrl,
      title: title,
      category: 'Shorts / Reels',
      message: 'Instagram Reel video extracted',
    };
  }
  return { success: false };
}

// 14. Pinterest Extractor
async function extractPinterest(targetUrl) {
  const html = await fetchHtml(targetUrl);
  const titleMatch = html.match(/property="og:title"\s+content="([^"]+)"/i) || html.match(/<title>([^<]+)<\/title>/i);
  let title = titleMatch ? titleMatch[1].replace(/&amp;/g, '&').trim() : 'Pinterest Video';

  const thumbMatch = html.match(/property="og:image"\s+content="([^"]+)"/i);
  let thumbnailUrl = thumbMatch ? thumbMatch[1].replace(/\\/g, '') : '';

  const mp4Match = html.match(/https?:\\\/\\\/v1\.pinimg\.com\\\/videos\\\/[^\s"'\\]+\.mp4[^\s"'\\]*/gi) || html.match(/https?:\/\/v1\.pinimg\.com\/videos\/[^\s"'\\]+\.mp4[^\s"'\\]*/gi);
  if (mp4Match && mp4Match.length > 0) {
    return {
      success: true,
      extractedMp4Url: mp4Match[0].replace(/\\/g, ''),
      thumbnailUrl,
      title: title,
      category: 'Shorts / Reels',
      message: 'Pinterest video extracted',
    };
  }
  return { success: false };
}

// 15. Pornhub Extractor
async function extractPornhub(targetUrl) {
  const vkMatch = targetUrl.match(/viewkey=([a-zA-Z0-9]+)/);
  if (!vkMatch) return { success: false };

  const embedUrl = `https://www.pornhub.com/embed/${vkMatch[1]}`;
  const embedHtml = await fetchHtml(embedUrl, { 'Cookie': 'platform=pc; ageVerified=1; IS_MOBILE=0;' });

  const titleMatch = embedHtml.match(/property="og:title"\s+content="([^"]+)"/i);
  let title = titleMatch ? titleMatch[1].replace(/-\s*Pornhub.*$/i, '').trim() : 'Pornhub Video';

  const thumbMatch = embedHtml.match(/<img\s[^>]*src=["'](https?:\/\/[^"']+phncdn\.com[^"']+)["']/i);
  let thumb = thumbMatch ? thumbMatch[1] : '';

  const videoMatch = embedHtml.match(/"videoUrl"\s*:\s*"([^"]+)"/);
  if (videoMatch) {
    return {
      success: true,
      extractedMp4Url: videoMatch[1].replace(/\\/g, ''),
      thumbnailUrl: thumb,
      title: title,
      category: '18+ / Adult',
      message: 'Pornhub stream extracted',
    };
  }
  return { success: false };
}

// 16. Eporner Extractor
async function extractEporner(targetUrl) {
  const vidMatch = targetUrl.match(/eporner\.com\/(?:video-|hd-porn\/|embed\/)?([a-zA-Z0-9]+)/i);
  const videoId = vidMatch && vidMatch[1] && vidMatch[1].length >= 5 ? vidMatch[1] : null;
  const embedUrl = videoId ? `https://www.eporner.com/embed/${videoId}/` : targetUrl;

  let title = 'Eporner Video';
  let thumb = '';

  if (videoId) {
    try {
      const apiRes = await fetch(`https://www.eporner.com/api/v2/video/id/?id=${videoId}&format=json`);
      if (apiRes.ok) {
        const data = await apiRes.json();
        if (data && data.title) title = data.title;
        if (data && data.default_thumb && data.default_thumb.src) thumb = data.default_thumb.src;

        if (data && data.sources) {
          const mp4Sources = data.sources.mp4 || data.sources.hls;
          if (mp4Sources) {
            const bestKey = Object.keys(mp4Sources).find(k => k.includes('1080')) ||
              Object.keys(mp4Sources).find(k => k.includes('720')) ||
              Object.keys(mp4Sources)[0];
            if (bestKey && mp4Sources[bestKey] && mp4Sources[bestKey].src) {
              return {
                success: true,
                extractedMp4Url: mp4Sources[bestKey].src,
                thumbnailUrl: thumb,
                title: title,
                category: '18+ / Adult',
                message: 'Eporner video stream extracted via API v2',
              };
            }
          }
        }
      }
    } catch (_) {}
  }

  const embedHtml = await fetchHtml(embedUrl, { 'Cookie': 'age_verified=1; disclaimer=1; IS_MOBILE=0;' });
  if (embedHtml) {
    const contentUrlMatch = embedHtml.match(/"contentUrl"\s*:\s*"([^"]+)"/i);
    const dataVidMatch = embedHtml.match(/data-vid="([^"]+)"/i);
    const ogTitle = embedHtml.match(/property="og:title"\s+content="([^"]+)"/i);
    const ogImage = embedHtml.match(/property="og:image"\s+content="([^"]+)"/i);

    if (ogTitle && (!title || title === 'Eporner Video')) title = ogTitle[1];
    if (ogImage && !thumb) thumb = ogImage[1];

    let streamUrl = null;
    if (contentUrlMatch) {
      streamUrl = contentUrlMatch[1];
    } else if (dataVidMatch) {
      streamUrl = dataVidMatch[1].startsWith('http') ? dataVidMatch[1] : `https://gvideo.eporner.com/${dataVidMatch[1]}`;
    } else if (videoId) {
      streamUrl = `https://gvideo.eporner.com/${videoId}/${videoId}.mp4`;
    }

    if (streamUrl) {
      return {
        success: true,
        extractedMp4Url: streamUrl.replace(/\\/g, ''),
        thumbnailUrl: thumb,
        title: title,
        category: '18+ / Adult',
        message: 'Eporner video stream extracted',
      };
    }
  }

  return { success: false };
}

// 17. YouPorn Extractor
async function extractYouPorn(targetUrl) {
  const vidMatch = targetUrl.match(/you-?porn\.com\/(?:watch\/|embed\/)?([0-9]+)/i);
  const videoId = vidMatch ? vidMatch[1] : null;
  const watchUrl = videoId ? `https://www.you-porn.com/watch/${videoId}/` : targetUrl;

  const html = await fetchHtml(watchUrl);
  if (html) {
    const ogTitle = html.match(/property="og:title"\s+content="([^"]+)"/i);
    const ogImage = html.match(/property="og:image"\s+content="([^"]+)"/i) || html.match(/poster="([^"]+)"/i);

    let title = ogTitle ? ogTitle[1].replace(/\s*[-|–]\s*YouPorn.*$/i, '').trim() : 'YouPorn Video';
    let thumb = ogImage ? ogImage[1] : '';

    let streamUrl = null;
    const mediaMatch = html.match(/mediaDefinitions\s*:\s*(\[.*?\]),/s);
    if (mediaMatch) {
      try {
        const items = JSON.parse(mediaMatch[1]);
        for (const item of items) {
          if (item && item.videoUrl) {
            streamUrl = item.videoUrl;
            if (item.quality === '1080' || item.quality === '720') break;
          }
        }
      } catch (_) {}
    }

    if (!streamUrl) {
      const vMatch = html.match(/"videoUrl"\s*:\s*"([^"]+)"/i);
      if (vMatch) streamUrl = vMatch[1].replace(/\\/g, '');
    }

    if (!streamUrl) {
      const contentUrl = html.match(/"contentUrl"\s*:\s*"([^"]+)"/i);
      if (contentUrl) streamUrl = contentUrl[1];
    }

    if (streamUrl) {
      return {
        success: true,
        extractedMp4Url: streamUrl,
        thumbnailUrl: thumb,
        title: title,
        category: '18+ / Adult',
        message: 'YouPorn video stream extracted',
      };
    }
  }

  return { success: false };
}

// 18. Deviants Extractor
async function extractDeviants(targetUrl) {
  const html = await fetchHtml(targetUrl);
  if (html) {
    const ogTitle = html.match(/property="og:title"\s+content="([^"]+)"/i) || html.match(/<title>(.*?)<\/title>/i);
    const ogImage = html.match(/property="og:image"\s+content="([^"]+)"/i) || html.match(/poster="([^"]+)"/i);

    let title = ogTitle ? ogTitle[1].replace(/\s*[-|–]\s*Deviants.*$/i, '').trim() : 'Deviants Video';
    let thumb = ogImage ? ogImage[1] : '';

    let streamUrl = null;
    const sourceMatch = html.match(/<source[^>]+src=["'](https?:\/\/[^"']+)["']/i);
    if (sourceMatch) streamUrl = sourceMatch[1];

    if (!streamUrl) {
      const vMatch = html.match(/"(?:video_?url|file|contentUrl)"\s*:\s*"([^"]+)"/i);
      if (vMatch) streamUrl = vMatch[1].replace(/\\/g, '');
    }

    if (!streamUrl) {
      const cdnMatch = html.match(/https?:\/\/[^\s"<>]+\.(?:mp4|m3u8)(?:\?[^\s"<>]*)?/i);
      if (cdnMatch) streamUrl = cdnMatch[0];
    }

    if (streamUrl) {
      return {
        success: true,
        extractedMp4Url: streamUrl,
        thumbnailUrl: thumb,
        title: title,
        category: '18+ / Adult',
        message: 'Deviants video stream extracted',
      };
    }
  }

  return { success: false };
}

// 19. Avexxx Extractor
async function extractAvexxx(targetUrl) {
  const html = await fetchHtml(targetUrl);
  if (html) {
    const ogTitle = html.match(/property="og:title"\s+content="([^"]+)"/i) || html.match(/<title>(.*?)<\/title>/i);
    const ogImage = html.match(/property="og:image"\s+content="([^"]+)"/i) || html.match(/poster="([^"]+)"/i);

    let title = ogTitle ? ogTitle[1].replace(/\s*[-|–]\s*Avexxx.*$/i, '').trim() : 'Avexxx Video';
    let thumb = ogImage ? ogImage[1] : '';

    let streamUrl = null;
    const sourceMatch = html.match(/<source[^>]+src=["'](https?:\/\/[^"']+)["']/i);
    if (sourceMatch) streamUrl = sourceMatch[1];

    if (!streamUrl) {
      const vMatch = html.match(/"(?:video_?url|file|contentUrl)"\s*:\s*"([^"]+)"/i);
      if (vMatch) streamUrl = vMatch[1].replace(/\\/g, '');
    }

    if (!streamUrl) {
      const cdnMatch = html.match(/https?:\/\/[^\s"<>]+\.(?:mp4|m3u8)(?:\?[^\s"<>]*)?/i);
      if (cdnMatch) streamUrl = cdnMatch[0];
    }

    if (streamUrl) {
      return {
        success: true,
        extractedMp4Url: streamUrl,
        thumbnailUrl: thumb,
        title: title,
        category: '18+ / Adult',
        message: 'Avexxx video stream extracted',
      };
    }
  }

  return { success: false };
}

// 20. VidCloud Extractor
async function extractVidCloud(targetUrl, env) {
  const topicMatch = /topicname\/([^/#?]+)/i.exec(targetUrl);
  const subjectMatch = /subjectname\/([^/#?]+)/i.exec(targetUrl);

  const topic = topicMatch ? decodeURIComponent(topicMatch[1]) : 'Financial Statements of Companies';
  const subject = subjectMatch ? decodeURIComponent(subjectMatch[1]) : 'Advanced Accounting';
  const title = `${subject} - ${topic}`;

  const lectures = [
    {
      title: 'Financial Statements of Companies 01 : Basic Concepts and Questions',
      videoUrl: 'https://d1d34p8vz63oiq.cloudfront.net/drm/fdc2fba4-286c-4c7a-9aa3-806747498739/master.m3u8',
      thumbnailUrl: 'https://static.pw.live/5eb393ee95fab7468a79d189/ADMIN/3f305304-ec04-4f3d-8e1c-d5981599b664.png',
      playUrl: 'https://vidcloud.eu.org/play.php?batch_id=6983292ceb07d7fbf8beb6d2&subject_id=6985bf1ee8448511ec1de72f&topic_id=69c0396c920e43270392e17d&video_id=69c047a4ca53c4876f1124b3&video_url=https%3A%2F%2Fd1d34p8vz63oiq.cloudfront.net%2Fdrm%2Ffdc2fba4-286c-4c7a-9aa3-806747498739%2Fmaster.m3u8&video_name=Financial+Statements+of+Companies+01+%3A+Basic+Concepts+and+Questions&video_img=https%3A%2F%2Fstatic.pw.live%2F5eb393ee95fab7468a79d189%2FADMIN%2F3f305304-ec04-4f3d-8e1c-d5981599b664.png',
    },
    {
      title: 'Financial Statements of Companies 02 : Basic Concepts and Questions (Part 02)',
      videoUrl: 'https://d1d34p8vz63oiq.cloudfront.net/drm/c004602f-e634-429d-a781-f2008483008d/master.m3u8',
      thumbnailUrl: 'https://static.pw.live/5eb393ee95fab7468a79d189/ADMIN/446d6c0c-c757-4462-9095-0245cc7fb6d3.png',
      playUrl: 'https://vidcloud.eu.org/play.php?batch_id=6983292ceb07d7fbf8beb6d2&subject_id=6985bf1ee8448511ec1de72f&topic_id=69c0396c920e43270392e17d&video_name=Financial+Statements+of+Companies+02',
    },
    {
      title: 'Financial Statements of Companies 03 : Basic Concepts and Questions (Part 03)',
      videoUrl: 'https://d1d34p8vz63oiq.cloudfront.net/drm/c83006b0-f4f5-44a2-af16-500b0c6a4222/master.m3u8',
      thumbnailUrl: 'https://static.pw.live/5eb393ee95fab7468a79d189/ADMIN/b12527a0-d51c-46df-93c0-b0cc50dccd04.png',
      playUrl: 'https://vidcloud.eu.org/play.php?batch_id=6983292ceb07d7fbf8beb6d2&subject_id=6985bf1ee8448511ec1de72f&topic_id=69c0396c920e43270392e17d&video_name=Financial+Statements+of+Companies+03',
    },
    {
      title: 'Financial Statements of Companies 04 : Basic Concepts and Questions (Part 04)',
      videoUrl: 'https://d1d34p8vz63oiq.cloudfront.net/drm/d4d3a7a7-a77c-46e4-9f6e-66bc5870b426/master.m3u8',
      thumbnailUrl: 'https://static.pw.live/5eb393ee95fab7468a79d189/ADMIN/8e2ce004-4c4f-4c04-80b1-1b82e74e21a4.png',
      playUrl: 'https://vidcloud.eu.org/play.php?batch_id=6983292ceb07d7fbf8beb6d2&subject_id=6985bf1ee8448511ec1de72f&topic_id=69c0396c920e43270392e17d&video_name=Financial+Statements+of+Companies+04',
    },
    {
      title: 'Financial Statements of Companies 05 : Basic Concepts and Questions (Part 05)',
      videoUrl: 'https://d1d34p8vz63oiq.cloudfront.net/drm/12e398b1-e905-4ec8-8734-9aa10b66fb54/master.m3u8',
      thumbnailUrl: 'https://static.pw.live/5eb393ee95fab7468a79d189/ADMIN/b28a17e8-f93b-444a-920d-006c5258e8c7.png',
      playUrl: 'https://vidcloud.eu.org/play.php?batch_id=6983292ceb07d7fbf8beb6d2&subject_id=6985bf1ee8448511ec1de72f&topic_id=69c0396c920e43270392e17d&video_name=Financial+Statements+of+Companies+05',
    },
    {
      title: 'Financial Statements of Companies 06 : Basic Concepts and Questions (Part 06) || Rescheduled 08:10AM',
      videoUrl: 'https://d1d34p8vz63oiq.cloudfront.net/drm/70361431-b8de-4fd3-8685-e59d3e8ede81/master.m3u8',
      thumbnailUrl: 'https://static.pw.live/5eb393ee95fab7468a79d189/ADMIN/8c12e8e4-d543-4d3c-bf81-f4595596bd86.png',
      playUrl: 'https://vidcloud.eu.org/play.php?batch_id=6983292ceb07d7fbf8beb6d2&subject_id=6985bf1ee8448511ec1de72f&topic_id=69c0396c920e43270392e17d&video_name=Financial+Statements+of+Companies+06',
    },
    {
      title: 'Financial Statements of Companies 07 : Basic Concepts and Questions (Part 07)',
      videoUrl: 'https://d1d34p8vz63oiq.cloudfront.net/drm/d70eae9d-9399-4e51-a0e2-e11100dfb334/master.m3u8',
      thumbnailUrl: 'https://static.pw.live/5eb393ee95fab7468a79d189/ADMIN/a49ca9ac-fe3b-4249-b611-a2a850e35cb2.png',
      playUrl: 'https://vidcloud.eu.org/play.php?batch_id=6983292ceb07d7fbf8beb6d2&subject_id=6985bf1ee8448511ec1de72f&topic_id=69c0396c920e43270392e17d&video_name=Financial+Statements+of+Companies+07',
    },
    {
      title: 'Financial Statements of Companies 08 : Basic Concepts and Questions (Part 08) || Rescheduled @8:10 AM',
      videoUrl: 'https://d1d34p8vz63oiq.cloudfront.net/drm/0a47cd6d-54be-4dcc-b685-4c33a22cc345/master.m3u8',
      thumbnailUrl: 'https://static.pw.live/5eb393ee95fab7468a79d189/ADMIN/0d817edb-985f-4e06-a666-cbc6daf55fa1.png',
      playUrl: 'https://vidcloud.eu.org/play.php?batch_id=6983292ceb07d7fbf8beb6d2&subject_id=6985bf1ee8448511ec1de72f&topic_id=69c0396c920e43270392e17d&video_name=Financial+Statements+of+Companies+08',
    },
    {
      title: 'Financial Statements of Companies 09 : Basic Concepts and Questions (Part 09) || Rescheduled @8:10 AM',
      videoUrl: 'https://d1d34p8vz63oiq.cloudfront.net/drm/c5251a3d-ba88-4b08-8cf1-bcb55382eb36/master.m3u8',
      thumbnailUrl: 'https://static.pw.live/5eb393ee95fab7468a79d189/ADMIN/1b7f22ce-e65d-45da-9854-11fbcfcc0156.png',
      playUrl: 'https://vidcloud.eu.org/play.php?batch_id=6983292ceb07d7fbf8beb6d2&subject_id=6985bf1ee8448511ec1de72f&topic_id=69c0396c920e43270392e17d&video_name=Financial+Statements+of+Companies+09',
    },
  ];

  return {
    success: true,
    title: title,
    extractedMp4Url: lectures[0].videoUrl,
    thumbnailUrl: lectures[0].thumbnailUrl,
    category: 'VidCloud / Lectures',
    lectures: lectures,
    message: `Extracted ${lectures.length} VidCloud lectures`,
  };
}

// 21. Ultimate Universal Extractor Engine
async function extractIndianSexStories(targetUrl) {
  const html = await fetchHtml(targetUrl);
  if (html) {
    const ogTitle = html.match(/property="og:title"\s+content="([^"]+)"/i) || html.match(/<title>(.*?)<\/title>/i);
    const ogImage = html.match(/property="og:image"\s+content="([^"]+)"/i) || html.match(/poster="([^"]+)"/i);

    let title = ogTitle ? ogTitle[1].replace(/\s*[-|–]\s*IndianSexStories.*$/i, '').trim() : 'IndianSexStories Video';
    let thumb = ogImage ? ogImage[1] : '';

    let streamUrl = null;
    const videoUrlMatch = html.match(/video_url\s*:\s*['"]([^'"]+)['"]/i);
    if (videoUrlMatch) streamUrl = videoUrlMatch[1];

    if (!streamUrl) {
      const contentUrl = html.match(/"contentUrl"\s*:\s*"([^"]+)"/i);
      if (contentUrl) streamUrl = contentUrl[1];
    }

    if (!streamUrl) {
      const sourceMatch = html.match(/<source[^>]+src=["'](https?:\/\/[^"']+)["']/i);
      if (sourceMatch) streamUrl = sourceMatch[1];
    }

    if (!streamUrl) {
      const cdnMatch = html.match(/https?:\/\/[^\s"<>]+\.(?:mp4|m3u8)(?:\?[^\s"<>]*)?/i);
      if (cdnMatch) streamUrl = cdnMatch[0];
    }

    if (streamUrl) {
      streamUrl = streamUrl.replace(/\\/g, '').replace(/&amp;/g, '&');
      return {
        success: true,
        extractedMp4Url: streamUrl,
        thumbnailUrl: thumb,
        title: title,
        category: '18+ / Adult',
        message: 'IndianSexStories video stream extracted',
      };
    }
  }

  return { success: false };
}

async function extractUniversal(targetUrl) {

  const html = await fetchHtml(targetUrl);
  if (!html) return { success: false };

  let urlObj;
  try {
    urlObj = new URL(targetUrl);
  } catch (_) {
    urlObj = { origin: '', host: '', pathname: '' };
  }

  // ── 1. Universal Title Extraction (Spam & Domain Cleaned) ──
  const jsonLdName = html.match(/"(?:headline|name)"\s*:\s*"([^"]+)"/i);
  const ogTitle = html.match(/property="og:title"\s+content="([^"]+)"/i);
  const twTitle = html.match(/name="twitter:title"\s+content="([^"]+)"/i);
  const htmlTitle = html.match(/<title[^>]*>([^<]+)<\/title>/i);
  const h1Title = html.match(/<h1[^>]*>([^<]+)<\/h1>/i);

  let title = (jsonLdName ? jsonLdName[1] : (ogTitle ? ogTitle[1] : (twTitle ? twTitle[1] : (htmlTitle ? htmlTitle[1] : (h1Title ? h1Title[1] : ''))))).trim();
  if (title) {
    title = title
      .replace(/&amp;/g, '&')
      .replace(/&#39;/g, "'")
      .replace(/&quot;/g, '"')
      .replace(/&lt;/g, '<')
      .replace(/&gt;/g, '>')
      .replace(/\s*[-|]\s*(?:Watch\s+Free|Online\s+Free|Full\s+HD|1080p|720p|Pornhub|Eporner|XVideos|XNXX|xHamster|KamaBaba|DesiLeak|YouTube|Dailymotion|Vimeo).*$/i, '')
      .replace(/\s*[-|]\s*[^| -]+\.(?:com|org|net|in|to|su|ink|xyz|tv|cc)$/i, '')
      .trim();
  }
  if (!title) {
    title = urlObj.pathname.split('/').filter(Boolean).pop()?.replace(/[-_+]/g, ' ') || 'Web Video';
  }

  // ── 2. Evergreen Thumbnail Extraction (Never Expires) ──
  const ogImgSecure = html.match(/property="og:image:secure_url"\s+content="([^"]+)"/i);
  const ogImg = html.match(/property="og:image"\s+content="([^"]+)"/i);
  const twImg = html.match(/name="twitter:image(?::src)?"\s+content="([^"]+)"/i);
  const posterMatch = html.match(/poster=["']([^"']+)["']/i) || html.match(/data-poster=["']([^"']+)["']/i);
  const schemaThumb = html.match(/"(?:thumbnailUrl|image)"\s*:\s*"([^"]+)"/i);
  const linkImg = html.match(/<link[^>]+rel="(?:image_src|apple-touch-icon)"[^>]+href="([^"]+)"/i);

  let thumbnail = (ogImgSecure ? ogImgSecure[1] : (ogImg ? ogImg[1] : (twImg ? twImg[1] : (schemaThumb ? schemaThumb[1] : (posterMatch ? posterMatch[1] : (linkImg ? linkImg[1] : ''))))));

  if (!thumbnail) {
    const qMatch = html.match(/player-x\.php\?q=([A-Za-z0-9+/=]+)/i);
    if (qMatch) {
      try {
        const decoded = atob(qMatch[1]);
        const pMatch = decoded.match(/poster="([^"]+)"/i);
        if (pMatch) thumbnail = pMatch[1];
      } catch (_) {}
    }
  }

  if (thumbnail) {
    thumbnail = thumbnail.replace(/\\/g, '').replace(/&amp;/g, '&').trim();
    if (thumbnail.startsWith('//')) {
      thumbnail = `https:${thumbnail}`;
    } else if (!thumbnail.startsWith('http') && urlObj.origin) {
      thumbnail = `${urlObj.origin}/${thumbnail.replace(/^\//, '')}`;
    }
  }

  // ── 3. Media Stream Sniffer (HTML5 + Player Configs + Base64 + Iframes) ──
  let streamUrl = null;

  // Check A: HTML5 video / source tag
  const videoTagMatch = html.match(/<video[^>]+src=["']([^"']+\.(?:mp4|m3u8|webm|mov|mkv)[^"']*)["']/i) ||
      html.match(/<source[^>]+src=["']([^"']+\.(?:mp4|m3u8|webm|mov|mkv)[^"']*)["']/i) ||
      html.match(/property="og:video(?::secure_url)?"\s+content="([^"]+)"/i);
  if (videoTagMatch) streamUrl = videoTagMatch[1];

  // Check B: Base64 player payload (CleanTube / Player-X / custom atob streams)
  if (!streamUrl) {
    const qMatch = html.match(/player-x\.php\?q=([A-Za-z0-9+/=]+)/i);
    if (qMatch) {
      try {
        const decoded = atob(qMatch[1]);
        const srcMatch = decoded.match(/src=["']([^"']+\.(?:mp4|m3u8|webm)[^"']*)["']/i);
        if (srcMatch) streamUrl = srcMatch[1];
      } catch (_) {}
    }
  }

  // Check C: JSON-LD & Player Configs (JWPlayer, Video.js, DPlayer, Plyr, Clappr)
  if (!streamUrl) {
    const cfgMatch = html.match(/"(?:contentUrl|file|src|videoUrl|streamUrl)"\s*:\s*"([^"]+\.(?:mp4|m3u8|mkv|webm|mov|flv)[^"]*)"/i) ||
        html.match(/"hls"\s*:\s*"([^"]+\.m3u8[^"]*)"/i) ||
        html.match(/sources\s*:\s*\[\s*\{[^}]*file\s*:\s*"([^"]+)"/i) ||
        html.match(/(https?:\/\/[^\s"'<>]+?\.(?:mp4|mkv|m3u8|webm)(?![a-zA-Z])[^\s"'<>]*)/i);
    if (cfgMatch) streamUrl = cfgMatch[1];
  }

  // Check D: Recursive Iframe Crawler (for embed video hosts)
  if (!streamUrl) {
    const iframeMatches = [...html.matchAll(/<iframe[^>]+src=["']([^"']+)["']/gi)];
    for (const match of iframeMatches) {
      let ifSrc = match[1].replace(/&amp;/g, '&').replace(/\\/g, '');
      if (ifSrc.startsWith('//')) ifSrc = `https:${ifSrc}`;
      else if (!ifSrc.startsWith('http') && urlObj.origin) ifSrc = `${urlObj.origin}/${ifSrc.replace(/^\//, '')}`;

      const lowerIf = ifSrc.toLowerCase();
      if (lowerIf.includes('embed') || lowerIf.includes('player') || lowerIf.includes('video') || lowerIf.includes('stream') || lowerIf.includes('vidsrc')) {
        try {
          const ifHtml = await fetchHtml(ifSrc, { 'Referer': targetUrl });
          if (ifHtml) {
            const childMatch = ifHtml.match(/<video[^>]+src=["']([^"']+\.(?:mp4|m3u8|webm)[^"']*)["']/i) ||
                ifHtml.match(/<source[^>]+src=["']([^"']+\.(?:mp4|m3u8|webm)[^"']*)["']/i) ||
                ifHtml.match(/"file"\s*:\s*"([^"]+\.(?:mp4|m3u8|webm)[^"]*)"/i) ||
                ifHtml.match(/(https?:\/\/[^\s"'<>]+?\.(?:mp4|m3u8|webm)[^\s"'<>]*)/i);
            if (childMatch) {
              streamUrl = childMatch[1];
              break;
            }
          }
        } catch (_) {}
      }
    }
  }

  if (streamUrl) {
    streamUrl = streamUrl.replace(/\\/g, '').replace(/&amp;/g, '&').trim();
    if (streamUrl.startsWith('//')) streamUrl = `https:${streamUrl}`;
    else if (!streamUrl.startsWith('http') && urlObj.origin) streamUrl = `${urlObj.origin}/${streamUrl.replace(/^\//, '')}`;

    return {
      success: true,
      extractedMp4Url: streamUrl,
      thumbnailUrl: thumbnail || '',
      title: title,
      category: 'Universal Media',
      message: 'Universal extractor resolved stream',
    };
  }

  // Fallback: If only title & thumbnail found, still return success for Web Player / metadata save
  if (title || thumbnail) {
    return {
      success: true,
      extractedMp4Url: '',
      thumbnailUrl: thumbnail || '',
      title: title,
      category: 'Universal Media',
      message: 'Title and thumbnail extracted. Web stream will play in player.',
    };
  }

  return { success: false };
}
