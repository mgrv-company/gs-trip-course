-- 2026-12-24 구글 로그인 전환. 운영 DB 에 한 번만 실행:
--   npx.cmd wrangler d1 execute gs_trip --remote --file migrate-2026-12-24-google-login.sql
ALTER TABLE sessions ADD COLUMN email TEXT;
CREATE TABLE IF NOT EXISTS login_waits (
  nonce      TEXT PRIMARY KEY,
  token      TEXT NOT NULL,
  ip         TEXT NOT NULL,
  created_at TEXT NOT NULL
);
