// Modular Cloudflare Workers API Router for LinkStream (D1 + R2 + Zero-Firebase Auth)
// All sensitive secrets (JWT_SECRET, ADMIN_EMAIL, GOOGLE_CLIENT_ID, RAZORPAY_KEY_SECRET)
// must be set via `npx wrangler secret put <NAME>`.

const encoder = new TextEncoder();
const decoder = new TextDecoder();

export function jsonResponse(data, status = 200, extraHeaders = {}) {
  return new Response(JSON.stringify(data), {
    status,
    headers: {
      'Access-Control-Allow-Origin': '*',
      'Access-Control-Allow-Methods': 'GET, POST, PUT, PATCH, DELETE, OPTIONS',
      'Access-Control-Allow-Headers': 'Content-Type, Authorization, Range',
      'Content-Type': 'application/json',
      ...extraHeaders,
    },
  });
}

export function errorResponse(message, status = 400, extra = {}) {
  return jsonResponse({ success: false, error: message, message, ...extra }, status);
}

// ── SSRF & URL Validation ────────────────────────────────────────────────────

function isPrivateOrBlockedHost(hostname) {
  const host = (hostname || '').toLowerCase().trim();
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

  // Strip IPv6 brackets
  const cleanHost = host.replace(/^\[|\]$/g, '');

  // Block IPv6 private/loopback/link-local/ULA
  if (cleanHost.includes(':')) {
    const lowerV6 = cleanHost.toLowerCase();
    if (
      lowerV6 === '::1' ||
      lowerV6 === '::' ||
      lowerV6.startsWith('fe80:') ||
      lowerV6.startsWith('fc') ||
      lowerV6.startsWith('fd') ||
      lowerV6.startsWith('::ffff:127.') ||
      lowerV6.startsWith('::ffff:10.') ||
      lowerV6.startsWith('::ffff:192.168.') ||
      lowerV6.startsWith('::ffff:169.254.')
    ) {
      return true;
    }
  }

  // Block IPv4 private / loopback / link-local / CGNAT / multicast
  const ipv4Match = cleanHost.match(/^(\d{1,3})\.(\d{1,3})\.(\d{1,3})\.(\d{1,3})$/);
  if (ipv4Match) {
    const a = parseInt(ipv4Match[1], 10);
    const b = parseInt(ipv4Match[2], 10);
    const c = parseInt(ipv4Match[3], 10);
    const d = parseInt(ipv4Match[4], 10);
    if ([a, b, c, d].some((n) => n < 0 || n > 255)) return true;

    if (a === 0) return true; // 0.0.0.0/8
    if (a === 10) return true; // 10.0.0.0/8
    if (a === 127) return true; // 127.0.0.0/8
    if (a === 169 && b === 254) return true; // 169.254.0.0/16 metadata / link-local
    if (a === 172 && b >= 16 && b <= 31) return true; // 172.16.0.0/12
    if (a === 192 && b === 168) return true; // 192.168.0.0/16
    if (a === 100 && b >= 64 && b <= 127) return true; // 100.64.0.0/10 CGNAT
    if (a >= 224) return true; // Multicast / reserved
  }

  return false;
}

export function validateSafePublicUrl(rawUrl) {
  if (!rawUrl || typeof rawUrl !== 'string') {
    return { valid: false, error: 'Missing URL' };
  }
  let parsed;
  try {
    parsed = new URL(rawUrl.trim());
  } catch (_) {
    return { valid: false, error: 'Invalid URL format' };
  }
  if (parsed.protocol !== 'http:' && parsed.protocol !== 'https:') {
    return { valid: false, error: 'Only HTTP/HTTPS URLs are allowed' };
  }
  if (parsed.username || parsed.password) {
    return { valid: false, error: 'Embedded credentials in URL are not allowed' };
  }
  if (isPrivateOrBlockedHost(parsed.hostname)) {
    return { valid: false, error: 'Private or internal network URLs are blocked' };
  }
  return { valid: true, url: parsed.toString(), parsed };
}

export function sanitizeR2Key(key) {
  if (!key || typeof key !== 'string') return '';
  const cleaned = key.replace(/\\+/g, '/').replace(/^\/+/, '');
  if (cleaned.includes('..') || cleaned.length === 0 || cleaned.length > 300) {
    return '';
  }
  return cleaned.replace(/[^a-zA-Z0-9/._-]/g, '_');
}

// ── Base64URL & Web Crypto JWT (HS256) ───────────────────────────────────────

function base64UrlEncodeBytes(bytes) {
  let binary = '';
  for (let i = 0; i < bytes.length; i++) {
    binary += String.fromCharCode(bytes[i]);
  }
  return btoa(binary).replace(/\+/g, '-').replace(/\//g, '_').replace(/=+$/, '');
}

function base64UrlEncodeJson(obj) {
  return base64UrlEncodeBytes(encoder.encode(JSON.stringify(obj)));
}

function base64UrlDecodeBytes(str) {
  let base64 = str.replace(/-/g, '+').replace(/_/g, '/');
  while (base64.length % 4 !== 0) base64 += '=';
  const binary = atob(base64);
  const bytes = new Uint8Array(binary.length);
  for (let i = 0; i < binary.length; i++) {
    bytes[i] = binary.charCodeAt(i);
  }
  return bytes;
}

async function getHmacKey(secret, usage = ['sign', 'verify']) {
  return crypto.subtle.importKey(
    'raw',
    encoder.encode(secret),
    { name: 'HMAC', hash: 'SHA-256' },
    false,
    usage
  );
}

export async function signJwt(payload, secret, ttlSeconds = 30 * 24 * 3600) {
  if (!secret) throw new Error('JWT_SECRET is not configured');
  const now = Math.floor(Date.now() / 1000);
  const fullPayload = {
    ...payload,
    iat: now,
    exp: now + ttlSeconds,
  };
  const headerB64 = base64UrlEncodeJson({ alg: 'HS256', typ: 'JWT' });
  const payloadB64 = base64UrlEncodeJson(fullPayload);
  const signingInput = `${headerB64}.${payloadB64}`;
  const key = await getHmacKey(secret, ['sign']);
  const sigBuf = await crypto.subtle.sign('HMAC', key, encoder.encode(signingInput));
  const sigB64 = base64UrlEncodeBytes(new Uint8Array(sigBuf));
  return `${signingInput}.${sigB64}`;
}

export async function verifyJwt(token, secret) {
  if (!token || !secret) return null;
  const parts = token.split('.');
  if (parts.length !== 3) return null;
  const [headerB64, payloadB64, sigB64] = parts;
  try {
    const signingInput = `${headerB64}.${payloadB64}`;
    const key = await getHmacKey(secret, ['verify']);
    const sigBytes = base64UrlDecodeBytes(sigB64);
    const valid = await crypto.subtle.verify(
      'HMAC',
      key,
      sigBytes,
      encoder.encode(signingInput)
    );
    if (!valid) return null;

    const payloadJson = decoder.decode(base64UrlDecodeBytes(payloadB64));
    const payload = JSON.parse(payloadJson);
    const now = Math.floor(Date.now() / 1000);
    if (typeof payload.exp === 'number' && payload.exp < now) {
      return null;
    }
    return payload;
  } catch (_) {
    return null;
  }
}

async function computeHmacSha256Hex(message, secret) {
  const key = await getHmacKey(secret, ['sign']);
  const sigBuf = await crypto.subtle.sign('HMAC', key, encoder.encode(message));
  return Array.from(new Uint8Array(sigBuf))
    .map((b) => b.toString(16).padStart(2, '0'))
    .join('');
}

function timingSafeEqualHex(a, b) {
  if (typeof a !== 'string' || typeof b !== 'string' || a.length !== b.length) {
    return false;
  }
  let diff = 0;
  for (let i = 0; i < a.length; i++) {
    diff |= a.charCodeAt(i) ^ b.charCodeAt(i);
  }
  return diff === 0;
}

function isAdminEmail(email, env) {
  if (!email) return false;
  const configured = (env.ADMIN_EMAIL || '')
    .split(',')
    .map((e) => e.trim().toLowerCase())
    .filter(Boolean);
  if (configured.length === 0) return false;
  return configured.includes(email.trim().toLowerCase());
}

export async function authenticateRequest(request, env) {
  const authHeader = request.headers.get('Authorization') || '';
  if (!authHeader.startsWith('Bearer ')) return null;
  const token = authHeader.slice(7).trim();
  if (!token) return null;
  const jwtSecret = env.JWT_SECRET;
  if (!jwtSecret) return null;

  const claims = await verifyJwt(token, jwtSecret);
  if (!claims || !claims.uid) return null;

  if (env.DB) {
    const dbUser = await env.DB.prepare(
      'SELECT uid, email, display_name, photo_url, role, is_guest, pinned_tv_channels, pinned_home_channels, created_at, updated_at FROM users WHERE uid = ?'
    )
      .bind(claims.uid)
      .first();
    if (dbUser) {
      return formatUserRow(dbUser);
    }
  }

  return {
    uid: claims.uid,
    email: claims.email || '',
    displayName: claims.displayName || 'User',
    photoUrl: '',
    role: claims.role === 'admin' ? 'admin' : 'user',
    isGuest: !!claims.isGuest,
    pinnedTvChannels: [],
    pinnedHomeChannels: [],
    createdAt: new Date().toISOString(),
  };
}

export async function requireAuth(request, env) {
  if (!env.JWT_SECRET) {
    return { error: errorResponse('Server auth secret is not configured', 500) };
  }
  const user = await authenticateRequest(request, env);
  if (!user) {
    return { error: errorResponse('Authentication required', 401) };
  }
  return { user };
}

export async function requireAdmin(request, env) {
  const auth = await requireAuth(request, env);
  if (auth.error) return auth;
  if (auth.user.role !== 'admin') {
    return { error: errorResponse('Admin privileges required', 403) };
  }
  return auth;
}

// ── Row Formatters ───────────────────────────────────────────────────────────

function safeJsonParse(str, fallback) {
  if (!str || typeof str !== 'string') return fallback;
  try {
    return JSON.parse(str);
  } catch (_) {
    return fallback;
  }
}

function formatUserRow(row) {
  return {
    uid: row.uid,
    email: row.email || '',
    displayName: row.display_name || 'User',
    photoUrl: row.photo_url || '',
    role: row.role || 'user',
    isGuest: !!row.is_guest,
    pinnedTvChannels: safeJsonParse(row.pinned_tv_channels, []),
    pinnedHomeChannels: safeJsonParse(row.pinned_home_channels, []),
    createdAt: row.created_at || new Date().toISOString(),
    updatedAt: row.updated_at || new Date().toISOString(),
  };
}

function formatLinkRow(row, savedByUsers = []) {
  return {
    id: row.id,
    userId: row.user_id,
    userName: row.user_name || 'User',
    userAvatar: row.user_avatar || '',
    title: row.title || 'Untitled Link',
    description: row.description || '',
    originalUrl: row.original_url || '',
    extractedMp4Url: row.extracted_mp4_url || null,
    thumbnailUrl: row.thumbnail_url || '',
    category: row.category || 'Other',
    isPublic: !!row.is_public,
    views: Number(row.views || 0),
    likes: Number(row.likes || 0),
    savedByUsers: savedByUsers,
    isPortrait: !!row.is_portrait,
    isImage: !!row.is_image,
    albumId: row.album_id || null,
    albumName: row.album_name || null,
    hasCustomThumbnail: !!row.has_custom_thumbnail,
    hasCustomTitle: !!row.has_custom_title,
    extractedAt: row.extracted_at || null,
    isProcessing: !!row.is_processing,
    processingStatus: row.processing_status || null,
    duration: row.duration || null,
    videoUploadDate: row.video_upload_date || null,
    createdAt: row.created_at || new Date().toISOString(),
  };
}

function formatAlbumRow(row, extras = {}) {
  return {
    id: row.id,
    userId: row.user_id,
    userName: row.user_name || 'User',
    userAvatar: row.user_avatar || '',
    title: row.title || 'Untitled Album',
    description: row.description || '',
    isPublic: !!row.is_public,
    createdAt: row.created_at || new Date().toISOString(),
    coverUrl: row.cover_url || '',
    linkIds: extras.linkIds || [],
    isPaid: !!row.is_paid,
    price: Number(row.price || 0),
    saleType: row.sale_type || 'lifetime',
    subscriptionDuration: row.subscription_duration || '1_month',
    tierPrices: safeJsonParse(row.tier_prices, {}),
    purchaseTypes: extras.purchaseTypes || {},
    purchaseExpiries: extras.purchaseExpiries || {},
    purchasedUserIds: extras.purchasedUserIds || [],
    demoLinkIds: safeJsonParse(row.demo_link_ids, []),
    demoLinkId: row.demo_link_id || '',
    demoLinkTitle: row.demo_link_title || '',
    demoLinkUrl: row.demo_link_url || '',
    savedByUsers: extras.savedByUsers || [],
    sortOrder: Number(row.sort_order || 0),
    parentAlbumId: row.parent_album_id || null,
    parentAlbumTitle: row.parent_album_title || null,
    subAlbumIds: safeJsonParse(row.sub_album_ids, []),
    videoCount: Number(row.video_count || 0),
    photoCount: Number(row.photo_count || 0),
    subAlbumCount: Number(row.sub_album_count || 0),
    thumbnailIsPortrait: !!row.thumbnail_is_portrait,
  };
}

async function enrichLinks(db, rows, currentUid = '') {
  if (!rows || rows.length === 0) return [];
  const ids = rows.map((r) => r.id);
  const placeholders = ids.map(() => '?').join(',');
  const bmResult = await db
    .prepare(`SELECT link_id, user_id FROM link_bookmarks WHERE link_id IN (${placeholders})`)
    .bind(...ids)
    .all();

  const bmMap = new Map();
  for (const bm of bmResult.results || []) {
    if (!bmMap.has(bm.link_id)) bmMap.set(bm.link_id, []);
    bmMap.get(bm.link_id).push(bm.user_id);
  }

  return rows.map((r) => formatLinkRow(r, bmMap.get(r.id) || []));
}

async function enrichAlbums(db, rows, currentUid = '') {
  if (!rows || rows.length === 0) return [];
  const ids = rows.map((r) => r.id);
  const placeholders = ids.map(() => '?').join(',');

  const [linksRes, purchasesRes, bookmarksRes] = await Promise.all([
    db
      .prepare(
        `SELECT album_id, link_id FROM album_links WHERE album_id IN (${placeholders}) ORDER BY sort_order ASC, created_at ASC`
      )
      .bind(...ids)
      .all(),
    db
      .prepare(
        `SELECT album_id, user_id, plan_key, expires_at FROM album_purchases WHERE album_id IN (${placeholders})`
      )
      .bind(...ids)
      .all(),
    db
      .prepare(
        `SELECT album_id, user_id FROM album_bookmarks WHERE album_id IN (${placeholders})`
      )
      .bind(...ids)
      .all(),
  ]);

  const linkMap = new Map();
  for (const row of linksRes.results || []) {
    if (!linkMap.has(row.album_id)) linkMap.set(row.album_id, []);
    linkMap.get(row.album_id).push(row.link_id);
  }

  const purchaseMap = new Map();
  for (const row of purchasesRes.results || []) {
    if (!purchaseMap.has(row.album_id)) {
      purchaseMap.set(row.album_id, {
        purchasedUserIds: [],
        purchaseTypes: {},
        purchaseExpiries: {},
      });
    }
    const entry = purchaseMap.get(row.album_id);
    entry.purchasedUserIds.push(row.user_id);
    entry.purchaseTypes[row.user_id] = row.plan_key || 'lifetime';
    if (row.expires_at) {
      entry.purchaseExpiries[row.user_id] = row.expires_at;
    }
  }

  const bmMap = new Map();
  for (const row of bookmarksRes.results || []) {
    if (!bmMap.has(row.album_id)) bmMap.set(row.album_id, []);
    bmMap.get(row.album_id).push(row.user_id);
  }

  return rows.map((row) => {
    const p = purchaseMap.get(row.id) || {};
    return formatAlbumRow(row, {
      linkIds: linkMap.get(row.id) || [],
      purchasedUserIds: p.purchasedUserIds || [],
      purchaseTypes: p.purchaseTypes || {},
      purchaseExpiries: p.purchaseExpiries || {},
      savedByUsers: bmMap.get(row.id) || [],
    });
  });
}

function getDurationDaysForPlan(planKey) {
  switch (planKey) {
    case '1_day':
      return 1;
    case '7_days':
      return 7;
    case '1_month':
      return 30;
    case '1_year':
      return 365;
    default:
      return null;
  }
}

function resolveAuthoritativePlanPrice(albumRow, requestedPlanKey) {
  const tierPrices = safeJsonParse(albumRow.tier_prices, {});
  if (requestedPlanKey && typeof tierPrices[requestedPlanKey] === 'number' && tierPrices[requestedPlanKey] > 0) {
    return { planKey: requestedPlanKey, price: Number(tierPrices[requestedPlanKey]) };
  }
  if (Object.keys(tierPrices).length > 0) {
    const firstKey = Object.keys(tierPrices).find((k) => Number(tierPrices[k]) > 0);
    if (firstKey) {
      return { planKey: firstKey, price: Number(tierPrices[firstKey]) };
    }
  }
  const fallbackKey =
    albumRow.sale_type === 'subscription'
      ? albumRow.subscription_duration || '1_month'
      : 'lifetime';
  return { planKey: requestedPlanKey || fallbackKey, price: Number(albumRow.price || 0) };
}

function applyCouponDiscount(originalPrice, couponRow) {
  const val = Number(couponRow.discount_value || 0);
  if (couponRow.discount_type === 'flat') {
    return Math.max(0, Number((originalPrice - val).toFixed(2)));
  }
  const discount = originalPrice * (val / 100);
  return Math.max(0, Number((originalPrice - discount).toFixed(2)));
}

async function ensureUserAndWallet(db, user) {
  const now = new Date().toISOString();
  await db.batch([
    db
      .prepare(
        `INSERT INTO users (uid, email, display_name, photo_url, role, is_guest, created_at, updated_at)
         VALUES (?, ?, ?, ?, ?, ?, ?, ?)
         ON CONFLICT(uid) DO UPDATE SET
           email = CASE WHEN excluded.email != '' THEN excluded.email ELSE users.email END,
           role = excluded.role,
           updated_at = excluded.updated_at`
      )
      .bind(
        user.uid,
        user.email || '',
        user.displayName || 'User',
        user.photoUrl || '',
        user.role || 'user',
        user.isGuest ? 1 : 0,
        now,
        now
      ),
    db
      .prepare(
        `INSERT OR IGNORE INTO wallets (user_id, user_email, balance, total_earnings, total_withdrawn, updated_at)
         VALUES (?, ?, 0.0, 0.0, 0.0, ?)`
      )
      .bind(user.uid, (user.email || '').toLowerCase(), now),
  ]);
}

async function getAppConfigMap(db) {
  const res = await db.prepare('SELECT key, value_json FROM app_config').all();
  const map = {};
  for (const row of res.results || []) {
    map[row.key] = safeJsonParse(row.value_json, {});
  }
  return map;
}

// ── Main /api/* Router ───────────────────────────────────────────────────────

export async function handleApiRequest(request, env) {
  const url = new URL(request.url);
  const path = url.pathname;
  const method = request.method.toUpperCase();

  if (!env.DB) {
    return errorResponse('D1 database binding (DB) is not configured', 500);
  }

  // ── 1. Auth Endpoints ──────────────────────────────────────────────────────
  if (path === '/api/auth/google' && method === 'POST') {
    let body = {};
    try {
      body = await request.json();
    } catch (_) {
      return errorResponse('Invalid JSON body', 400);
    }
    const idToken = (body.idToken || '').trim();
    if (!idToken) return errorResponse('Missing idToken', 400);
    if (!env.JWT_SECRET) return errorResponse('JWT_SECRET not configured', 500);

    // Verify Google ID token with Google tokeninfo endpoint
    const tokenRes = await fetch(
      `https://oauth2.googleapis.com/tokeninfo?id_token=${encodeURIComponent(idToken)}`
    );
    if (!tokenRes.ok) {
      return errorResponse('Invalid Google ID token', 401);
    }
    const tokenInfo = await tokenRes.json();

    if (
      env.GOOGLE_CLIENT_ID &&
      tokenInfo.aud !== env.GOOGLE_CLIENT_ID
    ) {
      return errorResponse('Google token audience mismatch', 401);
    }
    if (tokenInfo.email_verified !== 'true' && tokenInfo.email_verified !== true) {
      return errorResponse('Google email is not verified', 401);
    }

    const uid = tokenInfo.sub;
    const email = (tokenInfo.email || '').toLowerCase();
    const displayName = tokenInfo.name || email.split('@')[0] || 'User';
    const photoUrl = tokenInfo.picture || '';
    const role = isAdminEmail(email, env) ? 'admin' : 'user';
    const now = new Date().toISOString();

    await ensureUserAndWallet(env.DB, {
      uid,
      email,
      displayName,
      photoUrl,
      role,
      isGuest: false,
    });

    const dbUser = await env.DB.prepare('SELECT * FROM users WHERE uid = ?').bind(uid).first();
    const userObj = dbUser
      ? formatUserRow(dbUser)
      : { uid, email, displayName, photoUrl, role, isGuest: false, createdAt: now };

    const jwt = await signJwt(
      { uid: userObj.uid, email: userObj.email, role: userObj.role, isGuest: false },
      env.JWT_SECRET
    );
    return jsonResponse({ success: true, token: jwt, user: userObj });
  }

  if (path === '/api/auth/guest' && method === 'POST') {
    if (!env.JWT_SECRET) return errorResponse('JWT_SECRET not configured', 500);
    let body = {};
    try {
      body = await request.json();
    } catch (_) {}

    const rawGuestId = (body.guestId || '').trim().replace(/[^a-zA-Z0-9_-]/g, '');
    const uid = rawGuestId.startsWith('guest_') && rawGuestId.length >= 10
      ? rawGuestId
      : `guest_${crypto.randomUUID().replace(/-/g, '').slice(0, 16)}`;
    const displayName = (body.displayName || 'Guest User').trim().slice(0, 40) || 'Guest User';

    await ensureUserAndWallet(env.DB, {
      uid,
      email: 'guest@linkstream.app',
      displayName,
      photoUrl: '',
      role: 'user',
      isGuest: true,
    });

    const dbUser = await env.DB.prepare('SELECT * FROM users WHERE uid = ?').bind(uid).first();
    const userObj = formatUserRow(dbUser);
    const jwt = await signJwt(
      { uid: userObj.uid, email: userObj.email, role: 'user', isGuest: true },
      env.JWT_SECRET
    );
    return jsonResponse({ success: true, token: jwt, user: userObj });
  }

  if (path === '/api/auth/me' && method === 'GET') {
    const auth = await requireAuth(request, env);
    if (auth.error) return auth.error;
    return jsonResponse({ success: true, user: auth.user });
  }

  if (path === '/api/auth/me' && (method === 'PATCH' || method === 'PUT')) {
    const auth = await requireAuth(request, env);
    if (auth.error) return auth.error;
    const body = await request.json().catch(() => ({}));

    const updates = [];
    const params = [];

    if (typeof body.displayName === 'string' && body.displayName.trim()) {
      updates.push('display_name = ?');
      params.push(body.displayName.trim().slice(0, 80));
    }
    if (typeof body.photoUrl === 'string') {
      updates.push('photo_url = ?');
      params.push(body.photoUrl.trim());
    }
    if (Array.isArray(body.pinnedTvChannels)) {
      updates.push('pinned_tv_channels = ?');
      params.push(JSON.stringify(body.pinnedTvChannels.map(String)));
    }
    if (Array.isArray(body.pinnedHomeChannels)) {
      updates.push('pinned_home_channels = ?');
      params.push(JSON.stringify(body.pinnedHomeChannels.map(String)));
    }

    const now = new Date().toISOString();
    updates.push('updated_at = ?');
    params.push(now);
    params.push(auth.user.uid);

    const stmts = [
      env.DB.prepare(`UPDATE users SET ${updates.join(', ')} WHERE uid = ?`).bind(...params),
    ];

    if (typeof body.displayName === 'string' && body.displayName.trim()) {
      const newName = body.displayName.trim().slice(0, 80);
      stmts.push(
        env.DB.prepare('UPDATE links SET user_name = ?, updated_at = ? WHERE user_id = ?').bind(
          newName,
          now,
          auth.user.uid
        ),
        env.DB.prepare('UPDATE albums SET user_name = ?, updated_at = ? WHERE user_id = ?').bind(
          newName,
          now,
          auth.user.uid
        )
      );
    }
    if (typeof body.photoUrl === 'string' && body.photoUrl.trim()) {
      const newAvatar = body.photoUrl.trim();
      stmts.push(
        env.DB.prepare('UPDATE links SET user_avatar = ?, updated_at = ? WHERE user_id = ?').bind(
          newAvatar,
          now,
          auth.user.uid
        ),
        env.DB.prepare('UPDATE albums SET user_avatar = ?, updated_at = ? WHERE user_id = ?').bind(
          newAvatar,
          now,
          auth.user.uid
        )
      );
    }

    await env.DB.batch(stmts);
    const fresh = await env.DB.prepare('SELECT * FROM users WHERE uid = ?')
      .bind(auth.user.uid)
      .first();
    return jsonResponse({ success: true, user: formatUserRow(fresh) });
  }

  // ── 2. R2 Authenticated Image/Thumbnail Upload ─────────────────────────────
  if (path === '/api/r2/upload' && method === 'POST') {
    const auth = await requireAuth(request, env);
    if (auth.error) return auth.error;

    const bucket = env.MY_LECTURE_BUCKET || env.R2_BUCKET || env.LINK_SAVER_BUCKET;
    if (!bucket) return errorResponse('R2 Bucket binding missing', 500);

    const folderParam = (url.searchParams.get('folder') || 'uploads').replace(/[^a-zA-Z0-9_-]/g, '');
    const fileNameParam = (url.searchParams.get('fileName') || `img_${Date.now()}.jpg`).replace(
      /[^a-zA-Z0-9._-]/g,
      '_'
    );
    const contentType = request.headers.get('Content-Type') || 'image/jpeg';

    const allowedPrefixes = ['image/', 'video/', 'application/octet-stream'];
    if (!allowedPrefixes.some((p) => contentType.toLowerCase().startsWith(p))) {
      return errorResponse('Unsupported content type', 415);
    }

    const bytes = await request.arrayBuffer();
    if (!bytes || bytes.byteLength === 0) {
      return errorResponse('Empty file payload', 400);
    }
    if (bytes.byteLength > 20 * 1024 * 1024) {
      return errorResponse('File exceeds 20 MB limit', 413);
    }

    const objectKey = sanitizeR2Key(
      `${folderParam || 'uploads'}/${auth.user.uid}_${Date.now()}_${fileNameParam}`
    );
    if (!objectKey) return errorResponse('Invalid object key', 400);

    await bucket.put(objectKey, bytes, {
      httpMetadata: { contentType },
    });

    const r2PublicDomain = (env.R2_PUBLIC_DOMAIN || env.R2_CUSTOM_DOMAIN || '')
      .trim()
      .replace(/\/$/, '');
    const publicUrl = r2PublicDomain
      ? `${r2PublicDomain}/${objectKey}`
      : `${url.origin}/r2-stream?key=${encodeURIComponent(objectKey)}`;

    return jsonResponse({
      success: true,
      key: objectKey,
      url: publicUrl,
    });
  }

  // ── 3. Links CRUD & Bookmarks ──────────────────────────────────────────────
  if (path === '/api/links' && method === 'GET') {
    const viewer = await authenticateRequest(request, env);
    const scope = url.searchParams.get('scope') || 'public';
    const limit = Math.min(200, Math.max(1, parseInt(url.searchParams.get('limit') || '50', 10)));
    const offset = Math.max(0, parseInt(url.searchParams.get('offset') || '0', 10));
    const lookupUrl = (url.searchParams.get('url') || '').trim();
    const albumId = (url.searchParams.get('albumId') || '').trim();
    const targetUserId = (url.searchParams.get('userId') || '').trim();

    let rows = [];
    if (lookupUrl) {
      const res = await env.DB.prepare(
        `SELECT * FROM links WHERE (original_url = ? OR extracted_mp4_url = ?)
         AND (is_public = 1 OR user_id = ?)
         ORDER BY created_at DESC LIMIT 10`
      )
        .bind(lookupUrl, lookupUrl, viewer?.uid || '')
        .all();
      rows = res.results || [];
    } else if (scope === 'uploaded') {
      if (!viewer) return errorResponse('Authentication required', 401);
      const uidToQuery =
        viewer.role === 'admin' && targetUserId ? targetUserId : viewer.uid;
      const res = await env.DB.prepare(
        'SELECT * FROM links WHERE user_id = ? ORDER BY created_at DESC LIMIT ? OFFSET ?'
      )
        .bind(uidToQuery, limit, offset)
        .all();
      rows = res.results || [];
    } else if (scope === 'saved') {
      if (!viewer) return errorResponse('Authentication required', 401);
      const res = await env.DB.prepare(
        `SELECT l.* FROM links l
         INNER JOIN link_bookmarks lb ON lb.link_id = l.id
         WHERE lb.user_id = ?
         ORDER BY lb.created_at DESC LIMIT ? OFFSET ?`
      )
        .bind(viewer.uid, limit, offset)
        .all();
      rows = res.results || [];
    } else if (scope === 'album' && albumId) {
      const res = await env.DB.prepare(
        `SELECT * FROM links
         WHERE album_id = ? OR id IN (SELECT link_id FROM album_links WHERE album_id = ?)
         ORDER BY created_at DESC LIMIT ? OFFSET ?`
      )
        .bind(albumId, albumId, limit, offset)
        .all();
      rows = res.results || [];
    } else if (scope === 'user_public' && targetUserId) {
      const res = await env.DB.prepare(
        'SELECT * FROM links WHERE user_id = ? AND is_public = 1 ORDER BY created_at DESC LIMIT ? OFFSET ?'
      )
        .bind(targetUserId, limit, offset)
        .all();
      rows = res.results || [];
    } else {
      const res = await env.DB.prepare(
        'SELECT * FROM links WHERE is_public = 1 ORDER BY created_at DESC LIMIT ? OFFSET ?'
      )
        .bind(limit, offset)
        .all();
      rows = res.results || [];
    }

    const links = await enrichLinks(env.DB, rows, viewer?.uid || '');
    return jsonResponse({ success: true, links });
  }

  if (path === '/api/links' && method === 'POST') {
    const auth = await requireAuth(request, env);
    if (auth.error) return auth.error;
    const body = await request.json().catch(() => null);
    if (!body || !body.originalUrl) {
      return errorResponse('originalUrl is required', 400);
    }

    const now = new Date().toISOString();
    const id = (body.id || crypto.randomUUID()).toString();

    // Prevent overwriting another user's link ID
    const existing = await env.DB.prepare('SELECT user_id FROM links WHERE id = ?')
      .bind(id)
      .first();
    if (existing && existing.user_id !== auth.user.uid && auth.user.role !== 'admin') {
      return errorResponse('Forbidden: you do not own this link', 403);
    }

    const ownerUid = existing ? existing.user_id : auth.user.uid;
    const createdAt = body.createdAt || now;

    await env.DB.prepare(
      `INSERT INTO links (
        id, user_id, user_name, user_avatar, title, description, original_url,
        extracted_mp4_url, thumbnail_url, category, is_public, views, likes,
        is_portrait, is_image, album_id, album_name, has_custom_thumbnail,
        has_custom_title, extracted_at, is_processing, processing_status,
        duration, video_upload_date, created_at, updated_at
      ) VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?)
      ON CONFLICT(id) DO UPDATE SET
        user_name = excluded.user_name,
        user_avatar = excluded.user_avatar,
        title = excluded.title,
        description = excluded.description,
        original_url = excluded.original_url,
        extracted_mp4_url = excluded.extracted_mp4_url,
        thumbnail_url = excluded.thumbnail_url,
        category = excluded.category,
        is_public = excluded.is_public,
        is_portrait = excluded.is_portrait,
        is_image = excluded.is_image,
        album_id = excluded.album_id,
        album_name = excluded.album_name,
        has_custom_thumbnail = excluded.has_custom_thumbnail,
        has_custom_title = excluded.has_custom_title,
        extracted_at = excluded.extracted_at,
        is_processing = excluded.is_processing,
        processing_status = excluded.processing_status,
        duration = excluded.duration,
        video_upload_date = excluded.video_upload_date,
        updated_at = excluded.updated_at`
    )
      .bind(
        id,
        ownerUid,
        body.userName || auth.user.displayName || 'User',
        body.userAvatar || auth.user.photoUrl || '',
        body.title || 'Untitled Link',
        body.description || '',
        body.originalUrl,
        body.extractedMp4Url || null,
        body.thumbnailUrl || '',
        body.category || 'Other',
        body.isPublic === false ? 0 : 1,
        Number(body.views || 0),
        Number(body.likes || 0),
        body.isPortrait ? 1 : 0,
        body.isImage ? 1 : 0,
        body.albumId || null,
        body.albumName || null,
        body.hasCustomThumbnail ? 1 : 0,
        body.hasCustomTitle ? 1 : 0,
        body.extractedAt || null,
        body.isProcessing ? 1 : 0,
        body.processingStatus || null,
        body.duration || null,
        body.videoUploadDate || null,
        createdAt,
        now
      )
      .run();

    if (body.albumId) {
      await env.DB.prepare(
        'INSERT OR IGNORE INTO album_links (album_id, link_id, sort_order, created_at) VALUES (?, ?, 0, ?)'
      )
        .bind(body.albumId, id, now)
        .run();
    }

    const saved = await env.DB.prepare('SELECT * FROM links WHERE id = ?').bind(id).first();
    const [enriched] = await enrichLinks(env.DB, [saved], auth.user.uid);
    return jsonResponse({ success: true, link: enriched }, existing ? 200 : 201);
  }

  const linkMatch = path.match(/^\/api\/links\/([^/]+)$/);
  if (linkMatch && (method === 'PUT' || method === 'PATCH')) {
    const auth = await requireAuth(request, env);
    if (auth.error) return auth.error;
    const linkId = decodeURIComponent(linkMatch[1]);
    const existing = await env.DB.prepare('SELECT * FROM links WHERE id = ?')
      .bind(linkId)
      .first();
    if (!existing) return errorResponse('Link not found', 404);
    if (existing.user_id !== auth.user.uid && auth.user.role !== 'admin') {
      return errorResponse('Forbidden: only the owner or admin can update this link', 403);
    }

    const body = await request.json().catch(() => ({}));
    const now = new Date().toISOString();

    await env.DB.prepare(
      `UPDATE links SET
        user_name = ?, user_avatar = ?, title = ?, description = ?, original_url = ?,
        extracted_mp4_url = ?, thumbnail_url = ?, category = ?, is_public = ?,
        is_portrait = ?, is_image = ?, album_id = ?, album_name = ?,
        has_custom_thumbnail = ?, has_custom_title = ?, extracted_at = ?,
        is_processing = ?, processing_status = ?, duration = ?, video_upload_date = ?,
        updated_at = ?
      WHERE id = ?`
    )
      .bind(
        body.userName ?? existing.user_name,
        body.userAvatar ?? existing.user_avatar,
        body.title ?? existing.title,
        body.description ?? existing.description,
        body.originalUrl ?? existing.original_url,
        body.extractedMp4Url !== undefined ? body.extractedMp4Url : existing.extracted_mp4_url,
        body.thumbnailUrl ?? existing.thumbnail_url,
        body.category ?? existing.category,
        body.isPublic !== undefined ? (body.isPublic ? 1 : 0) : existing.is_public,
        body.isPortrait !== undefined ? (body.isPortrait ? 1 : 0) : existing.is_portrait,
        body.isImage !== undefined ? (body.isImage ? 1 : 0) : existing.is_image,
        body.albumId !== undefined ? body.albumId : existing.album_id,
        body.albumName !== undefined ? body.albumName : existing.album_name,
        body.hasCustomThumbnail !== undefined
          ? body.hasCustomThumbnail
            ? 1
            : 0
          : existing.has_custom_thumbnail,
        body.hasCustomTitle !== undefined
          ? body.hasCustomTitle
            ? 1
            : 0
          : existing.has_custom_title,
        body.extractedAt !== undefined ? body.extractedAt : existing.extracted_at,
        body.isProcessing !== undefined
          ? body.isProcessing
            ? 1
            : 0
          : existing.is_processing,
        body.processingStatus !== undefined
          ? body.processingStatus
          : existing.processing_status,
        body.duration !== undefined ? body.duration : existing.duration,
        body.videoUploadDate !== undefined
          ? body.videoUploadDate
          : existing.video_upload_date,
        now,
        linkId
      )
      .run();

    const updated = await env.DB.prepare('SELECT * FROM links WHERE id = ?').bind(linkId).first();
    const [enriched] = await enrichLinks(env.DB, [updated], auth.user.uid);
    return jsonResponse({ success: true, link: enriched });
  }

  if (linkMatch && method === 'DELETE') {
    const auth = await requireAuth(request, env);
    if (auth.error) return auth.error;
    const linkId = decodeURIComponent(linkMatch[1]);
    const existing = await env.DB.prepare('SELECT user_id FROM links WHERE id = ?')
      .bind(linkId)
      .first();
    if (!existing) return errorResponse('Link not found', 404);
    if (existing.user_id !== auth.user.uid && auth.user.role !== 'admin') {
      return errorResponse('Forbidden: only the owner or admin can delete this link', 403);
    }
    await env.DB.prepare('DELETE FROM links WHERE id = ?').bind(linkId).run();
    return jsonResponse({ success: true });
  }

  const linkBookmarkMatch = path.match(/^\/api\/links\/([^/]+)\/bookmark$/);
  if (linkBookmarkMatch && method === 'POST') {
    const auth = await requireAuth(request, env);
    if (auth.error) return auth.error;
    const linkId = decodeURIComponent(linkBookmarkMatch[1]);
    const existing = await env.DB.prepare(
      'SELECT 1 FROM link_bookmarks WHERE link_id = ? AND user_id = ?'
    )
      .bind(linkId, auth.user.uid)
      .first();

    if (existing) {
      await env.DB.prepare(
        'DELETE FROM link_bookmarks WHERE link_id = ? AND user_id = ?'
      )
        .bind(linkId, auth.user.uid)
        .run();
      return jsonResponse({ success: true, saved: false });
    } else {
      await env.DB.prepare(
        'INSERT OR IGNORE INTO link_bookmarks (link_id, user_id, created_at) VALUES (?, ?, ?)'
      )
        .bind(linkId, auth.user.uid, new Date().toISOString())
        .run();
      return jsonResponse({ success: true, saved: true });
    }
  }

  // ── 4. Albums CRUD, Links, Purchases & Bookmarks ───────────────────────────
  if (path === '/api/albums' && method === 'GET') {
    const viewer = await authenticateRequest(request, env);
    const scope = url.searchParams.get('scope') || 'public';
    const parentAlbumId = (url.searchParams.get('parentAlbumId') || '').trim();
    const targetUserId = (url.searchParams.get('userId') || '').trim();
    const limit = Math.min(200, Math.max(1, parseInt(url.searchParams.get('limit') || '100', 10)));
    const offset = Math.max(0, parseInt(url.searchParams.get('offset') || '0', 10));

    let rows = [];
    if (scope === 'mine') {
      if (!viewer) return errorResponse('Authentication required', 401);
      const res = await env.DB.prepare(
        'SELECT * FROM albums WHERE user_id = ? ORDER BY sort_order ASC, created_at DESC LIMIT ? OFFSET ?'
      )
        .bind(viewer.uid, limit, offset)
        .all();
      rows = res.results || [];
    } else if (scope === 'purchased') {
      if (!viewer) return errorResponse('Authentication required', 401);
      const res = await env.DB.prepare(
        `SELECT a.* FROM albums a
         INNER JOIN album_purchases ap ON ap.album_id = a.id
         WHERE ap.user_id = ?
         ORDER BY a.sort_order ASC, a.created_at DESC LIMIT ? OFFSET ?`
      )
        .bind(viewer.uid, limit, offset)
        .all();
      rows = res.results || [];
    } else if (scope === 'sub' && parentAlbumId) {
      const res = await env.DB.prepare(
        `SELECT * FROM albums
         WHERE parent_album_id = ? AND (is_public = 1 OR is_paid = 1 OR user_id = ?)
         ORDER BY sort_order ASC, created_at DESC`
      )
        .bind(parentAlbumId, viewer?.uid || '')
        .all();
      rows = res.results || [];
    } else if (scope === 'user_public' && targetUserId) {
      const res = await env.DB.prepare(
        'SELECT * FROM albums WHERE user_id = ? AND (is_public = 1 OR is_paid = 1) ORDER BY sort_order ASC, created_at DESC LIMIT ? OFFSET ?'
      )
        .bind(targetUserId, limit, offset)
        .all();
      rows = res.results || [];
    } else {
      const res = await env.DB.prepare(
        'SELECT * FROM albums WHERE is_public = 1 OR is_paid = 1 ORDER BY sort_order ASC, created_at DESC LIMIT ? OFFSET ?'
      )
        .bind(limit, offset)
        .all();
      rows = res.results || [];
    }

    const albums = await enrichAlbums(env.DB, rows, viewer?.uid || '');
    return jsonResponse({ success: true, albums });
  }

  if (path === '/api/albums' && method === 'POST') {
    const auth = await requireAuth(request, env);
    if (auth.error) return auth.error;
    const body = await request.json().catch(() => null);
    if (!body || !body.title) {
      return errorResponse('Album title is required', 400);
    }

    const id = (body.id || Date.now().toString()).toString();
    const now = new Date().toISOString();
    const createdAt = body.createdAt || now;

    await env.DB.prepare(
      `INSERT INTO albums (
        id, user_id, user_name, user_avatar, title, description, is_public,
        cover_url, is_paid, price, sale_type, subscription_duration, tier_prices,
        demo_link_ids, demo_link_id, demo_link_title, demo_link_url, sort_order,
        parent_album_id, parent_album_title, sub_album_ids, video_count, photo_count,
        sub_album_count, thumbnail_is_portrait, created_at, updated_at
      ) VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?)`
    )
      .bind(
        id,
        auth.user.uid,
        body.userName || auth.user.displayName || 'User',
        body.userAvatar || auth.user.photoUrl || '',
        body.title,
        body.description || '',
        body.isPublic ? 1 : 0,
        body.coverUrl || '',
        body.isPaid ? 1 : 0,
        Number(body.price || 0),
        body.saleType || 'lifetime',
        body.subscriptionDuration || '1_month',
        JSON.stringify(body.tierPrices || {}),
        JSON.stringify(body.demoLinkIds || []),
        body.demoLinkId || '',
        body.demoLinkTitle || '',
        body.demoLinkUrl || '',
        Number(body.sortOrder || 0),
        body.parentAlbumId || null,
        body.parentAlbumTitle || null,
        JSON.stringify(body.subAlbumIds || []),
        Number(body.videoCount || 0),
        Number(body.photoCount || 0),
        Number(body.subAlbumCount || 0),
        body.thumbnailIsPortrait ? 1 : 0,
        createdAt,
        now
      )
      .run();

    const row = await env.DB.prepare('SELECT * FROM albums WHERE id = ?').bind(id).first();
    const [enriched] = await enrichAlbums(env.DB, [row], auth.user.uid);
    return jsonResponse({ success: true, album: enriched }, 201);
  }

  if (path === '/api/albums/reorder' && method === 'POST') {
    const auth = await requireAuth(request, env);
    if (auth.error) return auth.error;
    const body = await request.json().catch(() => ({}));
    const items = Array.isArray(body.order) ? body.order : [];
    const now = new Date().toISOString();

    const stmts = [];
    for (const item of items) {
      if (!item || !item.id) continue;
      if (auth.user.role === 'admin') {
        stmts.push(
          env.DB.prepare('UPDATE albums SET sort_order = ?, updated_at = ? WHERE id = ?').bind(
            Number(item.sortOrder || 0),
            now,
            String(item.id)
          )
        );
      } else {
        stmts.push(
          env.DB.prepare(
            'UPDATE albums SET sort_order = ?, updated_at = ? WHERE id = ? AND user_id = ?'
          ).bind(Number(item.sortOrder || 0), now, String(item.id), auth.user.uid)
        );
      }
    }
    if (stmts.length > 0) await env.DB.batch(stmts);
    return jsonResponse({ success: true });
  }

  const albumLinksMatch = path.match(/^\/api\/albums\/([^/]+)\/links$/);
  if (albumLinksMatch && method === 'GET') {
    const viewer = await authenticateRequest(request, env);
    const albumId = decodeURIComponent(albumLinksMatch[1]);
    const recursive = url.searchParams.get('recursive') !== '0';

    const rootAlbum = await env.DB.prepare('SELECT * FROM albums WHERE id = ?')
      .bind(albumId)
      .first();
    if (!rootAlbum) return errorResponse('Album not found', 404);

    // Gather descendant albums via BFS
    const albumIds = [rootAlbum.id];
    const visited = new Set([rootAlbum.id]);
    const subAlbums = [];

    if (recursive) {
      const queue = [rootAlbum];
      while (queue.length > 0 && albumIds.length < 100) {
        const curr = queue.shift();
        const childSubsRes = await env.DB.prepare(
          'SELECT * FROM albums WHERE parent_album_id = ? ORDER BY sort_order ASC, created_at DESC'
        )
          .bind(curr.id)
          .all();
        const directSubIds = safeJsonParse(curr.sub_album_ids, []);
        const children = [...(childSubsRes.results || [])];

        for (const subId of directSubIds) {
          if (!visited.has(subId) && !children.some((c) => c.id === subId)) {
            const subRow = await env.DB.prepare('SELECT * FROM albums WHERE id = ?')
              .bind(subId)
              .first();
            if (subRow) children.push(subRow);
          }
        }

        for (const child of children) {
          if (!visited.has(child.id)) {
            visited.add(child.id);
            albumIds.push(child.id);
            subAlbums.push(child);
            queue.push(child);
          }
        }
      }
    }

    const placeholders = albumIds.map(() => '?').join(',');
    const linksRes = await env.DB.prepare(
      `SELECT DISTINCT l.* FROM links l
       LEFT JOIN album_links al ON al.link_id = l.id
       WHERE l.album_id IN (${placeholders}) OR al.album_id IN (${placeholders})
       ORDER BY l.created_at DESC`
    )
      .bind(...albumIds, ...albumIds)
      .all();

    const enrichedLinks = await enrichLinks(env.DB, linksRes.results || [], viewer?.uid || '');
    const enrichedSubs = await enrichAlbums(env.DB, subAlbums, viewer?.uid || '');
    return jsonResponse({ success: true, links: enrichedLinks, subAlbums: enrichedSubs });
  }

  if (albumLinksMatch && method === 'POST') {
    const auth = await requireAuth(request, env);
    if (auth.error) return auth.error;
    const albumId = decodeURIComponent(albumLinksMatch[1]);
    const existing = await env.DB.prepare('SELECT * FROM albums WHERE id = ?')
      .bind(albumId)
      .first();
    if (!existing) return errorResponse('Album not found', 404);
    if (existing.user_id !== auth.user.uid && auth.user.role !== 'admin') {
      return errorResponse('Forbidden', 403);
    }

    const body = await request.json().catch(() => ({}));
    const linkId = (body.linkId || '').toString();
    const action = body.action === 'remove' ? 'remove' : 'add';
    if (!linkId) return errorResponse('linkId is required', 400);
    const now = new Date().toISOString();

    if (action === 'remove') {
      await env.DB.batch([
        env.DB.prepare('DELETE FROM album_links WHERE album_id = ? AND link_id = ?').bind(
          albumId,
          linkId
        ),
        env.DB.prepare(
          'UPDATE links SET album_id = NULL, album_name = NULL, updated_at = ? WHERE id = ? AND album_id = ?'
        ).bind(now, linkId, albumId),
      ]);
    } else {
      await env.DB.batch([
        env.DB.prepare(
          'INSERT OR IGNORE INTO album_links (album_id, link_id, sort_order, created_at) VALUES (?, ?, 0, ?)'
        ).bind(albumId, linkId, now),
        env.DB.prepare(
          'UPDATE links SET album_id = ?, album_name = ?, updated_at = ? WHERE id = ?'
        ).bind(albumId, existing.title, now, linkId),
      ]);
    }
    return jsonResponse({ success: true });
  }

  const albumCountsMatch = path.match(/^\/api\/albums\/([^/]+)\/counts$/);
  if (albumCountsMatch && method === 'POST') {
    const auth = await requireAuth(request, env);
    if (auth.error) return auth.error;
    const startId = decodeURIComponent(albumCountsMatch[1]);
    const body = await request.json().catch(() => ({}));
    const deltaVideos = parseInt(body.deltaVideos || '0', 10);
    const deltaPhotos = parseInt(body.deltaPhotos || '0', 10);
    const deltaSubAlbums = parseInt(body.deltaSubAlbums || '0', 10);
    const includeStartSub = body.includeStartSubAlbumDelta !== false;

    const visited = new Set();
    let currId = startId;
    const now = new Date().toISOString();

    while (currId && !visited.has(currId)) {
      visited.add(currId);
      const row = await env.DB.prepare('SELECT user_id, parent_album_id FROM albums WHERE id = ?')
        .bind(currId)
        .first();
      if (!row) break;
      if (row.user_id !== auth.user.uid && auth.user.role !== 'admin') {
        return errorResponse('Forbidden', 403);
      }
      const subDelta = currId === startId ? (includeStartSub ? deltaSubAlbums : 0) : deltaSubAlbums;
      await env.DB.prepare(
        `UPDATE albums SET
          video_count = MAX(0, video_count + ?),
          photo_count = MAX(0, photo_count + ?),
          sub_album_count = MAX(0, sub_album_count + ?),
          updated_at = ?
         WHERE id = ?`
      )
        .bind(deltaVideos, deltaPhotos, subDelta, now, currId)
        .run();
      currId = row.parent_album_id;
    }
    return jsonResponse({ success: true });
  }

  const albumBookmarkMatch = path.match(/^\/api\/albums\/([^/]+)\/bookmark$/);
  if (albumBookmarkMatch && method === 'POST') {
    const auth = await requireAuth(request, env);
    if (auth.error) return auth.error;
    const albumId = decodeURIComponent(albumBookmarkMatch[1]);
    const existing = await env.DB.prepare(
      'SELECT 1 FROM album_bookmarks WHERE album_id = ? AND user_id = ?'
    )
      .bind(albumId, auth.user.uid)
      .first();

    if (existing) {
      await env.DB.prepare(
        'DELETE FROM album_bookmarks WHERE album_id = ? AND user_id = ?'
      )
        .bind(albumId, auth.user.uid)
        .run();
      return jsonResponse({ success: true, saved: false });
    } else {
      await env.DB.prepare(
        'INSERT OR IGNORE INTO album_bookmarks (album_id, user_id, created_at) VALUES (?, ?, ?)'
      )
        .bind(albumId, auth.user.uid, new Date().toISOString())
        .run();
      return jsonResponse({ success: true, saved: true });
    }
  }

  const albumPurchaseMatch = path.match(/^\/api\/albums\/([^/]+)\/purchase$/);
  if (albumPurchaseMatch && method === 'POST') {
    const auth = await requireAuth(request, env);
    if (auth.error) return auth.error;
    const albumId = decodeURIComponent(albumPurchaseMatch[1]);
    const body = await request.json().catch(() => ({}));
    const paymentMethod = body.paymentMethod === 'razorpay' ? 'razorpay' : 'wallet';
    const requestedPlanKey = body.planKey ? String(body.planKey) : '';
    const couponCode = body.couponCode ? String(body.couponCode).trim().toUpperCase() : '';

    const albumRow = await env.DB.prepare('SELECT * FROM albums WHERE id = ?')
      .bind(albumId)
      .first();
    if (!albumRow) return errorResponse('Album not found', 404);
    if (!albumRow.is_paid) return errorResponse('This album is free', 400);

    const { planKey, price: basePrice } = resolveAuthoritativePlanPrice(
      albumRow,
      requestedPlanKey
    );
    let finalPrice = basePrice;
    let validCoupon = null;

    if (couponCode) {
      const couponRow = await env.DB.prepare('SELECT * FROM coupons WHERE code = ?')
        .bind(couponCode)
        .first();
      if (!couponRow || !couponRow.is_active) {
        return errorResponse('Invalid or inactive coupon code', 400);
      }
      if (couponRow.used_count >= couponRow.max_uses) {
        return errorResponse('Coupon usage limit reached', 400);
      }
      if (couponRow.expiry_date && new Date() > new Date(couponRow.expiry_date)) {
        return errorResponse('Coupon has expired', 400);
      }
      if (!couponRow.is_admin_global && couponRow.created_by_user_id !== albumRow.user_id) {
        return errorResponse('Coupon is not valid for this creator album', 400);
      }
      validCoupon = couponRow;
      finalPrice = applyCouponDiscount(basePrice, couponRow);
    }

    const now = new Date().toISOString();
    const durationDays = getDurationDaysForPlan(planKey);
    const expiresAt =
      durationDays && planKey !== 'lifetime'
        ? new Date(Date.now() + durationDays * 86400000).toISOString()
        : null;

    let paymentRef = null;
    if (paymentMethod === 'razorpay' && finalPrice > 0) {
      const orderId = (body.orderId || '').trim();
      const paymentId = (body.paymentId || '').trim();
      const signature = (body.signature || '').trim();
      if (!orderId || !paymentId || !signature) {
        return errorResponse('Missing Razorpay orderId, paymentId, or signature', 400);
      }
      if (!env.RAZORPAY_KEY_SECRET) {
        return errorResponse('RAZORPAY_KEY_SECRET is not configured on Worker', 500);
      }
      const expectedSig = await computeHmacSha256Hex(
        `${orderId}|${paymentId}`,
        env.RAZORPAY_KEY_SECRET
      );
      if (!timingSafeEqualHex(expectedSig, signature)) {
        return errorResponse('Invalid Razorpay payment signature', 403);
      }
      paymentRef = paymentId;
    }

    await ensureUserAndWallet(env.DB, auth.user);
    if (albumRow.user_id && albumRow.user_id !== auth.user.uid) {
      await env.DB.prepare(
        `INSERT OR IGNORE INTO wallets (user_id, user_email, balance, total_earnings, total_withdrawn, updated_at)
         VALUES (?, '', 0.0, 0.0, 0.0, ?)`
      )
        .bind(albumRow.user_id, now)
        .run();
    }

    if (paymentMethod === 'wallet' && finalPrice > 0) {
      // Pre-check balance before atomic batch
      const wallet = await env.DB.prepare('SELECT balance FROM wallets WHERE user_id = ?')
        .bind(auth.user.uid)
        .first();
      if (!wallet || Number(wallet.balance) < finalPrice) {
        return errorResponse('Insufficient wallet balance', 402);
      }
    }

    const stmts = [];
    if (paymentMethod === 'wallet' && finalPrice > 0) {
      // Conditional atomic deduction (CHECK balance >= 0 enforces invariant at SQLite level too)
      stmts.push(
        env.DB.prepare(
          'UPDATE wallets SET balance = balance - ?, updated_at = ? WHERE user_id = ? AND balance >= ?'
        ).bind(finalPrice, now, auth.user.uid, finalPrice)
      );
    }

    if (finalPrice > 0) {
      const buyerTxId = `${Date.now()}_${crypto.randomUUID().slice(0, 8)}`;
      stmts.push(
        env.DB.prepare(
          `INSERT INTO wallet_transactions (id, user_id, amount, type, title, description, status, payment_ref, created_at)
           VALUES (?, ?, ?, 'purchase', ?, ?, 'success', ?, ?)`
        ).bind(
          buyerTxId,
          auth.user.uid,
          -finalPrice,
          `Purchased Album '${albumRow.title}'${paymentMethod === 'razorpay' ? ' (Razorpay)' : ''}`,
          `Paid ₹${finalPrice.toFixed(2)} via ${paymentMethod}`,
          paymentRef,
          now
        )
      );

      if (albumRow.user_id && albumRow.user_id !== auth.user.uid) {
        const creatorShare = Number((finalPrice * 0.85).toFixed(2));
        const platformFee = Number((finalPrice * 0.15).toFixed(2));
        const saleTxId = `${Date.now()}_sale_${crypto.randomUUID().slice(0, 8)}`;

        stmts.push(
          env.DB.prepare(
            'UPDATE wallets SET balance = balance + ?, total_earnings = total_earnings + ?, updated_at = ? WHERE user_id = ?'
          ).bind(creatorShare, creatorShare, now, albumRow.user_id),
          env.DB.prepare(
            `INSERT INTO wallet_transactions (id, user_id, amount, type, title, description, status, payment_ref, created_at)
             VALUES (?, ?, ?, 'sale_earning', ?, ?, 'success', NULL, ?)`
          ).bind(
            saleTxId,
            albumRow.user_id,
            creatorShare,
            `Album Sale Earning: '${albumRow.title}'`,
            `${auth.user.displayName} purchased your album for ₹${finalPrice.toFixed(2)}. (85% Credited: ₹${creatorShare.toFixed(2)}, 15% Fee: ₹${platformFee.toFixed(2)})`,
            now
          )
        );
      }
    }

    if (validCoupon) {
      stmts.push(
        env.DB.prepare('UPDATE coupons SET used_count = used_count + 1 WHERE code = ?').bind(
          validCoupon.code
        )
      );
    }

    stmts.push(
      env.DB.prepare(
        `INSERT INTO album_purchases (album_id, user_id, plan_key, expires_at, amount_paid, payment_method, payment_ref, purchased_at)
         VALUES (?, ?, ?, ?, ?, ?, ?, ?)
         ON CONFLICT(album_id, user_id) DO UPDATE SET
           plan_key = excluded.plan_key,
           expires_at = excluded.expires_at,
           amount_paid = excluded.amount_paid,
           payment_method = excluded.payment_method,
           payment_ref = excluded.payment_ref,
           purchased_at = excluded.purchased_at`
      ).bind(
        albumId,
        auth.user.uid,
        planKey,
        expiresAt,
        finalPrice,
        paymentMethod,
        paymentRef,
        now
      )
    );

    try {
      const results = await env.DB.batch(stmts);
      if (paymentMethod === 'wallet' && finalPrice > 0) {
        const deductChanges = results[0]?.meta?.changes ?? 0;
        if (deductChanges === 0) {
          return errorResponse('Insufficient wallet balance', 402);
        }
      }
    } catch (err) {
      if (String(err.message || '').includes('UNIQUE')) {
        return errorResponse('Duplicate payment reference detected', 409);
      }
      if (String(err.message || '').includes('CHECK')) {
        return errorResponse('Insufficient wallet balance', 402);
      }
      return errorResponse(`Purchase failed: ${err.message}`, 500);
    }

    const updatedAlbum = await env.DB.prepare('SELECT * FROM albums WHERE id = ?')
      .bind(albumId)
      .first();
    const [enriched] = await enrichAlbums(env.DB, [updatedAlbum], auth.user.uid);
    return jsonResponse({ success: true, album: enriched, finalPrice });
  }

  const albumMatch = path.match(/^\/api\/albums\/([^/]+)$/);
  if (albumMatch && method === 'GET') {
    const viewer = await authenticateRequest(request, env);
    const albumId = decodeURIComponent(albumMatch[1]);
    const row = await env.DB.prepare('SELECT * FROM albums WHERE id = ?').bind(albumId).first();
    if (!row) return errorResponse('Album not found', 404);
    const [enriched] = await enrichAlbums(env.DB, [row], viewer?.uid || '');
    return jsonResponse({ success: true, album: enriched });
  }

  if (albumMatch && (method === 'PUT' || method === 'PATCH')) {
    const auth = await requireAuth(request, env);
    if (auth.error) return auth.error;
    const albumId = decodeURIComponent(albumMatch[1]);
    const existing = await env.DB.prepare('SELECT * FROM albums WHERE id = ?')
      .bind(albumId)
      .first();
    if (!existing) return errorResponse('Album not found', 404);
    if (existing.user_id !== auth.user.uid && auth.user.role !== 'admin') {
      return errorResponse('Forbidden: only the owner or admin can modify this album', 403);
    }

    const body = await request.json().catch(() => ({}));
    const now = new Date().toISOString();

    await env.DB.prepare(
      `UPDATE albums SET
        title = ?, description = ?, is_public = ?, cover_url = ?,
        is_paid = ?, price = ?, sale_type = ?, subscription_duration = ?,
        tier_prices = ?, demo_link_ids = ?, demo_link_id = ?, demo_link_title = ?,
        demo_link_url = ?, sort_order = ?, parent_album_id = ?, parent_album_title = ?,
        sub_album_ids = ?, video_count = ?, photo_count = ?, sub_album_count = ?,
        thumbnail_is_portrait = ?, updated_at = ?
      WHERE id = ?`
    )
      .bind(
        body.title ?? existing.title,
        body.description ?? existing.description,
        body.isPublic !== undefined ? (body.isPublic ? 1 : 0) : existing.is_public,
        body.coverUrl ?? existing.cover_url,
        body.isPaid !== undefined ? (body.isPaid ? 1 : 0) : existing.is_paid,
        body.price !== undefined ? Number(body.price) : existing.price,
        body.saleType ?? existing.sale_type,
        body.subscriptionDuration ?? existing.subscription_duration,
        body.tierPrices !== undefined ? JSON.stringify(body.tierPrices) : existing.tier_prices,
        body.demoLinkIds !== undefined ? JSON.stringify(body.demoLinkIds) : existing.demo_link_ids,
        body.demoLinkId ?? existing.demo_link_id,
        body.demoLinkTitle ?? existing.demo_link_title,
        body.demoLinkUrl ?? existing.demo_link_url,
        body.sortOrder !== undefined ? Number(body.sortOrder) : existing.sort_order,
        body.parentAlbumId !== undefined ? body.parentAlbumId : existing.parent_album_id,
        body.parentAlbumTitle !== undefined ? body.parentAlbumTitle : existing.parent_album_title,
        body.subAlbumIds !== undefined ? JSON.stringify(body.subAlbumIds) : existing.sub_album_ids,
        body.videoCount !== undefined ? Number(body.videoCount) : existing.video_count,
        body.photoCount !== undefined ? Number(body.photoCount) : existing.photo_count,
        body.subAlbumCount !== undefined ? Number(body.subAlbumCount) : existing.sub_album_count,
        body.thumbnailIsPortrait !== undefined
          ? body.thumbnailIsPortrait
            ? 1
            : 0
          : existing.thumbnail_is_portrait,
        now,
        albumId
      )
      .run();

    if (Array.isArray(body.linkIds)) {
      const stmts = [
        env.DB.prepare('DELETE FROM album_links WHERE album_id = ?').bind(albumId),
      ];
      body.linkIds.forEach((lid, idx) => {
        stmts.push(
          env.DB.prepare(
            'INSERT OR IGNORE INTO album_links (album_id, link_id, sort_order, created_at) VALUES (?, ?, ?, ?)'
          ).bind(albumId, String(lid), idx, now)
        );
      });
      await env.DB.batch(stmts);
    }

    const updated = await env.DB.prepare('SELECT * FROM albums WHERE id = ?')
      .bind(albumId)
      .first();
    const [enriched] = await enrichAlbums(env.DB, [updated], auth.user.uid);
    return jsonResponse({ success: true, album: enriched });
  }

  if (albumMatch && method === 'DELETE') {
    const auth = await requireAuth(request, env);
    if (auth.error) return auth.error;
    const albumId = decodeURIComponent(albumMatch[1]);
    const existing = await env.DB.prepare('SELECT user_id FROM albums WHERE id = ?')
      .bind(albumId)
      .first();
    if (!existing) return errorResponse('Album not found', 404);
    if (existing.user_id !== auth.user.uid && auth.user.role !== 'admin') {
      return errorResponse('Forbidden: only the owner or admin can delete this album', 403);
    }
    await env.DB.prepare('DELETE FROM albums WHERE id = ?').bind(albumId).run();
    return jsonResponse({ success: true });
  }

  // ── 5. Watch History (Unified) ─────────────────────────────────────────────
  if (path === '/api/watch-history' && method === 'GET') {
    const auth = await requireAuth(request, env);
    if (auth.error) return auth.error;
    const limit = Math.min(200, Math.max(1, parseInt(url.searchParams.get('limit') || '200', 10)));
    const res = await env.DB.prepare(
      'SELECT * FROM watch_history WHERE user_id = ? ORDER BY watched_at DESC LIMIT ?'
    )
      .bind(auth.user.uid, limit)
      .all();

    const items = (res.results || []).map((r) => ({
      linkId: r.link_id,
      userId: r.user_id,
      title: r.title || '',
      thumbnailUrl: r.thumbnail_url || '',
      originalUrl: r.original_url || '',
      extractedMp4Url: r.extracted_mp4_url || null,
      category: r.category || 'Other',
      isPortrait: !!r.is_portrait,
      positionMs: Number(r.position_ms || 0),
      totalDurationMs: Number(r.total_duration_ms || 0),
      watchedAt: r.watched_at,
    }));
    return jsonResponse({ success: true, history: items });
  }

  if (path === '/api/watch-history' && method === 'POST') {
    const auth = await requireAuth(request, env);
    if (auth.error) return auth.error;
    const body = await request.json().catch(() => null);
    if (!body || !body.linkId) return errorResponse('linkId is required', 400);

    const now = new Date().toISOString();
    await env.DB.prepare(
      `INSERT INTO watch_history (
        user_id, link_id, title, thumbnail_url, original_url, extracted_mp4_url,
        category, is_portrait, position_ms, total_duration_ms, watched_at
      ) VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?)
      ON CONFLICT(user_id, link_id) DO UPDATE SET
        title = CASE WHEN excluded.title != '' THEN excluded.title ELSE watch_history.title END,
        thumbnail_url = CASE WHEN excluded.thumbnail_url != '' THEN excluded.thumbnail_url ELSE watch_history.thumbnail_url END,
        original_url = CASE WHEN excluded.original_url != '' THEN excluded.original_url ELSE watch_history.original_url END,
        extracted_mp4_url = COALESCE(excluded.extracted_mp4_url, watch_history.extracted_mp4_url),
        category = CASE WHEN excluded.category != '' THEN excluded.category ELSE watch_history.category END,
        is_portrait = excluded.is_portrait,
        position_ms = CASE WHEN excluded.position_ms > 0 THEN excluded.position_ms ELSE watch_history.position_ms END,
        total_duration_ms = CASE WHEN excluded.total_duration_ms > 0 THEN excluded.total_duration_ms ELSE watch_history.total_duration_ms END,
        watched_at = excluded.watched_at`
    )
      .bind(
        auth.user.uid,
        String(body.linkId),
        body.title || '',
        body.thumbnailUrl || '',
        body.originalUrl || '',
        body.extractedMp4Url || null,
        body.category || 'Other',
        body.isPortrait ? 1 : 0,
        Number(body.positionMs || 0),
        Number(body.totalDurationMs || 0),
        now
      )
      .run();

    return jsonResponse({ success: true });
  }

  const historyItemMatch = path.match(/^\/api\/watch-history\/([^/]+)$/);
  if (historyItemMatch && method === 'DELETE') {
    const auth = await requireAuth(request, env);
    if (auth.error) return auth.error;
    const linkId = decodeURIComponent(historyItemMatch[1]);
    await env.DB.prepare('DELETE FROM watch_history WHERE user_id = ? AND link_id = ?')
      .bind(auth.user.uid, linkId)
      .run();
    return jsonResponse({ success: true });
  }

  if (path === '/api/watch-history' && method === 'DELETE') {
    const auth = await requireAuth(request, env);
    if (auth.error) return auth.error;
    await env.DB.prepare('DELETE FROM watch_history WHERE user_id = ?')
      .bind(auth.user.uid)
      .run();
    return jsonResponse({ success: true });
  }

  // ── 6. Wallet, Razorpay Orders & Verification, Withdrawals ─────────────────
  if (path === '/api/wallet' && method === 'GET') {
    const auth = await requireAuth(request, env);
    if (auth.error) return auth.error;

    await ensureUserAndWallet(env.DB, auth.user);
    const [wallet, txRes, wdRes] = await Promise.all([
      env.DB.prepare('SELECT * FROM wallets WHERE user_id = ?').bind(auth.user.uid).first(),
      env.DB.prepare(
        'SELECT * FROM wallet_transactions WHERE user_id = ? ORDER BY created_at DESC LIMIT 200'
      )
        .bind(auth.user.uid)
        .all(),
      env.DB.prepare(
        'SELECT * FROM withdrawals WHERE user_id = ? ORDER BY created_at DESC LIMIT 100'
      )
        .bind(auth.user.uid)
        .all(),
    ]);

    return jsonResponse({
      success: true,
      wallet: {
        userId: wallet.user_id,
        balance: Number(wallet.balance || 0),
        totalEarnings: Number(wallet.total_earnings || 0),
        totalWithdrawn: Number(wallet.total_withdrawn || 0),
        updatedAt: wallet.updated_at,
      },
      transactions: (txRes.results || []).map((t) => ({
        id: t.id,
        userId: t.user_id,
        amount: Number(t.amount),
        type: t.type,
        title: t.title,
        description: t.description,
        status: t.status,
        createdAt: t.created_at,
      })),
      withdrawals: (wdRes.results || []).map(formatWithdrawalRow),
    });
  }

  if (path === '/api/razorpay/order' && method === 'POST') {
    const auth = await requireAuth(request, env);
    if (auth.error) return auth.error;
    const body = await request.json().catch(() => ({}));
    const amountInRupees = Number(body.amount || 0);
    if (!Number.isFinite(amountInRupees) || amountInRupees <= 0) {
      return errorResponse('Valid positive amount is required', 400);
    }

    const cfgMap = await getAppConfigMap(env.DB);
    const rzCfg = cfgMap.razorpay || {};
    if (!rzCfg.isEnabled || !rzCfg.keyId) {
      return errorResponse('Razorpay is not enabled or configured', 400);
    }
    if (!env.RAZORPAY_KEY_SECRET) {
      return errorResponse('RAZORPAY_KEY_SECRET secret is not configured on Worker', 500);
    }

    const amountPaise = Math.round(amountInRupees * 100);
    const basicAuth = btoa(`${rzCfg.keyId}:${env.RAZORPAY_KEY_SECRET}`);
    const orderRes = await fetch('https://api.razorpay.com/v1/orders', {
      method: 'POST',
      headers: {
        Authorization: `Basic ${basicAuth}`,
        'Content-Type': 'application/json',
      },
      body: JSON.stringify({
        amount: amountPaise,
        currency: 'INR',
        receipt: `ls_${auth.user.uid.slice(0, 12)}_${Date.now()}`,
      }),
    });

    if (!orderRes.ok) {
      const errTxt = await orderRes.text();
      return errorResponse(`Razorpay order creation failed: ${errTxt}`, 502);
    }
    const orderData = await orderRes.json();
    return jsonResponse({
      success: true,
      orderId: orderData.id,
      amount: amountInRupees,
      amountPaise,
      currency: orderData.currency || 'INR',
      keyId: rzCfg.keyId,
    });
  }

  if (path === '/api/wallet/topup/verify' && method === 'POST') {
    const auth = await requireAuth(request, env);
    if (auth.error) return auth.error;
    const body = await request.json().catch(() => ({}));

    const orderId = (body.orderId || '').trim();
    const paymentId = (body.paymentId || '').trim();
    const signature = (body.signature || '').trim();
    const amount = Number(body.amount || 0);

    if (!orderId || !paymentId || !signature || !Number.isFinite(amount) || amount <= 0) {
      return errorResponse('Missing orderId, paymentId, signature, or valid amount', 400);
    }
    if (!env.RAZORPAY_KEY_SECRET) {
      return errorResponse('RAZORPAY_KEY_SECRET is not configured on Worker', 500);
    }

    const expectedSig = await computeHmacSha256Hex(
      `${orderId}|${paymentId}`,
      env.RAZORPAY_KEY_SECRET
    );
    if (!timingSafeEqualHex(expectedSig, signature)) {
      return errorResponse('Invalid Razorpay signature', 403);
    }

    // Verify order amount against Razorpay API if keyId is available
    const cfgMap = await getAppConfigMap(env.DB);
    const rzCfg = cfgMap.razorpay || {};
    let verifiedAmount = amount;
    if (rzCfg.keyId) {
      try {
        const basicAuth = btoa(`${rzCfg.keyId}:${env.RAZORPAY_KEY_SECRET}`);
        const pRes = await fetch(`https://api.razorpay.com/v1/payments/${encodeURIComponent(paymentId)}`, {
          headers: { Authorization: `Basic ${basicAuth}` },
        });
        if (pRes.ok) {
          const pData = await pRes.json();
          if (pData.order_id && pData.order_id !== orderId) {
            return errorResponse('Payment order_id mismatch', 403);
          }
          if (typeof pData.amount === 'number' && pData.amount > 0) {
            verifiedAmount = Number((pData.amount / 100).toFixed(2));
          }
        }
      } catch (_) {}
    }

    await ensureUserAndWallet(env.DB, auth.user);
    const now = new Date().toISOString();
    const txId = `${Date.now()}_${crypto.randomUUID().slice(0, 8)}`;

    try {
      await env.DB.batch([
        env.DB.prepare(
          `INSERT INTO wallet_transactions (id, user_id, amount, type, title, description, status, payment_ref, created_at)
           VALUES (?, ?, ?, 'topup', 'Wallet Top Up (Razorpay)', ?, 'success', ?, ?)`
        ).bind(
          txId,
          auth.user.uid,
          verifiedAmount,
          `Added ₹${verifiedAmount.toFixed(2)} to wallet via Razorpay`,
          paymentId,
          now
        ),
        env.DB.prepare(
          'UPDATE wallets SET balance = balance + ?, updated_at = ? WHERE user_id = ?'
        ).bind(verifiedAmount, now, auth.user.uid),
      ]);
    } catch (err) {
      if (String(err.message || '').includes('UNIQUE')) {
        return errorResponse('Payment already credited (replay rejected)', 409);
      }
      return errorResponse(`Top-up failed: ${err.message}`, 500);
    }

    const wallet = await env.DB.prepare('SELECT balance FROM wallets WHERE user_id = ?')
      .bind(auth.user.uid)
      .first();
    return jsonResponse({
      success: true,
      creditedAmount: verifiedAmount,
      balance: Number(wallet?.balance || 0),
    });
  }

  if (path === '/api/wallet/withdraw' && method === 'POST') {
    const auth = await requireAuth(request, env);
    if (auth.error) return auth.error;
    const body = await request.json().catch(() => ({}));
    const amount = Number(body.amount || 0);
    if (!Number.isFinite(amount) || amount <= 0) {
      return errorResponse('Valid positive amount is required', 400);
    }

    await ensureUserAndWallet(env.DB, auth.user);
    const now = new Date().toISOString();
    const reqId = `${Date.now()}_${crypto.randomUUID().slice(0, 8)}`;
    const txId = `${Date.now()}_wd_${crypto.randomUUID().slice(0, 8)}`;
    const upiId = (body.upiId || '').trim();
    const accountNumber = (body.accountNumber || '').trim();
    const payoutTargetStr = upiId
      ? `UPI (${upiId})`
      : accountNumber
      ? `Bank (${accountNumber})`
      : 'Bank';

    try {
      const results = await env.DB.batch([
        env.DB.prepare(
          'UPDATE wallets SET balance = balance - ?, updated_at = ? WHERE user_id = ? AND balance >= ?'
        ).bind(amount, now, auth.user.uid, amount),
        env.DB.prepare(
          `INSERT INTO withdrawals (
            id, user_id, user_name, user_email, amount, upi_id, bank_details,
            account_holder_name, bank_name, account_number, ifsc_code, status,
            rejection_reason, created_at
          ) VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, 'pending', '', ?)`
        ).bind(
          reqId,
          auth.user.uid,
          body.userName || auth.user.displayName || 'User',
          body.userEmail || auth.user.email || '',
          amount,
          upiId,
          body.bankDetails || '',
          body.accountHolderName || '',
          body.bankName || '',
          accountNumber,
          body.ifscCode || '',
          now
        ),
        env.DB.prepare(
          `INSERT INTO wallet_transactions (id, user_id, amount, type, title, description, status, payment_ref, created_at)
           VALUES (?, ?, ?, 'withdrawal', 'Withdrawal Requested', ?, 'pending', NULL, ?)`
        ).bind(
          txId,
          auth.user.uid,
          -amount,
          `Requested ₹${amount.toFixed(2)} via ${payoutTargetStr}. Pending admin review.`,
          now
        ),
      ]);
      if ((results[0]?.meta?.changes ?? 0) === 0) {
        return errorResponse('Insufficient wallet balance', 402);
      }
    } catch (err) {
      if (String(err.message || '').includes('CHECK')) {
        return errorResponse('Insufficient wallet balance', 402);
      }
      return errorResponse(`Withdrawal request failed: ${err.message}`, 500);
    }

    return jsonResponse({ success: true, withdrawalId: reqId });
  }

  // ── 7. Coupons ─────────────────────────────────────────────────────────────
  if (path === '/api/coupons/mine' && method === 'GET') {
    const auth = await requireAuth(request, env);
    if (auth.error) return auth.error;
    const res = await env.DB.prepare(
      'SELECT * FROM coupons WHERE created_by_user_id = ? ORDER BY created_at DESC'
    )
      .bind(auth.user.uid)
      .all();
    return jsonResponse({
      success: true,
      coupons: (res.results || []).map(formatCouponRow),
    });
  }

  if (path === '/api/coupons' && method === 'POST') {
    const auth = await requireAuth(request, env);
    if (auth.error) return auth.error;
    const body = await request.json().catch(() => ({}));
    const code = (body.code || '').trim().toUpperCase();
    const isAdmin = auth.user.role === 'admin';

    if (code.length < 3) return errorResponse('Coupon code too short', 400);
    if (isAdmin && !code.startsWith('AM') && !code.startsWith('US')) {
      return errorResponse("Admin coupon code must start with 'AM' or 'US'", 400);
    }
    if (!isAdmin && !code.startsWith('US')) {
      return errorResponse("User coupon code must start with 'US'", 400);
    }

    const isAdminGlobal = isAdmin && code.startsWith('AM');
    const discountType = body.discountType === 'flat' ? 'flat' : 'percentage';
    const discountValue = Number(body.discountValue || 0);
    if (!Number.isFinite(discountValue) || discountValue <= 0) {
      return errorResponse('Invalid discountValue', 400);
    }

    const existing = await env.DB.prepare('SELECT id FROM coupons WHERE code = ?')
      .bind(code)
      .first();
    if (existing) return errorResponse(`Coupon code '${code}' already exists!`, 409);

    const now = new Date().toISOString();
    await env.DB.prepare(
      `INSERT INTO coupons (
        id, code, created_by_user_id, created_by_user_name, is_admin_global,
        discount_type, discount_value, expiry_date, max_uses, used_count, is_active, created_at
      ) VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, 0, 1, ?)`
    )
      .bind(
        code,
        code,
        auth.user.uid,
        body.createdByUserName || auth.user.displayName || 'Creator',
        isAdminGlobal ? 1 : 0,
        discountType,
        discountValue,
        body.expiryDate || null,
        Number(body.maxUses || 100),
        now
      )
      .run();

    const created = await env.DB.prepare('SELECT * FROM coupons WHERE code = ?').bind(code).first();
    return jsonResponse({ success: true, coupon: formatCouponRow(created) }, 201);
  }

  if (path === '/api/coupons/validate' && method === 'POST') {
    const auth = await requireAuth(request, env);
    if (auth.error) return auth.error;
    const body = await request.json().catch(() => ({}));
    const code = (body.code || '').trim().toUpperCase();
    const albumId = (body.albumId || '').trim();
    if (!code || !albumId) return errorResponse('code and albumId are required', 400);

    const [coupon, album] = await Promise.all([
      env.DB.prepare('SELECT * FROM coupons WHERE code = ?').bind(code).first(),
      env.DB.prepare('SELECT * FROM albums WHERE id = ?').bind(albumId).first(),
    ]);

    if (!coupon) return errorResponse(`Invalid coupon code '${code}'`, 404);
    if (!album) return errorResponse('Album not found', 404);
    if (!coupon.is_active) return errorResponse('This coupon is currently inactive.', 400);
    if (coupon.used_count >= coupon.max_uses) {
      return errorResponse('Coupon usage limit reached.', 400);
    }
    if (coupon.expiry_date && new Date() > new Date(coupon.expiry_date)) {
      return errorResponse('This coupon has expired.', 400);
    }
    if (!coupon.is_admin_global && coupon.created_by_user_id !== album.user_id) {
      return errorResponse(
        `User coupon '${code}' is only valid for albums created by ${coupon.created_by_user_name}.`,
        400
      );
    }

    return jsonResponse({ success: true, coupon: formatCouponRow(coupon) });
  }

  // ── 8. Channels, Favourites, Public Config, Pins, Feedbacks, Reports ───────
  if (path === '/api/channels' && method === 'GET') {
    const res = await env.DB.prepare('SELECT * FROM channels ORDER BY name ASC').all();
    return jsonResponse({
      success: true,
      channels: (res.results || []).map(formatChannelRow),
    });
  }

  if (path === '/api/favourites' && method === 'GET') {
    const auth = await requireAuth(request, env);
    if (auth.error) return auth.error;
    const res = await env.DB.prepare(
      'SELECT * FROM favourite_channels WHERE user_id = ? ORDER BY saved_at DESC'
    )
      .bind(auth.user.uid)
      .all();
    return jsonResponse({
      success: true,
      channels: (res.results || []).map(formatChannelRow),
    });
  }

  if (path === '/api/favourites' && method === 'POST') {
    const auth = await requireAuth(request, env);
    if (auth.error) return auth.error;
    const body = await request.json().catch(() => null);
    if (!body || !body.streamUrl) return errorResponse('streamUrl is required', 400);

    const channelId = sanitizeChannelId(body.streamUrl);
    const now = new Date().toISOString();
    await env.DB.prepare(
      `INSERT INTO favourite_channels (
        user_id, channel_id, name, logo_url, stream_url, country, group_title,
        tvg_id, language, quality, is_youtube, is_twitch, saved_at
      ) VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?)
      ON CONFLICT(user_id, channel_id) DO UPDATE SET
        name = excluded.name, logo_url = excluded.logo_url, saved_at = excluded.saved_at`
    )
      .bind(
        auth.user.uid,
        channelId,
        body.name || 'Live Channel',
        body.logoUrl || '',
        body.streamUrl,
        body.country || '',
        body.groupTitle || '',
        body.tvgId || '',
        body.language || '',
        body.quality || '',
        body.isYouTube ? 1 : 0,
        body.isTwitch ? 1 : 0,
        now
      )
      .run();

    return jsonResponse({ success: true });
  }

  if (path === '/api/favourites' && method === 'DELETE') {
    const auth = await requireAuth(request, env);
    if (auth.error) return auth.error;
    const streamUrl = url.searchParams.get('streamUrl') || '';
    const channelId = url.searchParams.get('channelId') || sanitizeChannelId(streamUrl);
    await env.DB.prepare(
      'DELETE FROM favourite_channels WHERE user_id = ? AND channel_id = ?'
    )
      .bind(auth.user.uid, channelId)
      .run();
    return jsonResponse({ success: true });
  }

  if (path === '/api/config/public' && method === 'GET') {
    const cfg = await getAppConfigMap(env.DB);
    const rz = cfg.razorpay || {};
    const r2 = cfg.r2 || {};
    const logos = cfg.custom_channel_logos || {};
    return jsonResponse({
      success: true,
      razorpay: {
        keyId: rz.keyId || '',
        isEnabled: !!rz.isEnabled,
      },
      r2: {
        isEnabled: r2.isEnabled !== false,
        publicDomain: (env.R2_PUBLIC_DOMAIN || r2.publicDomain || '').trim(),
      },
      customChannelLogos: logos,
    });
  }

  if (path === '/api/pins' && method === 'GET') {
    const res = await env.DB.prepare(
      'SELECT item_id FROM pinned_items ORDER BY sort_order ASC, pinned_at DESC'
    ).all();
    return jsonResponse({
      success: true,
      pinnedIds: (res.results || []).map((r) => r.item_id),
    });
  }

  if (path === '/api/feedbacks' && method === 'POST') {
    const viewer = await authenticateRequest(request, env);
    const body = await request.json().catch(() => null);
    if (!body || !body.message) return errorResponse('message is required', 400);
    const id = crypto.randomUUID();
    const now = new Date().toISOString();

    await env.DB.prepare(
      `INSERT INTO feedbacks (id, category, message, contact_email, user_id, user_email, user_name, screenshot_url, status, created_at)
       VALUES (?, ?, ?, ?, ?, ?, ?, ?, 'Pending', ?)`
    )
      .bind(
        id,
        body.category || 'General',
        body.message,
        body.contactEmail || '',
        viewer?.uid || body.userId || '',
        viewer?.email || body.userEmail || '',
        viewer?.displayName || body.userName || '',
        body.screenshotUrl || '',
        now
      )
      .run();
    return jsonResponse({ success: true, id }, 201);
  }

  if (path === '/api/playback-reports' && method === 'POST') {
    const viewer = await authenticateRequest(request, env);
    const body = await request.json().catch(() => null);
    if (!body || !body.url) return errorResponse('url is required', 400);
    const id = crypto.randomUUID();
    const now = new Date().toISOString();

    let cleanDomain = (body.domain || '').trim();
    if (!cleanDomain) {
      try {
        cleanDomain = new URL(body.url).hostname.replace(/^www\./, '');
      } catch (_) {}
    }

    await env.DB.prepare(
      `INSERT INTO playback_reports (id, url, domain, link_title, error_message, user_id, user_name, user_email, status, created_at)
       VALUES (?, ?, ?, ?, ?, ?, ?, ?, 'Unresolved', ?)`
    )
      .bind(
        id,
        body.url,
        cleanDomain || 'Unknown Domain',
        body.linkTitle || 'Untitled Video',
        body.errorMessage || 'Playback stream failed',
        viewer?.uid || body.userId || '',
        viewer?.displayName || body.userName || 'Guest / Anonymous',
        viewer?.email || body.userEmail || '',
        now
      )
      .run();

    return jsonResponse({ success: true, id }, 201);
  }

  // ── 9. Admin Endpoints (/api/admin/*) ──────────────────────────────────────
  if (path.startsWith('/api/admin/')) {
    const auth = await requireAdmin(request, env);
    if (auth.error) return auth.error;

    if (path === '/api/admin/withdrawals' && method === 'GET') {
      const res = await env.DB.prepare(
        'SELECT * FROM withdrawals ORDER BY created_at DESC LIMIT 200'
      ).all();
      return jsonResponse({
        success: true,
        withdrawals: (res.results || []).map(formatWithdrawalRow),
      });
    }

    const wdApproveMatch = path.match(/^\/api\/admin\/withdrawals\/([^/]+)\/approve$/);
    if (wdApproveMatch && method === 'POST') {
      const id = decodeURIComponent(wdApproveMatch[1]);
      const reqRow = await env.DB.prepare('SELECT * FROM withdrawals WHERE id = ?').bind(id).first();
      if (!reqRow) return errorResponse('Withdrawal request not found', 404);
      if (reqRow.status !== 'pending') {
        return errorResponse(`Withdrawal already ${reqRow.status}`, 409);
      }

      const now = new Date().toISOString();
      const txId = `${Date.now()}_ap_${crypto.randomUUID().slice(0, 8)}`;
      const fee = Number((reqRow.amount * 0.15).toFixed(2));
      const net = Number((reqRow.amount * 0.85).toFixed(2));
      const payoutTarget = reqRow.upi_id
        ? `UPI: ${reqRow.upi_id}`
        : reqRow.account_number
        ? `${reqRow.bank_name} (${reqRow.account_number})`
        : reqRow.bank_details || 'N/A';

      await env.DB.batch([
        env.DB.prepare(
          "UPDATE withdrawals SET status = 'approved', processed_at = ? WHERE id = ? AND status = 'pending'"
        ).bind(now, id),
        env.DB.prepare(
          'UPDATE wallets SET total_withdrawn = total_withdrawn + ?, updated_at = ? WHERE user_id = ?'
        ).bind(reqRow.amount, now, reqRow.user_id),
        env.DB.prepare(
          `INSERT INTO wallet_transactions (id, user_id, amount, type, title, description, status, payment_ref, created_at)
           VALUES (?, ?, 0.0, 'withdrawal', 'Withdrawal Approved & Sent', ?, 'success', NULL, ?)`
        ).bind(
          txId,
          reqRow.user_id,
          `Payout of ₹${net.toFixed(2)} approved & transferred (15% Fee: ₹${fee.toFixed(2)}). Target: ${payoutTarget}`,
          now
        ),
      ]);
      return jsonResponse({ success: true });
    }

    const wdRejectMatch = path.match(/^\/api\/admin\/withdrawals\/([^/]+)\/reject$/);
    if (wdRejectMatch && method === 'POST') {
      const id = decodeURIComponent(wdRejectMatch[1]);
      const body = await request.json().catch(() => ({}));
      const cleanReason = (body.reason || '').trim() || 'Rejected by Admin';
      const reqRow = await env.DB.prepare('SELECT * FROM withdrawals WHERE id = ?').bind(id).first();
      if (!reqRow) return errorResponse('Withdrawal request not found', 404);
      if (reqRow.status !== 'pending') {
        return errorResponse(`Withdrawal already ${reqRow.status}`, 409);
      }

      const now = new Date().toISOString();
      const txId = `${Date.now()}_rf_${crypto.randomUUID().slice(0, 8)}`;

      await env.DB.batch([
        env.DB.prepare(
          "UPDATE withdrawals SET status = 'rejected', rejection_reason = ?, processed_at = ? WHERE id = ? AND status = 'pending'"
        ).bind(cleanReason, now, id),
        env.DB.prepare(
          'UPDATE wallets SET balance = balance + ?, updated_at = ? WHERE user_id = ?'
        ).bind(reqRow.amount, now, reqRow.user_id),
        env.DB.prepare(
          `INSERT INTO wallet_transactions (id, user_id, amount, type, title, description, status, payment_ref, created_at)
           VALUES (?, ?, ?, 'admin_credit', 'Withdrawal Request Refunded', ?, 'success', NULL, ?)`
        ).bind(
          txId,
          reqRow.user_id,
          reqRow.amount,
          `₹${Number(reqRow.amount).toFixed(2)} refunded to wallet. Reason: ${cleanReason}`,
          now
        ),
      ]);
      return jsonResponse({ success: true });
    }

    if (path === '/api/admin/transactions' && method === 'GET') {
      const res = await env.DB.prepare(
        'SELECT * FROM wallet_transactions ORDER BY created_at DESC LIMIT 200'
      ).all();
      return jsonResponse({
        success: true,
        transactions: (res.results || []).map((t) => ({
          id: t.id,
          userId: t.user_id,
          amount: Number(t.amount),
          type: t.type,
          title: t.title,
          description: t.description,
          status: t.status,
          createdAt: t.created_at,
        })),
      });
    }

    if (path === '/api/admin/wallets' && method === 'GET') {
      const res = await env.DB.prepare(
        'SELECT * FROM wallets ORDER BY updated_at DESC LIMIT 200'
      ).all();
      return jsonResponse({
        success: true,
        wallets: (res.results || []).map((w) => ({
          userId: w.user_id,
          userEmail: w.user_email || '',
          balance: Number(w.balance || 0),
          totalEarnings: Number(w.total_earnings || 0),
          totalWithdrawn: Number(w.total_withdrawn || 0),
          updatedAt: w.updated_at,
        })),
      });
    }

    if (path === '/api/admin/wallets/credit' && method === 'POST') {
      const body = await request.json().catch(() => ({}));
      const targetInput = (body.target || '').trim();
      const amount = Number(body.amount || 0);
      const reason = (body.reason || '').trim() || 'Credited by Admin';
      if (!targetInput || !Number.isFinite(amount) || amount <= 0) {
        return errorResponse('Valid target (UID or Email) and positive amount required', 400);
      }

      let resolvedUid = targetInput;
      let userEmail = '';
      if (targetInput.includes('@')) {
        const emailLower = targetInput.toLowerCase();
        const userRow = await env.DB.prepare(
          'SELECT uid, email FROM users WHERE lower(email) = ?'
        )
          .bind(emailLower)
          .first();
        if (userRow) {
          resolvedUid = userRow.uid;
          userEmail = userRow.email;
        } else {
          const wRow = await env.DB.prepare(
            'SELECT user_id, user_email FROM wallets WHERE lower(user_email) = ?'
          )
            .bind(emailLower)
            .first();
          if (!wRow) {
            return errorResponse(`No user account found matching email: ${targetInput}`, 404);
          }
          resolvedUid = wRow.user_id;
          userEmail = emailLower;
        }
      }

      const userExists = await env.DB.prepare('SELECT uid, email FROM users WHERE uid = ?')
        .bind(resolvedUid)
        .first();
      if (!userExists) {
        return errorResponse(`User ID not found: ${resolvedUid}`, 404);
      }

      const now = new Date().toISOString();
      const txId = `${Date.now()}_ac_${crypto.randomUUID().slice(0, 8)}`;
      await env.DB.batch([
        env.DB.prepare(
          `INSERT INTO wallets (user_id, user_email, balance, total_earnings, total_withdrawn, updated_at)
           VALUES (?, ?, ?, 0.0, 0.0, ?)
           ON CONFLICT(user_id) DO UPDATE SET
             balance = wallets.balance + excluded.balance,
             updated_at = excluded.updated_at`
        ).bind(resolvedUid, userEmail || userExists.email || '', amount, now),
        env.DB.prepare(
          `INSERT INTO wallet_transactions (id, user_id, amount, type, title, description, status, payment_ref, created_at)
           VALUES (?, ?, ?, 'admin_credit', 'Admin Balance Credit', ?, 'success', NULL, ?)`
        ).bind(txId, resolvedUid, amount, reason, now),
      ]);

      return jsonResponse({
        success: true,
        userId: resolvedUid,
        message: `Successfully added ₹${amount.toFixed(2)} to User (ID: ${resolvedUid})!`,
      });
    }

    if (path === '/api/admin/coupons' && method === 'GET') {
      const res = await env.DB.prepare(
        'SELECT * FROM coupons WHERE is_admin_global = 1 ORDER BY created_at DESC'
      ).all();
      return jsonResponse({
        success: true,
        coupons: (res.results || []).map(formatCouponRow),
      });
    }

    if (path === '/api/admin/channels' && method === 'POST') {
      const body = await request.json().catch(() => null);
      if (!body || !body.name || !body.streamUrl) {
        return errorResponse('Channel name and streamUrl are required', 400);
      }
      const id = sanitizeChannelId(body.name || body.streamUrl);
      const now = new Date().toISOString();
      await env.DB.prepare(
        `INSERT INTO channels (
          id, name, logo_url, stream_url, country, group_title, tvg_id,
          language, quality, is_youtube, is_twitch, original_url, updated_at
        ) VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?)
        ON CONFLICT(id) DO UPDATE SET
          name = excluded.name, logo_url = excluded.logo_url, stream_url = excluded.stream_url,
          country = excluded.country, group_title = excluded.group_title, tvg_id = excluded.tvg_id,
          language = excluded.language, quality = excluded.quality, is_youtube = excluded.is_youtube,
          is_twitch = excluded.is_twitch, original_url = excluded.original_url, updated_at = excluded.updated_at`
      )
        .bind(
          id,
          body.name,
          body.logoUrl || '',
          body.streamUrl,
          body.country || 'IN',
          body.groupTitle || 'General',
          body.tvgId || '',
          body.language || 'Hindi',
          body.quality || 'Auto',
          body.isYouTube ? 1 : 0,
          body.isTwitch ? 1 : 0,
          body.originalUrl || null,
          now
        )
        .run();
      return jsonResponse({ success: true, id });
    }

    const adminChannelMatch = path.match(/^\/api\/admin\/channels\/([^/]+)$/);
    if (adminChannelMatch && method === 'DELETE') {
      const id = decodeURIComponent(adminChannelMatch[1]);
      await env.DB.prepare('DELETE FROM channels WHERE id = ?').bind(id).run();
      return jsonResponse({ success: true });
    }

    if (path === '/api/admin/config/custom-logos' && method === 'POST') {
      const body = await request.json().catch(() => ({}));
      const cfgMap = await getAppConfigMap(env.DB);
      const existingLogos = cfgMap.custom_channel_logos || {};
      const merged = { ...existingLogos, ...body };
      const now = new Date().toISOString();
      await env.DB.prepare(
        `INSERT INTO app_config (key, value_json, updated_at) VALUES ('custom_channel_logos', ?, ?)
         ON CONFLICT(key) DO UPDATE SET value_json = excluded.value_json, updated_at = excluded.updated_at`
      )
        .bind(JSON.stringify(merged), now)
        .run();
      return jsonResponse({ success: true });
    }

    if (path === '/api/admin/pins/toggle' && method === 'POST') {
      const body = await request.json().catch(() => ({}));
      const itemId = (body.itemId || '').trim();
      if (!itemId) return errorResponse('itemId is required', 400);

      const existing = await env.DB.prepare(
        'SELECT item_id FROM pinned_items WHERE item_id = ?'
      )
        .bind(itemId)
        .first();
      if (existing) {
        await env.DB.prepare('DELETE FROM pinned_items WHERE item_id = ?').bind(itemId).run();
      } else {
        await env.DB.prepare(
          'INSERT INTO pinned_items (item_id, sort_order, pinned_at) VALUES (?, 0, ?)'
        )
          .bind(itemId, new Date().toISOString())
          .run();
      }
      const res = await env.DB.prepare(
        'SELECT item_id FROM pinned_items ORDER BY sort_order ASC, pinned_at DESC'
      ).all();
      return jsonResponse({
        success: true,
        pinnedIds: (res.results || []).map((r) => r.item_id),
      });
    }

    if (path === '/api/admin/feedbacks' && method === 'GET') {
      const res = await env.DB.prepare(
        'SELECT * FROM feedbacks ORDER BY created_at DESC LIMIT 200'
      ).all();
      return jsonResponse({
        success: true,
        feedbacks: (res.results || []).map((f) => ({
          id: f.id,
          category: f.category,
          message: f.message,
          contactEmail: f.contact_email,
          userId: f.user_id,
          userEmail: f.user_email,
          userName: f.user_name,
          screenshotUrl: f.screenshot_url,
          status: f.status,
          createdAt: f.created_at,
        })),
      });
    }

    const fbMatch = path.match(/^\/api\/admin\/feedbacks\/([^/]+)$/);
    if (fbMatch && method === 'PATCH') {
      const id = decodeURIComponent(fbMatch[1]);
      const body = await request.json().catch(() => ({}));
      await env.DB.prepare('UPDATE feedbacks SET status = ? WHERE id = ?')
        .bind(body.status || 'Resolved', id)
        .run();
      return jsonResponse({ success: true });
    }
    if (fbMatch && method === 'DELETE') {
      const id = decodeURIComponent(fbMatch[1]);
      await env.DB.prepare('DELETE FROM feedbacks WHERE id = ?').bind(id).run();
      return jsonResponse({ success: true });
    }

    if (path === '/api/admin/playback-reports' && method === 'GET') {
      const res = await env.DB.prepare(
        'SELECT * FROM playback_reports ORDER BY created_at DESC LIMIT 200'
      ).all();
      return jsonResponse({
        success: true,
        reports: (res.results || []).map((r) => ({
          id: r.id,
          url: r.url,
          domain: r.domain,
          linkTitle: r.link_title,
          errorMessage: r.error_message,
          userId: r.user_id,
          userName: r.user_name,
          userEmail: r.user_email,
          status: r.status,
          createdAt: r.created_at,
        })),
      });
    }

    const repMatch = path.match(/^\/api\/admin\/playback-reports\/([^/]+)$/);
    if (repMatch && method === 'PATCH') {
      const id = decodeURIComponent(repMatch[1]);
      const body = await request.json().catch(() => ({}));
      await env.DB.prepare('UPDATE playback_reports SET status = ? WHERE id = ?')
        .bind(body.status || 'Resolved', id)
        .run();
      return jsonResponse({ success: true });
    }
    if (repMatch && method === 'DELETE') {
      const id = decodeURIComponent(repMatch[1]);
      await env.DB.prepare('DELETE FROM playback_reports WHERE id = ?').bind(id).run();
      return jsonResponse({ success: true });
    }

    if (path === '/api/admin/config' && method === 'GET') {
      const cfg = await getAppConfigMap(env.DB);
      return jsonResponse({
        success: true,
        razorpay: {
          keyId: cfg.razorpay?.keyId || '',
          isEnabled: !!cfg.razorpay?.isEnabled,
          hasSecretConfigured: !!env.RAZORPAY_KEY_SECRET,
        },
        r2: {
          isEnabled: cfg.r2?.isEnabled !== false,
          publicDomain: (env.R2_PUBLIC_DOMAIN || cfg.r2?.publicDomain || '').trim(),
          bucketBound: !!(env.MY_LECTURE_BUCKET || env.R2_BUCKET || env.LINK_SAVER_BUCKET),
        },
      });
    }

    if (path === '/api/admin/config' && (method === 'PUT' || method === 'POST')) {
      const body = await request.json().catch(() => ({}));
      const now = new Date().toISOString();
      const stmts = [];
      if (body.razorpay && typeof body.razorpay === 'object') {
        // Never persist keySecret in DB — secrets live in Worker Secrets only
        const safeRz = {
          keyId: (body.razorpay.keyId || '').trim(),
          isEnabled: !!body.razorpay.isEnabled,
        };
        stmts.push(
          env.DB.prepare(
            `INSERT INTO app_config (key, value_json, updated_at) VALUES ('razorpay', ?, ?)
             ON CONFLICT(key) DO UPDATE SET value_json = excluded.value_json, updated_at = excluded.updated_at`
          ).bind(JSON.stringify(safeRz), now)
        );
      }
      if (body.r2 && typeof body.r2 === 'object') {
        // Never persist secretAccessKey in DB — R2 uses native Worker binding
        const safeR2 = {
          publicDomain: (body.r2.publicDomain || '').trim(),
          isEnabled: !!body.r2.isEnabled,
        };
        stmts.push(
          env.DB.prepare(
            `INSERT INTO app_config (key, value_json, updated_at) VALUES ('r2', ?, ?)
             ON CONFLICT(key) DO UPDATE SET value_json = excluded.value_json, updated_at = excluded.updated_at`
          ).bind(JSON.stringify(safeR2), now)
        );
      }
      if (stmts.length > 0) await env.DB.batch(stmts);
      return jsonResponse({ success: true });
    }
  }

  return errorResponse('API endpoint not found', 404);
}

// ── Misc Helpers ─────────────────────────────────────────────────────────────

function sanitizeChannelId(nameOrUrl) {
  return encodeURIComponent(nameOrUrl || 'channel')
    .replace(/%/g, '_')
    .replace(/\./g, '_')
    .slice(0, 80);
}

function formatWithdrawalRow(w) {
  return {
    id: w.id,
    userId: w.user_id,
    userName: w.user_name || 'User',
    userEmail: w.user_email || '',
    amount: Number(w.amount || 0),
    upiId: w.upi_id || '',
    bankDetails: w.bank_details || '',
    accountHolderName: w.account_holder_name || '',
    bankName: w.bank_name || '',
    accountNumber: w.account_number || '',
    ifscCode: w.ifsc_code || '',
    status: w.status || 'pending',
    rejectionReason: w.rejection_reason || '',
    createdAt: w.created_at,
    processedAt: w.processed_at || null,
  };
}

function formatCouponRow(c) {
  return {
    id: c.id,
    code: c.code,
    createdByUserId: c.created_by_user_id,
    createdByUserName: c.created_by_user_name || 'Creator',
    isAdminGlobal: !!c.is_admin_global,
    discountType: c.discount_type || 'percentage',
    discountValue: Number(c.discount_value || 0),
    expiryDate: c.expiry_date || null,
    maxUses: Number(c.max_uses || 100),
    usedCount: Number(c.used_count || 0),
    isActive: !!c.is_active,
  };
}

function formatChannelRow(ch) {
  return {
    id: ch.id,
    name: ch.name,
    logoUrl: ch.logo_url || '',
    streamUrl: ch.stream_url,
    country: ch.country || '',
    groupTitle: ch.group_title || '',
    tvgId: ch.tvg_id || '',
    language: ch.language || '',
    quality: ch.quality || '',
    isYouTube: !!ch.is_youtube,
    isTwitch: !!ch.is_twitch,
    originalUrl: ch.original_url || null,
  };
}
