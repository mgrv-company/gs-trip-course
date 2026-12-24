-- gs-trip-course 어드민 백엔드 D1 스키마
-- 적용: npx wrangler d1 execute gs_trip --remote --file=worker/schema.sql

-- 가게별 편집(제외/예약/강추/포장/노션/메모) — 키는 sid (이름 아님: 상호 바뀌어도 안 끊김)
-- ⚠️ natural 컬럼은 2026-07-16 ALTER TABLE로 기존 배포 DB에 추가함(CREATE TABLE IF NOT EXISTS는
--    이미 있는 테이블엔 컬럼을 못 더해서, 신규 설치 대비용으로만 여기 반영). natural: NULL=자동분류
--    따름, 0/1=명소 자연명소 여부 수동 지정(어드민 토글이 최우선)
-- ⚠️ also 컬럼은 2026-07-24 ALTER TABLE로 기존 배포 DB에 추가함(신규 설치 대비용으로만 여기 반영).
--    한 가게를 원래 type 외에 다른 섹션(식사/카페/술집/명소)에도 노출시키는 "추가 소속" 목록을
--    JSON 배열 문자열로 저장(예: '["카페","술집"]'). 빈 문자열=추가 소속 없음.
CREATE TABLE IF NOT EXISTS overrides (
  sid        TEXT PRIMARY KEY,
  name       TEXT NOT NULL DEFAULT '',      -- 표시·대조용 (매칭 키 아님)
  exclude    INTEGER NOT NULL DEFAULT 0,
  reserve    INTEGER NOT NULL DEFAULT 0,
  pick       INTEGER NOT NULL DEFAULT 0,
  takeout    INTEGER NOT NULL DEFAULT 0,
  notion     INTEGER NOT NULL DEFAULT 0,
  natural    INTEGER,
  note       TEXT NOT NULL DEFAULT '',
  also       TEXT NOT NULL DEFAULT '',      -- 추가 노출 섹션 JSON 배열 (예: '["카페","술집"]')
  updated_at TEXT NOT NULL DEFAULT ''
);

-- 어드민에서 직접 추가한 가게 — 원본 객체를 JSON 그대로 보관 (주간 갱신에도 안 지워짐)
CREATE TABLE IF NOT EXISTS manual_places (
  sid        TEXT PRIMARY KEY,              -- 'm' + timestamp (기존 방식 유지)
  json       TEXT NOT NULL,
  updated_at TEXT NOT NULL DEFAULT ''
);

-- 서비스 별점 평가 (투숙객이 "이 추천 어때요?"에 남긴 것 — 집계용 보관 + 슬랙 알림)
CREATE TABLE IF NOT EXISTS ratings (
  id         INTEGER PRIMARY KEY AUTOINCREMENT,
  score      INTEGER NOT NULL,               -- 1~5
  memo       TEXT NOT NULL DEFAULT '',
  at         TEXT NOT NULL DEFAULT ''
);

-- 사이트 문구·테마 (어드민 "문구·디자인" 탭 편집분) — key='site' 한 행에 JSON 통째로 보관.
-- 값이 없거나 죽어도 프론트는 index.html/home.js 기본 문구로 정상 동작.
CREATE TABLE IF NOT EXISTS settings (
  key        TEXT PRIMARY KEY,
  value      TEXT NOT NULL DEFAULT '',
  updated_at TEXT NOT NULL DEFAULT ''
);

-- 디자인 코멘트 (어드민이 메인 페이지에서 요소를 클릭해 남긴 메모) — 나중에 일괄 반영용.
-- target: 문구 key(data-copy) 또는 위치 설명 / label: 클릭 당시 요소 텍스트 / note: 사용자 메모
CREATE TABLE IF NOT EXISTS annotations (
  id          INTEGER PRIMARY KEY AUTOINCREMENT,
  target      TEXT NOT NULL DEFAULT '',
  label       TEXT NOT NULL DEFAULT '',
  note        TEXT NOT NULL DEFAULT '',
  page        TEXT NOT NULL DEFAULT '',
  status      TEXT NOT NULL DEFAULT 'open',   -- open | done
  created_at  TEXT NOT NULL DEFAULT '',
  resolved_at TEXT NOT NULL DEFAULT ''
);

-- 손님 페이지 조회수 (KST 날짜별 집계 — 브라우저당 하루 1회, 어드민 본인 제외)
CREATE TABLE IF NOT EXISTS pageviews (
  day TEXT PRIMARY KEY,
  n   INTEGER NOT NULL DEFAULT 0
);

-- 가게별 클릭수 (손님이 카드의 '네이버 지도에서 보기'를 누른 횟수 — 어드민 본인 제외)
CREATE TABLE IF NOT EXISTS place_clicks (
  key  TEXT PRIMARY KEY,               -- sid (없으면 가게 이름)
  name TEXT NOT NULL DEFAULT '',
  n    INTEGER NOT NULL DEFAULT 0
);

-- 가게별 노출수 (추천 리스트에 실제로 보여진 횟수 — 어드민 제외). 클릭수÷노출수 = CTR(진짜 관심도)
CREATE TABLE IF NOT EXISTS place_impressions (
  key  TEXT PRIMARY KEY,               -- sid (없으면 가게 이름), place_clicks 와 동일 키
  name TEXT NOT NULL DEFAULT '',
  n    INTEGER NOT NULL DEFAULT 0
);

-- 시간대별(0~23시, KST) 클릭 분포 — 언제 손님이 많이 클릭하는지 (요일 구분 없이 시각만)
CREATE TABLE IF NOT EXISTS click_hours (
  hour INTEGER PRIMARY KEY,
  n    INTEGER NOT NULL DEFAULT 0
);

-- 코스 생성기(course.html) 조회수 — 홈(pageviews)과 분리 집계, 날짜별
CREATE TABLE IF NOT EXISTS course_views (
  day TEXT PRIMARY KEY,
  n   INTEGER NOT NULL DEFAULT 0
);

-- 화면 UI 이벤트(탭 전환·하단 모음 열람) 누적 카운트 — key 예: 'tab:meal', 'coll:capick'
CREATE TABLE IF NOT EXISTS ui_events (
  key TEXT PRIMARY KEY,
  n   INTEGER NOT NULL DEFAULT 0
);

-- 가게별 클릭수를 날짜별로도 저장 — place_clicks(누적 총합)만으로는 "이번 주 뜨는 가게"를 알 수 없어서 추가
CREATE TABLE IF NOT EXISTS place_clicks_daily (
  day  TEXT NOT NULL,
  key  TEXT NOT NULL,
  name TEXT NOT NULL DEFAULT '',
  n    INTEGER NOT NULL DEFAULT 0,
  PRIMARY KEY (day, key)
);

-- 가게별 노출수를 날짜별로도 저장 — 2026-07-28 도입, 그 이전 기간은 값이 없음(place_impressions 누적과 별개)
CREATE TABLE IF NOT EXISTS place_impressions_daily (
  day  TEXT NOT NULL,
  key  TEXT NOT NULL,
  name TEXT NOT NULL DEFAULT '',
  n    INTEGER NOT NULL DEFAULT 0,
  PRIMARY KEY (day, key)
);

-- 가게 피드백 텍스트 보관(그동안 슬랙으로만 가고 DB엔 안 남았음) — 나중에 검색·집계용
CREATE TABLE IF NOT EXISTS feedback (
  id    INTEGER PRIMARY KEY AUTOINCREMENT,
  place TEXT NOT NULL DEFAULT '',
  memo  TEXT NOT NULL DEFAULT '',
  at    TEXT NOT NULL DEFAULT ''
);

-- 카드 만들기에서 보내거나 복사한 가게 링크 (2026-09-15) — /go/<id> 로 거쳐 가게 해서 클릭 수를 센다
CREATE TABLE IF NOT EXISTS card_links (
  id         TEXT PRIMARY KEY,              -- 짧은 번호 (/go/<id>)
  sid        TEXT NOT NULL DEFAULT '',
  name       TEXT NOT NULL DEFAULT '',
  target     TEXT NOT NULL,                 -- 넘겨줄 네이버 지도 주소 (만들 때 고정 — 열린 리다이렉트 방지)
  source     TEXT NOT NULL DEFAULT '',      -- 'send'(트립코스로 보내기) | 'copy'(복사 버튼)
  card       TEXT NOT NULL DEFAULT '',      -- 같이 보낸 카드 이미지 KV 키 (복사는 빈 값)
  created_at TEXT NOT NULL
);

-- 링크 클릭 기록 — visitor 는 IP 원본이 아니라 날마다 바뀌는 해시라 같은 날 같은 기기만 한 줄로 묶인다
CREATE TABLE IF NOT EXISTS card_link_hits (
  id      TEXT NOT NULL,
  day     TEXT NOT NULL,
  visitor TEXT NOT NULL,
  n       INTEGER NOT NULL DEFAULT 0,
  PRIMARY KEY (id, day, visitor)
);

-- 어드민 로그인 세션 (구글 회사 계정 확인 후 발급되는 임시 열쇠. 2026-12-24 전에는 비밀번호로 발급)
CREATE TABLE IF NOT EXISTS sessions (
  token      TEXT PRIMARY KEY,
  created_at TEXT NOT NULL,
  email      TEXT                           -- 로그인한 구글 계정. 비어 있으면 옛 비밀번호 세션이라 거절
);

-- 구글 로그인 창에서 받은 세션을 화면이 가져갈 때까지 잠깐 맡겨 두는 곳 (5분 뒤 지움)
CREATE TABLE IF NOT EXISTS login_waits (
  nonce      TEXT PRIMARY KEY,              -- 화면이 만든 번호
  token      TEXT NOT NULL,
  ip         TEXT NOT NULL,                 -- 맡긴 쪽 IP. 가져가는 쪽 IP 와 같아야 내준다
  created_at TEXT NOT NULL
);

-- 횟수 제한 카운터 (피드백 스팸·로그인 무차별 시도 방지)
CREATE TABLE IF NOT EXISTS rate_counters (
  bucket     TEXT PRIMARY KEY,              -- 예: '2026-07-06T09:0|fb' (10분 단위 창, 날짜가 맨 앞)
  n          INTEGER NOT NULL DEFAULT 0
);

-- 카드 이미지 즉시 사본 (2026-09-19) — 슬랙은 보낸 직후 미국에서 사진을 가져가는데 KV 는 거기서 몇 초~수십 초 뒤에야 보인다.
-- 그래서 발송 때 같은 사진을 200KB 조각으로 여기에도 넣고, KV 에 없으면 여기서 꺼내 준다. 7일 지나면 워커가 지운다.
CREATE TABLE IF NOT EXISTS card_blobs (
  key        TEXT NOT NULL,                 -- KV 키와 동일 (예: 2026-09-19-e7594533.jpg)
  idx        INTEGER NOT NULL,              -- 조각 순서
  type       TEXT NOT NULL DEFAULT 'image/jpeg',
  data       BLOB NOT NULL,
  created_at TEXT NOT NULL,
  PRIMARY KEY (key, idx)
);
CREATE INDEX IF NOT EXISTS idx_card_blobs_created ON card_blobs(created_at);

-- 추천 가게 모음 (picks.html, 2026-10-07): 카드 만들기에서 트립코스로 보낸 카드를 날짜별로 한 장씩 보관.
-- day 가 키라 같은 날짜 카드를 다시 보내면 마지막 것이 이전 것을 대신한다(수정본 재발송).
-- hidden=1 은 보냈지만 손님에게 안 나간 카드(어드민 '모음에서 숨기기').
CREATE TABLE IF NOT EXISTS picks (
  day        TEXT PRIMARY KEY,              -- 카드에 찍힌 날짜 YYYY-MM-DD (보낸 날이 아님 — 묶음으로 미리 보내는 카드가 있다)
  sid        TEXT NOT NULL DEFAULT '',
  name       TEXT NOT NULL DEFAULT '',
  cat        TEXT NOT NULL DEFAULT '',      -- 업종(네이버 분류 그대로)
  target     TEXT NOT NULL DEFAULT '',      -- 네이버 지도 주소
  card       TEXT NOT NULL DEFAULT '',      -- 전체 카드 그림 KV 키
  thumb      TEXT NOT NULL DEFAULT '',      -- 작은 그림: KV 키 또는 절대 주소(지난 카드는 사이트 picks/thumbs/)
  hidden     INTEGER NOT NULL DEFAULT 0,
  sent_at    TEXT NOT NULL
);
