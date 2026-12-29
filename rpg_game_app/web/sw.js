// つづりクエストの Service Worker：一度開いたら、次からはネットがなくても起動できるようにする。
// （学校の Wi-Fi が弱くても、オフライン検索・単語帳・問題を使えるように）
//
// - アプリ本体（プログラムなど）は、版ごとの入れ物に入れて、そこから出す。
//   公開するたびに VERSION が変わる（deploy-web.yml がビルドの中身から決めて書きかえる）。
//   新しい版は裏で入り、次に開いたときに切りかわる（index.html）。
// - 描画エンジン（canvaskit/）は Flutter の版ごとの入れ物に入れる（公開のたびに読みなおさない）。
// - 単語帳・問題・教材などのファイル（assets/assets/・assets/packages/）は、版をまたいで残す入れ物に入れる。
//   ネットにつながっていれば新しいかを確かめてから出し（変わっていなければ 304）、
//   つながらない・返事が遅いときは手元のものを出す。
// - つづりクエストLight（light/）は Light の Service Worker にまかせる。つづり（planner/）にも、ほかのサイトにも手を出さない。
// - オフライン検索のデータ（tsuzuri-offline-search-*）はアプリが自分で入れるので、ここでは消さない。
// - 足りない字のフォント（Google Fonts）は、一度読んだら残しておく（韓国語・中国語の翻訳をネットなしで見るため）。
const VERSION = '__TSUZURI_VERSION__';
const ENGINE = '__TSUZURI_ENGINE__';
const SHELL = 'tq-shell-' + VERSION;
const STATIC = 'tq-engine-' + ENGINE;
const DATA = 'tq-data-v1';
const SCOPE = self.registration.scope;
const LIGHT = SCOPE + 'light/';
// つづり（planner/）は別のページ。ここでは扱わない
const PLANNER = SCOPE + 'planner/';
const DATA_PREFIXES = [SCOPE + 'assets/assets/', SCOPE + 'assets/packages/'];
const ENGINE_PREFIX = SCOPE + 'canvaskit/';
// 足りない字（韓国語・中国語など）のフォントは Google から読む。一度読んだら残しておき、ネットなしでも使う
const FONTS = 'tq-fonts-v1';
const FONT_HOSTS = ['https://fonts.gstatic.com/', 'https://fonts.googleapis.com/'];

// 起動に必ず使うもの（入れるときに先に読んでおく）
const CORE = [
  '',
  'flutter_bootstrap.js',
  'manifest.json',
  'favicon.png',
  'icons/Icon-192.png',
  'assets/FontManifest.json',
  'assets/AssetManifest.bin.json',
  'assets/fonts/MaterialIcons-Regular.otf',
];

// プログラムのファイル（あとから読みこむ部分もふくむ）。公開するときに deploy-web.yml が書きこむ
const PROGRAM = [/*__TSUZURI_PROGRAM__*/];

self.addEventListener('install', (event) => {
  event.waitUntil(
    caches.open(SHELL).then((c) => Promise.all(
      // 1つ読めなくても、ほかは入れる
      [...CORE, ...PROGRAM].map((p) => c.add(SCOPE + p).catch(() => {})),
    )).catch(() => {}).then(() => {
      if (!self.registration.active) return self.skipWaiting();
    }),
  );
});

self.addEventListener('activate', (event) => {
  event.waitUntil(
    caches.keys().then((keys) => Promise.all(
      keys.filter((k) => (k.startsWith('tq-shell-') && k !== SHELL) ||
        (k.startsWith('tq-engine-') && k !== STATIC)).map((k) => caches.delete(k)),
    )).then(() => self.clients.claim()),
  );
});

self.addEventListener('message', (event) => {
  const m = event.data;
  if (m === 'skipWaiting') self.skipWaiting();
  if (m && Array.isArray(m.loaded)) {
    event.waitUntil(Promise.all(m.loaded.map((u) => remember(u))));
  }
});

function inScope(url) {
  return url.startsWith(SCOPE) && !url.startsWith(LIGHT) && !url.startsWith(PLANNER);
}

function isData(url) {
  return DATA_PREFIXES.some((p) => url.startsWith(p));
}

function bucket(url) {
  if (isData(url)) return DATA;
  if (url.startsWith(ENGINE_PREFIX)) return STATIC;
  return SHELL;
}

async function remember(url) {
  if (typeof url !== 'string' || !inScope(url)) return;
  const key = url.split('#')[0];
  const cache = await caches.open(bucket(key));
  if (await cache.match(key)) return;
  try {
    const res = await fetch(key);
    if (res.ok) await cache.put(key, res);
  } catch (_) {}
}

self.addEventListener('fetch', (event) => {
  const req = event.request;
  if (req.method === 'GET' && FONT_HOSTS.some((h) => req.url.startsWith(h))) {
    event.respondWith(font(req));
    return;
  }
  if (req.method !== 'GET' || !inScope(req.url)) return;
  // プライバシーポリシーなどの別のページはそのまま
  if (req.mode === 'navigate') {
    const path = req.url.slice(SCOPE.length).split(/[?#]/)[0];
    if (path !== '' && path !== 'index.html') return;
    event.respondWith(page(req));
  } else if (isData(req.url)) {
    event.respondWith(data(req, event));
  } else {
    event.respondWith(shell(req));
  }
});

// 画面（/ と /?class=… など）は、いつも同じ index.html
async function page(req) {
  const cache = await caches.open(SHELL);
  const hit = await cache.match(SCOPE);
  if (hit) return hit;
  const res = await fetch(req);
  if (res.ok) await cache.put(SCOPE, res.clone());
  return res;
}

// アプリ本体・描画エンジン：入れ物にあればそれを出す。なければ読んで入れる
async function shell(req) {
  const key = req.url.split('#')[0];
  const cache = await caches.open(bucket(key));
  const hit = await cache.match(key);
  if (hit) return hit;
  const res = await fetch(req);
  if (res.ok && res.type === 'basic') await cache.put(key, res.clone());
  return res;
}

// 単語帳・問題・教材：ネットから新しいものを出す（変わっていなければ 304）。
// つながらない・[DATA_TIMEOUT] ミリ秒たっても返事がないときは手元のものを出し、届いたら入れかえておく
const DATA_TIMEOUT = 4000;

async function data(req, event) {
  const cache = await caches.open(DATA);
  const key = req.url.split('#')[0];
  const update = fetch(req, { cache: 'no-cache' }).then(async (res) => {
    if (res.ok && res.type === 'basic') await cache.put(key, res.clone());
    return res;
  });
  const hit = await cache.match(key);
  if (!hit) return update;
  event.waitUntil(update.catch(() => {}));
  const late = new Promise((resolve) => setTimeout(() => resolve(null), DATA_TIMEOUT));
  try {
    const res = await Promise.race([update, late]);
    if (res && res.ok) return res;
  } catch (_) {}
  return hit;
}

// フォント：手元にあればそれを出す。なければ読んで入れる（フォントのファイルは変わらない）
async function font(req) {
  const cache = await caches.open(FONTS);
  const hit = await cache.match(req.url);
  if (hit) return hit;
  const res = await fetch(req);
  if (res.ok) await cache.put(req.url, res.clone());
  return res;
}
