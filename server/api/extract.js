const axios = require('axios');

const DEFAULT_HEADERS = {
  'User-Agent': 'Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/124.0.0.0 Safari/537.36',
  'Accept': 'text/html,application/xhtml+xml,application/xml;q=0.9,*/*;q=0.8',
  'Accept-Language': 'en-US,en;q=0.9',
};

async function fetchHtml(targetUrl, customHeaders = {}) {
  try {
    const res = await axios.get(targetUrl, {
      headers: { ...DEFAULT_HEADERS, ...customHeaders },
      timeout: 8000,
    });
    return res.data;
  } catch (_) {
    return '';
  }
}

module.exports = async (req, res) => {
  res.setHeader('Access-Control-Allow-Origin', '*');
  res.setHeader('Access-Control-Allow-Methods', 'GET, POST, OPTIONS');
  res.setHeader('Access-Control-Allow-Headers', '*');

  if (req.method === 'OPTIONS') {
    return res.status(200).end();
  }

  const url = req.query.url || (req.body && req.body.url);
  if (!url) {
    return res.status(400).json({ success: false, message: 'Missing target URL' });
  }

  const cleanUrl = url.trim();
  const lowerUrl = cleanUrl.toLowerCase();

  try {
    let result = null;

    if (lowerUrl.includes('xhamster')) {
      result = await extractXHamster(cleanUrl);
    } else if (lowerUrl.includes('hubstream')) {
      result = await extractHubStream(cleanUrl);
    } else if (lowerUrl.includes('hdstream4u')) {
      result = await extractHDStream4U(cleanUrl);
    } else if (lowerUrl.includes('wankoz')) {
      result = await extractWankoz(cleanUrl);
    } else if (lowerUrl.includes('hdmovieschannel')) {
      result = await extractHDMoviesChannel(cleanUrl);
    } else if (lowerUrl.includes('freepornvideos.xxx')) {
      result = await extractFreePornVideos(cleanUrl);
    } else if (lowerUrl.includes('hotpic.me') || lowerUrl.includes('hotpic.cc') || lowerUrl.includes('kiwi99')) {
      result = await extractHotPic(cleanUrl);
    } else if (lowerUrl.includes('tik.porn')) {
      result = await extractTikPorn(cleanUrl);
    } else if (lowerUrl.includes('xvideos')) {
      result = await extractXVideos(cleanUrl);
    } else if (lowerUrl.includes('freepornvideo.sex')) {
      result = await extractFreePornVideoSex(cleanUrl);
    } else if (lowerUrl.includes('desileak')) {
      result = await extractDesiLeak(cleanUrl);
    } else if (lowerUrl.includes('kamababa')) {
      result = await extractKamaBaba(cleanUrl);
    } else if (lowerUrl.includes('instagram.com') || lowerUrl.includes('instagr.am')) {
      result = await extractInstagram(cleanUrl);
    } else if (lowerUrl.includes('pinterest.') || lowerUrl.includes('pin.it')) {
      result = await extractPinterest(cleanUrl);
    } else if (lowerUrl.includes('pornhub')) {
      result = await extractPornhub(cleanUrl);
    } else if (lowerUrl.includes('eporner')) {
      result = await extractEporner(cleanUrl);
    } else if (lowerUrl.includes('you-porn') || lowerUrl.includes('youporn')) {
      result = await extractYouPorn(cleanUrl);
    } else if (lowerUrl.includes('deviants.com')) {
      result = await extractDeviants(cleanUrl);
    } else if (lowerUrl.includes('avexxx.com')) {
      result = await extractAvexxx(cleanUrl);
    } else if (lowerUrl.includes('indiansexstories3.com') || lowerUrl.includes('indiansexstories')) {
      result = await extractIndianSexStories(cleanUrl);
    }

    if (result && result.success) {
      res.setHeader('Cache-Control', 'public, max-age=900, s-maxage=900');
      return res.json(result);
    }

    // Universal Fallback Engine
    const universalResult = await extractUniversal(cleanUrl);
    if (universalResult && universalResult.success) {
      res.setHeader('Cache-Control', 'public, max-age=900, s-maxage=900');
      return res.json(universalResult);
    }

    return res.status(404).json({ success: false, message: 'Extraction failed' });
  } catch (err) {
    return res.status(500).json({ success: false, error: err.message });
  }
};

// ── Site Extractors ──────────────────────────────────────────────────────────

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

  const hlsMatch = html.match(/rel="preload"[^>]+href="(https?:\/\/[^"]+\.m3u8[^"]*)"/i) ||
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
    return { success: true, extractedMp4Url: hlsMatch[1], thumbnailUrl: thumb, title, category: '18+ / Adult', message: 'xHamster stream extracted' };
  }
  return { success: false, title, thumbnailUrl: thumb };
}

function decryptHubStreamData(hexData, streamId, host = 'hubstream.art', protocol = 'https:') {
  try {
    const keyStr = "kiemtienmua911ca";
    const hashVal = `#${streamId}`;
    const elen = protocol.length;
    const rlen = elen + 2;
    const g = elen * rlen;

    let B = "";
    for (let se = 1; se < 10; se++) {
      B += String.fromCodePoint(se + g);
    }

    const oe = "111";
    const firstCharCode = hashVal.codePointAt(0) || 0;
    const ye = oe.length * firstCharCode;
    const ve = parseInt(oe) * 1 + elen;
    const p = ve + 4;
    const x = protocol.codePointAt(1) || 0;
    const me = x - 2;

    B += String.fromCharCodes(g, parseInt(oe), ye, ve, p, x, me);
    const ivStr = B;

    const decipher = crypto.createDecipheriv('aes-128-cbc', Buffer.from(keyStr, 'utf-8'), Buffer.from(ivStr, 'utf-8'));
    let decrypted = decipher.update(hexData, 'hex', 'utf8');
    decrypted += decipher.final('utf8');
    return JSON.parse(decrypted);
  } catch (e) {
    return null;
  }
}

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
        }
      });
      if (resp.ok) {
        const hexText = (await resp.text()).trim();
        const data = decryptHubStreamData(hexText, streamId, parsed.host, parsed.protocol);
        if (data) {
          let videoUrl = data.cfNative || data.hlsVideoTiktok || data.source || data.cf;
          if (videoUrl && /^https?:\/\/\d+\.\d+\.\d+\.\d+/.test(videoUrl)) {
            if (data.cfNative) videoUrl = data.cfNative;
            else if (data.hlsVideoTiktok) videoUrl = data.hlsVideoTiktok;
          }
          if (videoUrl && videoUrl.startsWith('/')) {
            videoUrl = `https://${parsed.host}${videoUrl}`;
          }
          let thumb = data.poster || '';
          if (thumb && thumb.startsWith('/')) {
            thumb = `https://${parsed.host}${thumb}`;
          }
          let title = data.title || `HubStream Video (${streamId})`;

          if (videoUrl) {
            return {
              success: true,
              extractedMp4Url: videoUrl,
              thumbnailUrl: thumb,
              title: title,
              category: 'Movies / Streams',
              message: 'HubStream video extracted successfully'
            };
          }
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
    return { success: true, extractedMp4Url: videoMatch[1], thumbnailUrl: thumb, title, category: 'Movies / Streams', message: 'HubStream video extracted' };
  }
  return { success: false };
}

async function extractHDStream4U(targetUrl) {
  const html = await fetchHtml(targetUrl);
  const titleMatch = html.match(/property="og:title"\s+content="([^"]+)"/i) || html.match(/<title>([^<]+)<\/title>/i);
  let title = titleMatch ? titleMatch[1].replace(/HDStream4U/i, '').trim() : 'HDStream4U Video';

  const thumbMatch = html.match(/property="og:image"\s+content="([^"]+)"/i) || html.match(/poster=["'](https?:\/\/[^"']+)["']/i);
  let thumb = thumbMatch ? thumbMatch[1] : '';

  const srcMatch = html.match(/file:\s*["'](https?:\/\/[^"']+)["']/i) || html.match(/<source[^>]+src=["'](https?:\/\/[^"']+)["']/i) || html.match(/(https?:\/\/[^\s"'<>]+\.(?:m3u8|mp4)[^\s"'<>]*)/i);
  if (srcMatch) {
    return { success: true, extractedMp4Url: srcMatch[1], thumbnailUrl: thumb, title, category: 'Movies / Streams', message: 'HDStream4U stream extracted' };
  }
  return { success: false };
}

async function extractWankoz(targetUrl) {
  const html = await fetchHtml(targetUrl);
  const titleMatch = html.match(/property="og:title"\s+content="([^"]+)"/i) || html.match(/<title>([^<]+)<\/title>/i);
  let title = titleMatch ? titleMatch[1].replace(/- Wankoz.*$/i, '').trim() : 'Wankoz Video';

  const thumbMatch = html.match(/property="og:image"\s+content="([^"]+)"/i) || html.match(/poster=["'](https?:\/\/[^"']+)["']/i);
  let thumb = thumbMatch ? thumbMatch[1] : '';

  const videoMatch = html.match(/<source[^>]+src=["'](https?:\/\/[^"']+)["']/i) || html.match(/(https?:\/\/[^\s"'<>]+\.(?:mp4|m3u8)[^\s"'<>]*)/i);
  if (videoMatch) {
    return { success: true, extractedMp4Url: videoMatch[1].replace(/\\/g, ''), thumbnailUrl: thumb, title, category: '18+ / Adult', message: 'Wankoz video extracted' };
  }
  return { success: false };
}

async function extractHDMoviesChannel(targetUrl) {
  const html = await fetchHtml(targetUrl);
  const titleMatch = html.match(/property="og:title"\s+content="([^"]+)"/i) || html.match(/<title>([^<]+)<\/title>/i);
  let title = titleMatch ? titleMatch[1].replace(/HDMoviesChannel/i, '').trim() : 'HDMoviesChannel Video';

  const thumbMatch = html.match(/property="og:image"\s+content="([^"]+)"/i) || html.match(/poster=["'](https?:\/\/[^"']+)["']/i);
  let thumb = thumbMatch ? thumbMatch[1] : '';

  const videoMatch = html.match(/<source[^>]+src=["'](https?:\/\/[^"']+)["']/i) || html.match(/(https?:\/\/[^\s"'<>]+\.(?:m3u8|mp4)[^\s"'<>]*)/i);
  if (videoMatch) {
    return { success: true, extractedMp4Url: videoMatch[1], thumbnailUrl: thumb, title, category: 'Movies', message: 'HDMoviesChannel video extracted' };
  }
  return { success: false };
}

async function extractFreePornVideos(targetUrl) {
  const html = await fetchHtml(targetUrl);
  const titleMatch = html.match(/property="og:title"\s+content="([^"]+)"/i) || html.match(/<title>([^<]+)<\/title>/i);
  let title = titleMatch ? titleMatch[1].replace(/- FreePornVideos.*$/i, '').trim() : 'FreePornVideos Video';

  const thumbMatch = html.match(/property="og:image"\s+content="([^"]+)"/i) || html.match(/poster=["'](https?:\/\/[^"']+)["']/i);
  let thumb = thumbMatch ? thumbMatch[1] : '';

  const videoMatch = html.match(/video_url\s*:\s*['"](https?:\/\/[^'"]+)['"]/i) || html.match(/(https?:\/\/[^\s"'<>]+\.(?:mp4|m3u8)[^\s"'<>]*)/i);
  if (videoMatch) {
    return { success: true, extractedMp4Url: videoMatch[1].replace(/\\/g, ''), thumbnailUrl: thumb, title, category: '18+ / Adult', message: 'FreePornVideos stream extracted' };
  }
  return { success: false };
}

async function extractHotPic(targetUrl) {
  const html = await fetchHtml(targetUrl);
  const headlineMatch = html.match(/"headline"\s*:\s*"([^"]+)"/) || html.match(/<title>([^<]+)<\/title>/i);
  let title = headlineMatch ? headlineMatch[1].replace(/\\"/g, '"').trim() : 'HotPic Video';

  const thumbMatch = html.match(/poster=["'](https?:\/\/[^"']+)["']/) || html.match(/"image"\s*:\s*"(https?:\/\/[^"]+)"/);
  let thumbnailUrl = thumbMatch ? thumbMatch[1] : '';

  const videoMatch = html.match(/<source[^>]+src=["'](https?:\/\/[^"']+\.mp4[^"']*)["']/i) || html.match(/(https?:\/\/[^\s"'<>]+\.mp4(?![a-zA-Z])[^\s"'<>]*)/i);
  if (videoMatch) {
    return { success: true, extractedMp4Url: videoMatch[1], thumbnailUrl, title, category: '18+ / Adult', message: 'HotPic video extracted' };
  }
  return { success: false };
}

async function extractTikPorn(targetUrl) {
  const html = await fetchHtml(targetUrl);
  const titleMatch = html.match(/property="og:title"\s+content="([^"]+)"/i) || html.match(/<title>([^<]+)<\/title>/i);
  let title = titleMatch ? titleMatch[1].replace(/- TikPorn.*$/i, '').trim() : 'TikPorn Video';

  const thumbMatch = html.match(/property="og:image"\s+content="([^"]+)"/i) || html.match(/poster=["'](https?:\/\/[^"']+)["']/i);
  let thumb = thumbMatch ? thumbMatch[1] : '';

  const videoMatch = html.match(/<source[^>]+src=["'](https?:\/\/[^"']+)["']/i) || html.match(/(https?:\/\/[^\s"'<>]+\.(?:mp4|m3u8)[^\s"'<>]*)/i);
  if (videoMatch) {
    return { success: true, extractedMp4Url: videoMatch[1].replace(/\\/g, ''), thumbnailUrl: thumb, title, category: '18+ / Adult', message: 'TikPorn video extracted' };
  }
  return { success: false };
}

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
    return { success: true, extractedMp4Url: streamUrl, thumbnailUrl: thumb, title, category: '18+ / Adult', message: 'XVideos stream extracted' };
  }
  return { success: false };
}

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
      return { success: true, extractedMp4Url: videoUrlMatch[1], thumbnailUrl, title, category: '18+ / Adult', message: 'FreePornVideo direct CDN resolved' };
    }
  }
  return { success: false };
}

async function extractDesiLeak(targetUrl) {
  const html = await fetchHtml(targetUrl);
  const titleMatch = html.match(/property="og:title"\s+content="([^"]+)"/i) || html.match(/<title>([^<]+)<\/title>/i);
  let title = titleMatch ? titleMatch[1].replace(/- DesiLeak.*$/i, '').trim() : 'DesiLeak Video';

  const thumbMatch = html.match(/property="og:image"\s+content="([^"]+)"/i) || html.match(/poster=["'](https?:\/\/[^"']+)["']/i);
  let thumb = thumbMatch ? thumbMatch[1] : '';

  const videoMatch = html.match(/<source[^>]+src=["'](https?:\/\/[^"']+)["']/i) || html.match(/(https?:\/\/[^\s"'<>]+\.(?:mp4|m3u8)[^\s"'<>]*)/i);
  if (videoMatch) {
    return { success: true, extractedMp4Url: videoMatch[1].replace(/\\/g, ''), thumbnailUrl: thumb, title, category: '18+ / Adult', message: 'DesiLeak video extracted' };
  }
  return { success: false };
}

async function extractKamaBaba(targetUrl) {
  const html = await fetchHtml(targetUrl);
  const titleMatch = html.match(/property="og:title"\s+content="([^"]+)"/i) || html.match(/<title>([^<]+)<\/title>/i);
  let title = titleMatch ? titleMatch[1].replace(/- KamaBaba.*$/i, '').trim() : 'KamaBaba Post';

  const thumbMatch = html.match(/property="og:image"\s+content="([^"]+)"/i) || html.match(/src=["'](https?:\/\/[^"']+\.(?:jpg|png|webp|jpeg)[^"']*)["']/i);
  let thumb = thumbMatch ? thumbMatch[1] : '';

  const videoMatch = html.match(/<source[^>]+src=["'](https?:\/\/[^"']+)["']/i) || html.match(/(https?:\/\/[^\s"'<>]+\.(?:mp4|m3u8)[^\s"'<>]*)/i);
  if (videoMatch) {
    return { success: true, extractedMp4Url: videoMatch[1], thumbnailUrl: thumb, title, category: '18+ / Adult', message: 'KamaBaba video stream extracted' };
  }
  return { success: false };
}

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
    return { success: true, extractedMp4Url: (vMatch[1] || vMatch[0]).replace(/\\/g, '').replace(/&amp;/g, '&'), thumbnailUrl, title, category: 'Shorts / Reels', message: 'Instagram Reel video extracted' };
  }
  return { success: false };
}

async function extractPinterest(targetUrl) {
  const html = await fetchHtml(targetUrl);
  const titleMatch = html.match(/property="og:title"\s+content="([^"]+)"/i) || html.match(/<title>([^<]+)<\/title>/i);
  let title = titleMatch ? titleMatch[1].replace(/&amp;/g, '&').trim() : 'Pinterest Video';

  const thumbMatch = html.match(/property="og:image"\s+content="([^"]+)"/i);
  let thumbnailUrl = thumbMatch ? thumbMatch[1].replace(/\\/g, '') : '';

  const mp4Match = html.match(/https?:\\\/\\\/v1\.pinimg\.com\\\/videos\\\/[^\s"'\\]+\.mp4[^\s"'\\]*/gi) || html.match(/https?:\/\/v1\.pinimg\.com\/videos\/[^\s"'\\]+\.mp4[^\s"'\\]*/gi);
  if (mp4Match && mp4Match.length > 0) {
    return { success: true, extractedMp4Url: mp4Match[0].replace(/\\/g, ''), thumbnailUrl, title, category: 'Shorts / Reels', message: 'Pinterest video extracted' };
  }
  return { success: false };
}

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
    return { success: true, extractedMp4Url: videoMatch[1].replace(/\\/g, ''), thumbnailUrl: thumb, title, category: '18+ / Adult', message: 'Pornhub stream extracted' };
  }
  return { success: false };
}

async function extractEporner(targetUrl) {
  const vidMatch = targetUrl.match(/eporner\.com\/(?:video-|hd-porn\/|embed\/)?([a-zA-Z0-9]+)/i);
  const videoId = (vidMatch && vidMatch[1] && vidMatch[1].length >= 5) ? vidMatch[1] : null;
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

  const titleMatch = html.match(/property="og:title"\s+content="([^"]+)"/i) || html.match(/<title>([^<]+)<\/title>/i);
  let title = titleMatch ? titleMatch[1].trim() : 'Media Video';

  const thumbMatch = html.match(/property="og:image"\s+content="([^"]+)"/i) || html.match(/poster=["'](https?:\/\/[^"']+)["']/i);
  let thumbnail = thumbMatch ? thumbMatch[1] : '';

  const videoMatch = html.match(/<source[^>]+src=["'](https?:\/\/[^"']+)["']/i) ||
                     html.match(/(https?:\/\/[^\s"'<>]+?\.(?:mp4|mkv|m3u8|webm)(?![a-zA-Z])[^\s"'<>]*)/i);

  if (videoMatch) {
    return { success: true, extractedMp4Url: (videoMatch[1] || videoMatch[0]).replace(/&amp;/g, '&').replace(/\\/g, ''), thumbnailUrl: thumbnail, title, category: 'Universal Media', message: 'Universal extractor resolved stream' };
  }
  return { success: false };
}
