// Mihenk'in Ebruli kapısı: herkese açık görsel çizimi. Yalnız 127.0.0.1 dinler, önünde Caddy var (/ebruli/*).
// Günlük hakkı ve sırayı burada denetler, çizimi Ebruli'nin model sunucusuna aktarır. İstekler ve çizimler kaydedilmez;
// yalnız günün sayaçları (geri çevrilemeyen özetlerle) durur ve gece yarısı sıfırlanır.
import http from 'node:http';
import fs from 'node:fs';
import path from 'node:path';
import { BlockList, isIP } from 'node:net';
import { createHash, randomBytes } from 'node:crypto';
import { gercekKisi } from './suzgec.mjs';

const E = process.env;
const KAPI = +(E.KAPI || 8100);
const MODEL = { host: '127.0.0.1', port: +(E.MODEL || 19101) };
const HAK = +(E.HAK || 5); // cihaz başına günde
const ADRES_HAK = +(E.ADRES_HAK || 15); // aynı ev ya da okuldan çizenler için; cihaz kodunu yenileyerek sınır aşılmasın
const GUNLUK = +(E.GUNLUK || 1000); // herkese birden
const SIRA = +(E.SIRA || 20);
const DOSYA = path.join(E.STATE_DIRECTORY || '/tmp', 'ebruli-sayac.json');
const BICIM = ['kare', 'dikey', 'yatay'];

const gun = () => new Date(Date.now() + 3 * 36e5).toISOString().slice(0, 10); // Türkiye günü
const bos = () => ({ gun: gun(), tuz: randomBytes(16).toString('hex'), toplam: 0, sayi: {} });
let sayac = bos();
try {
  const d = JSON.parse(fs.readFileSync(DOSYA, 'utf8'));
  if (d.gun === gun() && d.sayi && d.tuz) sayac = d;
} catch {}
const tazele = () => {
  if (sayac.gun !== gun()) sayac = bos();
};
const kaydet = () => {
  try {
    fs.writeFileSync(DOSYA + '.yeni', JSON.stringify(sayac), { mode: 0o600 });
    fs.renameSync(DOSYA + '.yeni', DOSYA);
  } catch (e) {
    console.error('sayaç yazılamadı', e.code);
  }
};
const ozet = (x) => createHash('sha256').update(sayac.tuz + x).digest('hex').slice(0, 24);
const kullanilan = (k) => sayac.sayi[k] || 0;
const ekle = (k, n) => {
  sayac.sayi[k] = Math.max(0, kullanilan(k) + n);
};

// Cloudflare'in yazdığı adrese yalnız istek gerçekten Cloudflare'den geldiyse güvenilir (https://www.cloudflare.com/ips/)
const CF = new BlockList();
for (const a of '173.245.48.0/20 103.21.244.0/22 103.22.200.0/22 103.31.4.0/22 141.101.64.0/18 108.162.192.0/18 190.93.240.0/20 188.114.96.0/20 197.234.240.0/22 198.41.128.0/17 162.158.0.0/15 104.16.0.0/13 104.24.0.0/14 172.64.0.0/13 131.0.72.0/22'.split(' ')) {
  const [ag, on] = a.split('/');
  CF.addSubnet(ag, +on, 'ipv4');
}
for (const a of '2400:cb00::/32 2606:4700::/32 2803:f800::/32 2405:b500::/32 2405:8100::/32 2a06:98c0::/29 2c0f:f248::/32'.split(' ')) {
  const [ag, on] = a.split('/');
  CF.addSubnet(ag, +on, 'ipv6');
}
export function adres(basliklar, soket) {
  const komsu = String(basliklar['x-forwarded-for'] || '').split(',').pop().trim() || soket || '';
  const tur = isIP(komsu);
  const cf = String(basliklar['cf-connecting-ip'] || '').trim();
  const ip = tur && isIP(cf) && CF.check(komsu, tur === 6 ? 'ipv6' : 'ipv4') ? cf : komsu;
  if (isIP(ip) !== 6) return ip;
  // IPv6'da bir eve 64 bitlik blok verilir: tek tek adres saymak sınırı boşa çıkarır
  const [bas, son = ''] = ip.split('::');
  const b = bas.split(':').filter(Boolean);
  const s = son.split(':').filter(Boolean);
  const tam = ip.includes('::') ? [...b, ...Array(Math.max(0, 8 - b.length - s.length)).fill('0'), ...s] : b;
  return tam.slice(0, 4).map((x) => parseInt(x, 16).toString(16)).join(':');
}

const MESAJ = {
  hak: `Bugünkü ${HAK} çizim hakkınız bitti. Gece yarısı yenilenir.`,
  adres: 'Bulunduğunuz ağdan bugün çok fazla çizim yapıldı. Gece yarısı yenilenir.',
  dolu: 'Bugün Ebruli’nin bütün hakları kullanıldı. Yarın yine bekleriz.',
  kalabalik: 'Şu anda çok kişi çiziyor. Birkaç dakika sonra yeniden deneyin.',
  suruyor: 'Önceki çiziminiz sürüyor. Bitince yenisini isteyebilirsiniz.',
  uygunsuz: 'Bu isteği çizemiyoruz. Başka bir şey deneyin.',
  kisi: 'Gerçek kişilerin görselini çizmiyoruz. Kişinin adı olmadan tarif etmeyi deneyin.',
  baglanti: 'Ebruli şu an kapalı. Biraz sonra yeniden deneyin.',
  bilinmiyor: 'Çizim yapılamadı. Yeniden deneyin.',
};
const json = (r, kod, d) => {
  r.writeHead(kod, { 'Content-Type': 'application/json; charset=utf-8', 'Cache-Control': 'no-store', 'X-Content-Type-Options': 'nosniff' });
  r.end(JSON.stringify(d));
};
const hata = (r, kod, neden, ek) => json(r, kod, { neden, error: MESAJ[neden], ...ek });
const oku = (q) =>
  new Promise((ok, ret) => {
    const b = [];
    let n = 0;
    q.on('data', (x) => {
      n += x.length;
      if (n > 6000) return ret(new Error('uzun'));
      b.push(x);
    });
    q.on('end', () => {
      try {
        const o = JSON.parse(Buffer.concat(b).toString());
        o && typeof o === 'object' && !Array.isArray(o) ? ok(o) : ret(new Error('tür'));
      } catch (e) {
        ret(e);
      }
    });
    q.on('error', ret);
  });

// Model sunucusu tek tek çizer. Buradan aynı anda yalnız bir iş gider: Atölye'deki ekip en çok bir çizim bekler.
const sira = [];
let suren = null;
const bildir = () => sira.forEach((x, n) => x.yaz({ tur: 'sira', onunde: n + 1 }));
const siradaki = () => {
  if (suren || !sira.length) return;
  suren = sira.shift();
  bildir();
  suren.basla();
};

const kalan = (c, a) => Math.max(0, Math.min(HAK - kullanilan(c), ADRES_HAK - kullanilan(a), GUNLUK - sayac.toplam));
let sonUyandirma = 0;
let durumBellek = { an: 0, acik: false, surum: null };
const modelDurumu = () =>
  new Promise((ok) => {
    if (Date.now() - durumBellek.an < 15000) return ok(durumBellek);
    const bitir = (acik, surum) => ok((durumBellek = { an: Date.now(), acik, surum }));
    const m = http.get({ ...MODEL, path: '/', timeout: 4000 }, (y) => {
      let s = '';
      y.on('data', (x) => (s += x));
      y.on('end', () => {
        try {
          const d = JSON.parse(s);
          bitir(d.hazir === true, typeof d.surum === 'string' ? d.surum : null);
        } catch {
          bitir(false, null);
        }
      });
    });
    m.on('timeout', () => m.destroy(new Error('süre')));
    m.on('error', () => bitir(false, null));
  });

export const sunucu = http.createServer(async (q, r) => {
  try {
    const yol = new URL(q.url, 'http://x').pathname;
    tazele();
    const cihaz = String(q.headers['x-device-id'] || '');
    const ip = adres(q.headers, q.socket.remoteAddress);
    const a = 'a' + ozet(ip);
    const c = /^[0-9a-f-]{36}$/i.test(cihaz) ? 'c' + ozet(cihaz.toLowerCase()) : null;

    if (yol === '/durum' && q.method === 'GET') {
      const d = await modelDurumu();
      return json(r, 200, { acik: d.acik, surum: d.surum, hak: HAK, kalan: c ? kalan(c, a) : 0 });
    }
    // Kullanıcı görsel kipini açtı: kart eğitimdeyse çizim sunucusu şimdiden uyansın. Hakkı biten uyandıramaz.
    if (yol === '/uyandir' && q.method === 'POST' && c && /^application\/json/.test(q.headers['content-type'] || '')) {
      q.resume();
      if (kalan(c, a) > 0 && Date.now() - sonUyandirma > 5000) {
        sonUyandirma = Date.now();
        http.get({ ...MODEL, path: '/uyandir', timeout: 4000 }, (y) => y.resume()).on('error', () => {}).on('timeout', function () { this.destroy(); });
      }
      return json(r, 202, {});
    }
    if (yol !== '/ciz' || q.method !== 'POST') return json(r, 404, {});
    // JSON başlığı ve cihaz kodu başka sitelerin sayfasından gönderilemez (tarayıcı önce izin sorar, izin vermiyoruz)
    if (!c || !/^application\/json/.test(q.headers['content-type'] || '')) return hata(r, 400, 'bilinmiyor');
    let g;
    try {
      g = await oku(q);
    } catch {
      return hata(r, 400, 'bilinmiyor');
    }
    const istek = typeof g.istek === 'string' ? g.istek.replace(/\s+/g, ' ').trim() : '';
    const bicim = g.bicim ?? 'kare';
    if (!istek || istek.length > 500 || !BICIM.includes(bicim)) return hata(r, 400, 'bilinmiyor');
    if (gercekKisi(istek)) return hata(r, 422, 'kisi');
    if (suren?.c === c || sira.some((x) => x.c === c)) return hata(r, 429, 'suruyor');
    if (kullanilan(c) >= HAK) return hata(r, 429, 'hak', { kalan: 0 });
    if (kullanilan(a) >= ADRES_HAK) return hata(r, 429, 'adres', { kalan: 0 });
    if (sayac.toplam >= GUNLUK) return hata(r, 429, 'dolu', { kalan: 0 });
    if (sira.length >= SIRA) return hata(r, 503, 'kalabalik');

    // Hak baştan düşülür (aynı anda gelen istekler sınırı aşmasın), çizim çıkmazsa geri verilir
    const gunu = sayac.gun;
    ekle(c, 1);
    ekle(a, 1);
    sayac.toplam++;
    let bitti = false;
    let kapandi = false;
    let vazgecti = false;
    let m = null;
    const is = {
      c,
      yaz: (o) => !kapandi && r.write(JSON.stringify(o) + '\n'),
      basla() {
        const v = JSON.stringify({ istek, tarz: '', bicim, tohum: Number.isSafeInteger(g.tohum) ? g.tohum : null });
        m = http.request({ ...MODEL, path: '/ciz', method: 'POST', timeout: 300000, headers: { 'Content-Type': 'application/json', 'Content-Length': Buffer.byteLength(v) } }, (y) => {
          if (y.statusCode !== 200) {
            y.resume();
            return son(y.statusCode === 503 ? 'kalabalik' : 'bilinmiyor');
          }
          let tampon = '';
          y.setEncoding('utf8');
          y.on('data', (x) => {
            tampon += x;
            let i;
            while ((i = tampon.indexOf('\n')) !== -1) {
              const satir = tampon.slice(0, i);
              tampon = tampon.slice(i + 1);
              if (satir.trim()) olay(satir);
            }
          });
          y.on('end', () => son(bitti ? null : 'bilinmiyor'));
          y.on('error', () => son('baglanti'));
        });
        m.on('timeout', () => m.destroy(new Error('süre')));
        m.on('error', () => son(bitti ? null : 'baglanti'));
        m.end(v);
      },
    };
    const olay = (satir) => {
      let o;
      try {
        o = JSON.parse(satir);
      } catch {
        return;
      }
      if (o.tur === 'hata') return son(MESAJ[o.neden] ? o.neden : 'bilinmiyor');
      // Modelin yazdığı tarif gösterilmez; orada bir gerçek kişi adı çıkarsa çizim de durur
      if (o.tur === 'anladi') return gercekKisi(o.tarif) ? son('kisi') : is.yaz({ tur: 'anladi' });
      if (o.tur === 'bitti') {
        bitti = true;
        o.kalan = kalan(c, a);
      }
      is.yaz(o);
    };
    let kapali = false;
    const son = (neden) => {
      if (kapali) return;
      kapali = true;
      // Çizim başladıktan sonra vazgeçilirse hak geri gelmez: yoksa başlat-durdur ile kart boşuna çalıştırılabilir
      if (!bitti && !vazgecti && gunu === sayac.gun) {
        ekle(c, -1);
        ekle(a, -1);
        sayac.toplam = Math.max(0, sayac.toplam - 1);
      }
      kaydet();
      if (neden) is.yaz({ tur: 'hata', neden, mesaj: MESAJ[neden], kalan: kalan(c, a) });
      if (neden === 'baglanti') durumBellek.an = 0;
      if (!kapandi) r.end();
      m?.destroy();
      const n = sira.indexOf(is);
      if (n !== -1) {
        sira.splice(n, 1);
        bildir();
      }
      if (suren === is) {
        suren = null;
        siradaki();
      }
    };
    r.writeHead(200, { 'Content-Type': 'application/x-ndjson; charset=utf-8', 'Cache-Control': 'no-store', 'X-Accel-Buffering': 'no', 'X-Content-Type-Options': 'nosniff' });
    r.on('close', () => {
      kapandi = true;
      vazgecti = !kapali && suren === is;
      son(null);
    });
    sira.push(is);
    if (suren) bildir();
    siradaki();
  } catch (e) {
    console.error('hata', e.message);
    if (!r.headersSent) hata(r, 500, 'bilinmiyor');
    else r.end();
  }
});
sunucu.headersTimeout = 10000;
sunucu.requestTimeout = 30000;
sunucu.maxConnections = 200;
// Uzun sırada ara sunucular bağlantıyı koparmasın
setInterval(() => [suren, ...sira].forEach((x) => x?.yaz({ tur: 'bekle' })), 15000).unref();
sunucu.listen(KAPI, '127.0.0.1', () => console.log('Ebruli kapısı hazır', sunucu.address().port));
