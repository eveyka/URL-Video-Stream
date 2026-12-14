const axios = require('axios');
const crypto = require('crypto');

function isPrivateOrBlockedHost(hostname) {
  const host = (hostname || '').toLowerCase().trim().replace(/^\[|\]$/g, '');
  if (!host) return true;
  if (
    host === 'localhost' ||
    host.endsWith('.localhost') ||
    host.endsWith('.local') ||
    host.endsWith('.internal') ||
    host === 'metadata.google.internal' ||
    host === 'instance-data'
  ) {
    return true;
  }
  if (host.includes(':')) {
    if (
      host === '::1' ||
      host === '::' ||
      host.startsWith('fe80:') ||
      host.startsWith('fc') ||
      host.startsWith('fd') ||
      host.startsWith('::ffff:127.') ||
      host.startsWith('::ffff:10.') ||
      host.startsWith('::ffff:192.168.') ||
      host.startsWith('::ffff:169.254.')
    ) {
      return true;
    }
  }
  const m = host.match(/^(\d{1,3})\.(\d{1,3})\.(\d{1,3})\.(\d{1,3})$/);
  if (m) {
    const [a, b, c, d] = [m[1], m[2], m[3], m[4]].map((x) => parseInt(x, 10));
    if ([a, b, c, d].some((n) => n < 0 || n > 255)) return true;
    if (a === 0 || a === 10 || a === 127) return true;
    if (a === 169 && b === 254) return true;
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
    if (parsed.protocol !== 'http:' && parsed.protocol !== 'https:') {
      return { valid: false, error: 'Only HTTP/HTTPS URLs are allowed' };
    }
    if (parsed.username || parsed.password) {
      return { valid: false, error: 'Credentials in URL are blocked' };
    }
    if (isPrivateOrBlockedHost(parsed.hostname)) {
      return { valid: false, error: 'Private or internal network URLs are blocked' };
    }
    return { valid: true, url: parsed.toString() };
  } catch (_) {
    return { valid: false, error: 'Invalid stream url parameter' };
  }
}

function verifyHs256Jwt(token, secret) {
  if (!token || !secret) return null;
  const parts = token.split('.');
  if (parts.length !== 3) return null;
  const [headerB64, payloadB64, sigB64] = parts;
  const expectedSig = crypto
    .createHmac('sha256', secret)
    .update(`${headerB64}.${payloadB64}`)
    .digest('base64')
    .replace(/\+/g, '-')
    .replace(/\//g, '_')
    .replace(/=+$/, '');
  const a = Buffer.from(sigB64);
  const b = Buffer.from(expectedSig);
  if (a.length !== b.length || !crypto.timingSafeEqual(a, b)) return null;
  try {
    const payload = JSON.parse(Buffer.from(payloadB64, 'base64url').toString('utf8'));
    if (typeof payload.exp === 'number' && payload.exp < Math.floor(Date.now() / 1000)) {
      return null;
    }
    return payload;
  } catch (_) {
    return null;
  }
}

module.exports = async (req, res) => {
  res.setHeader('Access-Control-Allow-Origin', '*');
  res.setHeader('Access-Control-Allow-Methods', 'GET, OPTIONS');
  res.setHeader('Access-Control-Allow-Headers', 'Content-Type, Authorization, Range');

  if (req.method === 'OPTIONS') {
    return res.status(200).end();
  }

  // Enforce Bearer/query JWT authentication when JWT_SECRET is configured
  const jwtSecret = process.env.JWT_SECRET;
  if (jwtSecret) {
    const authHeader = req.headers.authorization || '';
    const bearer = authHeader.startsWith('Bearer ') ? authHeader.slice(7).trim() : '';
    const token = bearer || (req.query && req.query.token ? String(req.query.token) : '');
    const claims = verifyHs256Jwt(token, jwtSecret);
    if (!claims) {
      return res.status(401).json({ error: 'Authentication required' });
    }
  }

  const { url, country } = req.query;
  if (!url) {
    return res.status(400).json({ error: 'Missing stream url parameter' });
  }

  const urlCheck = validateSafeUrl(url);
  if (!urlCheck.valid) {
    return res.status(400).json({ error: urlCheck.error });
  }

  // Country spoofing IP mapping
  const countryIpMap = {
    US: '64.233.160.1', // Google USA
    GB: '151.101.0.81', // UK
    JP: '106.187.0.1', // Japan
    DE: '185.85.220.1', // Germany
    SG: '128.199.64.1', // Singapore
    CA: '198.51.100.1', // Canada
    FR: '51.15.0.1', // France
    KR: '110.45.0.1', // South Korea
    IN: '103.21.244.1', // India
  };

  const targetIp = countryIpMap[country] || countryIpMap.US;

  const reqHeaders = {
    'User-Agent':
      'Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/124.0.0.0 Safari/537.36',
    'X-Forwarded-For': targetIp,
    'Client-IP': targetIp,
    Accept: '*/*',
  };

  // Forward Range header for video seeking
  if (req.headers.range) {
    reqHeaders.Range = req.headers.range;
  }

  try {
    const streamRes = await axios.get(urlCheck.url, {
      responseType: 'stream',
      timeout: 20000,
      maxRedirects: 5,
      headers: reqHeaders,
      validateStatus: (status) => status >= 200 && status < 400,
    });

    res.status(streamRes.status);

    if (streamRes.headers['content-range']) {
      res.setHeader('Content-Range', streamRes.headers['content-range']);
    }
    if (streamRes.headers['content-length']) {
      res.setHeader('Content-Length', streamRes.headers['content-length']);
    }
    if (streamRes.headers['accept-ranges']) {
      res.setHeader('Accept-Ranges', streamRes.headers['accept-ranges']);
    }

    const contentType =
      streamRes.headers['content-type'] ||
      (urlCheck.url.includes('.mkv') ? 'video/x-matroska' : 'video/mp4');
    res.setHeader('Content-Type', contentType);

    req.on('close', () => {
      if (streamRes.data && typeof streamRes.data.destroy === 'function') {
        streamRes.data.destroy();
      }
    });

    streamRes.data.on('error', () => {
      if (!res.headersSent) {
        res.status(502).end();
      } else {
        res.end();
      }
    });

    streamRes.data.pipe(res);
  } catch (err) {
    if (!res.headersSent) {
      return res
        .status(502)
        .json({ error: 'Proxy stream connection failed', details: err.message });
    }
    res.end();
  }
};
