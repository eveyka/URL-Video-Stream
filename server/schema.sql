-- Cloudflare D1 (SQLite) Schema for LinkStream (URL-Video-Stream)
-- Replaces all Firebase Firestore collections with normalized relational tables.

PRAGMA foreign_keys = ON;

-- 1. Users
CREATE TABLE IF NOT EXISTS users (
  uid TEXT PRIMARY KEY,
  email TEXT NOT NULL DEFAULT '',
  display_name TEXT NOT NULL DEFAULT 'User',
  photo_url TEXT NOT NULL DEFAULT '',
  role TEXT NOT NULL DEFAULT 'user' CHECK (role IN ('user', 'admin')),
  is_guest INTEGER NOT NULL DEFAULT 0,
  pinned_tv_channels TEXT NOT NULL DEFAULT '[]',
  pinned_home_channels TEXT NOT NULL DEFAULT '[]',
  created_at TEXT NOT NULL,
  updated_at TEXT NOT NULL
);

CREATE INDEX IF NOT EXISTS idx_users_email ON users(email);

-- 2. Links
CREATE TABLE IF NOT EXISTS links (
  id TEXT PRIMARY KEY,
  user_id TEXT NOT NULL,
  user_name TEXT NOT NULL DEFAULT 'User',
  user_avatar TEXT NOT NULL DEFAULT '',
  title TEXT NOT NULL,
  description TEXT NOT NULL DEFAULT '',
  original_url TEXT NOT NULL,
  extracted_mp4_url TEXT,
  thumbnail_url TEXT NOT NULL DEFAULT '',
  category TEXT NOT NULL DEFAULT 'Other',
  is_public INTEGER NOT NULL DEFAULT 1,
  views INTEGER NOT NULL DEFAULT 0,
  likes INTEGER NOT NULL DEFAULT 0,
  is_portrait INTEGER NOT NULL DEFAULT 0,
  is_image INTEGER NOT NULL DEFAULT 0,
  album_id TEXT,
  album_name TEXT,
  has_custom_thumbnail INTEGER NOT NULL DEFAULT 0,
  has_custom_title INTEGER NOT NULL DEFAULT 0,
  extracted_at TEXT,
  is_processing INTEGER NOT NULL DEFAULT 0,
  processing_status TEXT,
  duration TEXT,
  video_upload_date TEXT,
  created_at TEXT NOT NULL,
  updated_at TEXT NOT NULL,
  FOREIGN KEY (user_id) REFERENCES users(uid) ON DELETE CASCADE
);

CREATE INDEX IF NOT EXISTS idx_links_user_created ON links(user_id, created_at DESC);
CREATE INDEX IF NOT EXISTS idx_links_public_created ON links(is_public, created_at DESC);
CREATE INDEX IF NOT EXISTS idx_links_album ON links(album_id, created_at DESC);
CREATE INDEX IF NOT EXISTS idx_links_original_url ON links(original_url);
CREATE INDEX IF NOT EXISTS idx_links_extracted_url ON links(extracted_mp4_url);

-- 3. Link Bookmarks
CREATE TABLE IF NOT EXISTS link_bookmarks (
  link_id TEXT NOT NULL,
  user_id TEXT NOT NULL,
  created_at TEXT NOT NULL,
  PRIMARY KEY (link_id, user_id),
  FOREIGN KEY (link_id) REFERENCES links(id) ON DELETE CASCADE,
  FOREIGN KEY (user_id) REFERENCES users(uid) ON DELETE CASCADE
);

CREATE INDEX IF NOT EXISTS idx_link_bookmarks_user ON link_bookmarks(user_id, created_at DESC);

-- 4. Albums
CREATE TABLE IF NOT EXISTS albums (
  id TEXT PRIMARY KEY,
  user_id TEXT NOT NULL,
  user_name TEXT NOT NULL DEFAULT 'User',
  user_avatar TEXT NOT NULL DEFAULT '',
  title TEXT NOT NULL,
  description TEXT NOT NULL DEFAULT '',
  is_public INTEGER NOT NULL DEFAULT 0,
  cover_url TEXT NOT NULL DEFAULT '',
  is_paid INTEGER NOT NULL DEFAULT 0,
  price REAL NOT NULL DEFAULT 0.0,
  sale_type TEXT NOT NULL DEFAULT 'lifetime',
  subscription_duration TEXT NOT NULL DEFAULT '1_month',
  tier_prices TEXT NOT NULL DEFAULT '{}',
  demo_link_ids TEXT NOT NULL DEFAULT '[]',
  demo_link_id TEXT NOT NULL DEFAULT '',
  demo_link_title TEXT NOT NULL DEFAULT '',
  demo_link_url TEXT NOT NULL DEFAULT '',
  sort_order INTEGER NOT NULL DEFAULT 0,
  parent_album_id TEXT,
  parent_album_title TEXT,
  sub_album_ids TEXT NOT NULL DEFAULT '[]',
  video_count INTEGER NOT NULL DEFAULT 0,
  photo_count INTEGER NOT NULL DEFAULT 0,
  sub_album_count INTEGER NOT NULL DEFAULT 0,
  thumbnail_is_portrait INTEGER NOT NULL DEFAULT 0,
  created_at TEXT NOT NULL,
  updated_at TEXT NOT NULL,
  FOREIGN KEY (user_id) REFERENCES users(uid) ON DELETE CASCADE,
  FOREIGN KEY (parent_album_id) REFERENCES albums(id) ON DELETE SET NULL
);

CREATE INDEX IF NOT EXISTS idx_albums_user ON albums(user_id, sort_order ASC, created_at DESC);
CREATE INDEX IF NOT EXISTS idx_albums_public ON albums(is_public, is_paid, sort_order ASC, created_at DESC);
CREATE INDEX IF NOT EXISTS idx_albums_parent ON albums(parent_album_id, sort_order ASC);

-- 5. Album Links (Many-to-Many + Ordering)
CREATE TABLE IF NOT EXISTS album_links (
  album_id TEXT NOT NULL,
  link_id TEXT NOT NULL,
  sort_order INTEGER NOT NULL DEFAULT 0,
  created_at TEXT NOT NULL,
  PRIMARY KEY (album_id, link_id),
  FOREIGN KEY (album_id) REFERENCES albums(id) ON DELETE CASCADE,
  FOREIGN KEY (link_id) REFERENCES links(id) ON DELETE CASCADE
);

CREATE INDEX IF NOT EXISTS idx_album_links_link ON album_links(link_id);

-- 6. Album Purchases (Normalized to prevent concurrent overwrite races)
CREATE TABLE IF NOT EXISTS album_purchases (
  album_id TEXT NOT NULL,
  user_id TEXT NOT NULL,
  plan_key TEXT NOT NULL DEFAULT 'lifetime',
  expires_at TEXT,
  amount_paid REAL NOT NULL DEFAULT 0.0,
  payment_method TEXT NOT NULL DEFAULT 'wallet',
  payment_ref TEXT UNIQUE,
  purchased_at TEXT NOT NULL,
  PRIMARY KEY (album_id, user_id),
  FOREIGN KEY (album_id) REFERENCES albums(id) ON DELETE CASCADE,
  FOREIGN KEY (user_id) REFERENCES users(uid) ON DELETE CASCADE
);

CREATE INDEX IF NOT EXISTS idx_album_purchases_user ON album_purchases(user_id, purchased_at DESC);

-- 7. Album Bookmarks
CREATE TABLE IF NOT EXISTS album_bookmarks (
  album_id TEXT NOT NULL,
  user_id TEXT NOT NULL,
  created_at TEXT NOT NULL,
  PRIMARY KEY (album_id, user_id),
  FOREIGN KEY (album_id) REFERENCES albums(id) ON DELETE CASCADE,
  FOREIGN KEY (user_id) REFERENCES users(uid) ON DELETE CASCADE
);

CREATE INDEX IF NOT EXISTS idx_album_bookmarks_user ON album_bookmarks(user_id);

-- 8. Watch History (Unified table replacing watch_history & watchHistory)
CREATE TABLE IF NOT EXISTS watch_history (
  user_id TEXT NOT NULL,
  link_id TEXT NOT NULL,
  title TEXT NOT NULL DEFAULT '',
  thumbnail_url TEXT NOT NULL DEFAULT '',
  original_url TEXT NOT NULL DEFAULT '',
  extracted_mp4_url TEXT,
  category TEXT NOT NULL DEFAULT 'Other',
  is_portrait INTEGER NOT NULL DEFAULT 0,
  position_ms INTEGER NOT NULL DEFAULT 0,
  total_duration_ms INTEGER NOT NULL DEFAULT 0,
  watched_at TEXT NOT NULL,
  PRIMARY KEY (user_id, link_id),
  FOREIGN KEY (user_id) REFERENCES users(uid) ON DELETE CASCADE
);

CREATE INDEX IF NOT EXISTS idx_watch_history_user_time ON watch_history(user_id, watched_at DESC);

-- 9. Wallets
CREATE TABLE IF NOT EXISTS wallets (
  user_id TEXT PRIMARY KEY,
  user_email TEXT NOT NULL DEFAULT '',
  balance REAL NOT NULL DEFAULT 0.0 CHECK (balance >= 0),
  total_earnings REAL NOT NULL DEFAULT 0.0,
  total_withdrawn REAL NOT NULL DEFAULT 0.0,
  updated_at TEXT NOT NULL,
  FOREIGN KEY (user_id) REFERENCES users(uid) ON DELETE CASCADE
);

-- 10. Wallet Transactions (UNIQUE payment_ref prevents replay attacks)
CREATE TABLE IF NOT EXISTS wallet_transactions (
  id TEXT PRIMARY KEY,
  user_id TEXT NOT NULL,
  amount REAL NOT NULL,
  type TEXT NOT NULL,
  title TEXT NOT NULL,
  description TEXT NOT NULL DEFAULT '',
  status TEXT NOT NULL DEFAULT 'success',
  payment_ref TEXT UNIQUE,
  created_at TEXT NOT NULL,
  FOREIGN KEY (user_id) REFERENCES users(uid) ON DELETE CASCADE
);

CREATE INDEX IF NOT EXISTS idx_wallet_tx_user_time ON wallet_transactions(user_id, created_at DESC);

-- 11. Withdrawals
CREATE TABLE IF NOT EXISTS withdrawals (
  id TEXT PRIMARY KEY,
  user_id TEXT NOT NULL,
  user_name TEXT NOT NULL DEFAULT 'User',
  user_email TEXT NOT NULL DEFAULT '',
  amount REAL NOT NULL CHECK (amount > 0),
  upi_id TEXT NOT NULL DEFAULT '',
  bank_details TEXT NOT NULL DEFAULT '',
  account_holder_name TEXT NOT NULL DEFAULT '',
  bank_name TEXT NOT NULL DEFAULT '',
  account_number TEXT NOT NULL DEFAULT '',
  ifsc_code TEXT NOT NULL DEFAULT '',
  status TEXT NOT NULL DEFAULT 'pending' CHECK (status IN ('pending', 'approved', 'rejected')),
  rejection_reason TEXT NOT NULL DEFAULT '',
  created_at TEXT NOT NULL,
  processed_at TEXT,
  FOREIGN KEY (user_id) REFERENCES users(uid) ON DELETE CASCADE
);

CREATE INDEX IF NOT EXISTS idx_withdrawals_user_time ON withdrawals(user_id, created_at DESC);
CREATE INDEX IF NOT EXISTS idx_withdrawals_status_time ON withdrawals(status, created_at DESC);

-- 12. Coupons
CREATE TABLE IF NOT EXISTS coupons (
  id TEXT PRIMARY KEY,
  code TEXT NOT NULL UNIQUE,
  created_by_user_id TEXT NOT NULL,
  created_by_user_name TEXT NOT NULL DEFAULT 'Creator',
  is_admin_global INTEGER NOT NULL DEFAULT 0,
  discount_type TEXT NOT NULL DEFAULT 'percentage' CHECK (discount_type IN ('percentage', 'flat')),
  discount_value REAL NOT NULL CHECK (discount_value >= 0),
  expiry_date TEXT,
  max_uses INTEGER NOT NULL DEFAULT 100,
  used_count INTEGER NOT NULL DEFAULT 0,
  is_active INTEGER NOT NULL DEFAULT 1,
  created_at TEXT NOT NULL,
  FOREIGN KEY (created_by_user_id) REFERENCES users(uid) ON DELETE CASCADE
);

CREATE INDEX IF NOT EXISTS idx_coupons_creator ON coupons(created_by_user_id);
CREATE INDEX IF NOT EXISTS idx_coupons_admin ON coupons(is_admin_global);

-- 13. Live TV Channels
CREATE TABLE IF NOT EXISTS channels (
  id TEXT PRIMARY KEY,
  name TEXT NOT NULL,
  logo_url TEXT NOT NULL DEFAULT '',
  stream_url TEXT NOT NULL,
  country TEXT NOT NULL DEFAULT '',
  group_title TEXT NOT NULL DEFAULT '',
  tvg_id TEXT NOT NULL DEFAULT '',
  language TEXT NOT NULL DEFAULT '',
  quality TEXT NOT NULL DEFAULT '',
  is_youtube INTEGER NOT NULL DEFAULT 0,
  is_twitch INTEGER NOT NULL DEFAULT 0,
  original_url TEXT,
  updated_at TEXT NOT NULL
);

CREATE INDEX IF NOT EXISTS idx_channels_name ON channels(name);

-- 14. Favourite Channels
CREATE TABLE IF NOT EXISTS favourite_channels (
  user_id TEXT NOT NULL,
  channel_id TEXT NOT NULL,
  name TEXT NOT NULL,
  logo_url TEXT NOT NULL DEFAULT '',
  stream_url TEXT NOT NULL,
  country TEXT NOT NULL DEFAULT '',
  group_title TEXT NOT NULL DEFAULT '',
  tvg_id TEXT NOT NULL DEFAULT '',
  language TEXT NOT NULL DEFAULT '',
  quality TEXT NOT NULL DEFAULT '',
  is_youtube INTEGER NOT NULL DEFAULT 0,
  is_twitch INTEGER NOT NULL DEFAULT 0,
  saved_at TEXT NOT NULL,
  PRIMARY KEY (user_id, channel_id),
  FOREIGN KEY (user_id) REFERENCES users(uid) ON DELETE CASCADE
);

CREATE INDEX IF NOT EXISTS idx_fav_channels_user_time ON favourite_channels(user_id, saved_at DESC);

-- 15. App Config (Public/Non-secret config such as Razorpay keyId, custom channel logos, etc.)
CREATE TABLE IF NOT EXISTS app_config (
  key TEXT PRIMARY KEY,
  value_json TEXT NOT NULL,
  updated_at TEXT NOT NULL
);

-- 16. Pinned Items (Public Feed Admin Pins)
CREATE TABLE IF NOT EXISTS pinned_items (
  item_id TEXT PRIMARY KEY,
  sort_order INTEGER NOT NULL DEFAULT 0,
  pinned_at TEXT NOT NULL
);

CREATE INDEX IF NOT EXISTS idx_pinned_items_order ON pinned_items(sort_order ASC);

-- 17. Feedbacks
CREATE TABLE IF NOT EXISTS feedbacks (
  id TEXT PRIMARY KEY,
  category TEXT NOT NULL,
  message TEXT NOT NULL,
  contact_email TEXT NOT NULL DEFAULT '',
  user_id TEXT NOT NULL DEFAULT '',
  user_email TEXT NOT NULL DEFAULT '',
  user_name TEXT NOT NULL DEFAULT '',
  screenshot_url TEXT NOT NULL DEFAULT '',
  status TEXT NOT NULL DEFAULT 'Pending',
  created_at TEXT NOT NULL
);

CREATE INDEX IF NOT EXISTS idx_feedbacks_created ON feedbacks(created_at DESC);

-- 18. Playback Failure Reports
CREATE TABLE IF NOT EXISTS playback_reports (
  id TEXT PRIMARY KEY,
  url TEXT NOT NULL,
  domain TEXT NOT NULL DEFAULT 'Unknown Domain',
  link_title TEXT NOT NULL DEFAULT 'Untitled Video',
  error_message TEXT NOT NULL,
  user_id TEXT NOT NULL DEFAULT '',
  user_name TEXT NOT NULL DEFAULT 'Guest / Anonymous',
  user_email TEXT NOT NULL DEFAULT '',
  status TEXT NOT NULL DEFAULT 'Unresolved',
  created_at TEXT NOT NULL
);

CREATE INDEX IF NOT EXISTS idx_playback_reports_created ON playback_reports(created_at DESC);
