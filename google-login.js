// 트립코스 관리 화면(admin.html·card-maker.html) 공용 구글 로그인 (2026-12-24, 비밀번호 로그인 대체)
// 구글 화면은 고성 어드민 iframe 안에 못 띄우고, 작은 창은 구글을 거치면 이 화면과 연결이 끊길 수 있다.
// 그래서 아무도 모르는 번호를 만들어 작은 창에 넘기고, 이 화면은 서버에 그 번호로 로그인이 끝났는지 1.5초마다 묻는다.
// 작은 창이 닫혔는지는 보지 않는다 — 연결이 끊기면 열려 있어도 '닫힘'으로 보이기 때문이다.
(function () {
  var API = 'https://gs-trip-admin.mangrove-goseong.workers.dev';
  var POLL_MS = 1500, GIVE_UP_MS = 180000;
  var current = null;   // 진행 중인 로그인 { cancelled }

  // 클릭 처리 안에서 바로 불러야 한다(작은 창은 사용자가 누른 순간에만 열린다). 성공하면 세션 토큰을 돌려준다.
  window.gstGoogleLogin = function () {
    if (current) current.cancelled = true;   // 다시 누르면 앞의 기다림은 버리고 새로 시작
    var me = current = { cancelled: false };
    var n = Array.from(crypto.getRandomValues(new Uint8Array(24)), function (b) { return b.toString(16).padStart(2, '0'); }).join('');
    var w = 480, h = 640;
    var left = Math.max(0, Math.round((screen.width - w) / 2)), top = Math.max(0, Math.round((screen.height - h) / 2));
    var pop = window.open(API + '/auth/google?n=' + n, 'gstLogin', 'width=' + w + ',height=' + h + ',left=' + left + ',top=' + top);
    if (!pop) return Promise.reject(new Error('로그인 창이 막혔어요. 버튼을 한 번 더 눌러 주세요. 계속 막히면 주소창 오른쪽에서 팝업을 허용해 주세요.'));
    var started = Date.now();
    return new Promise(function (resolve, reject) {
      function tick() {
        if (me.cancelled) { reject(new Error('')); return; }
        if (Date.now() - started > GIVE_UP_MS) { reject(new Error('로그인 시간이 지났어요. 다시 눌러 주세요.')); return; }
        fetch(API + '/auth/claim', { method: 'POST', headers: { 'Content-Type': 'application/json' }, body: JSON.stringify({ n: n }) })
          .then(function (r) { return r.json().catch(function () { return {}; }).then(function (j) { return { r: r, j: j }; }); })
          .then(function (x) {
            if (me.cancelled) { reject(new Error('')); return; }
            if (x.j.token) { current = null; resolve(x.j.token); return; }
            if (!x.r.ok) { current = null; reject(new Error(x.j.error || '로그인하지 못했어요.')); return; }
            setTimeout(tick, POLL_MS);
          }, function () { setTimeout(tick, POLL_MS); });   // 잠깐 끊긴 것일 수 있어 계속 묻는다
      }
      setTimeout(tick, POLL_MS);
    });
  };
})();
