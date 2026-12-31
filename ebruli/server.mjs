// Mihenk'in Ebruli kapısı: herkese açık görsel çizimi. Yalnız 127.0.0.1 dinler, önünde Caddy var (/ebruli/*).
// Günlük hakkı ve sırayı burada denetler, çizimi Ebruli'nin model sunucusuna aktarır. İstekler ve çizimler kaydedilmez;
// yalnız günün sayaçları (geri çevrilemeyen özetlerle) durur ve gece yarısı sıfırlanır.
import http from 'node:http';
import fs from 'node:fs';
import path from 'node:path';
import { fileURLToPath } from 'node:url';
import { BlockList, isIP } from 'node:net';
import { createHash, randomBytes } from 'node:crypto';
import { gercekKisi } from './suzgec.mjs';

const BICIM = ['kare', 'dikey', 'yatay'];
const UUID_RE = /^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$/i;
const XFF_UYARI_ARALIK = 10 * 60 * 1000;
const UYANDIR_ARALIK = 5000;
const UYANDIR_MAX = 10000;
const KAYDET_GECIKME = 250;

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

const ipv4Indirge = (x) => {
  const s = String(x || '').trim();
  if (s.toLowerCase().startsWith('::ffff:')) {
    const v4 = s.slice(7);
    if (isIP(v4) === 4) return v4;
  }
  return s;
};

let sonGlobalXffUyari = 0;

export function adres(basliklar, soket, secenekler) {
  const xff = String(basliklar['x-forwarded-for'] || '').split(',').pop().trim();
  const komsu = ipv4Indirge(xff || soket || '');
  if (!xff && (komsu === '127.0.0.1' || komsu === '::1')) {
    const simdi = secenekler?.saat ? secenekler.saat() : Date.now();
    const aralik = secenekler?.xffUyariAralik ?? XFF_UYARI_ARALIK;
    const son = secenekler?.xffDurum ? secenekler.xffDurum.son : sonGlobalXffUyari;
    if (!son || simdi - son >= aralik) {
      if (secenekler?.xffDurum) secenekler.xffDurum.son = simdi;
      else sonGlobalXffUyari = simdi;
      (secenekler?.uyar || console.warn)(`X-Forwarded-For başlığı eksik; istek yerel adresten (${komsu}) geldi. Ters vekil ayarını kontrol edin.`);
    }
  }
  const tur = isIP(komsu);
  const cf = ipv4Indirge(basliklar['cf-connecting-ip'] || '');
  let ip = tur && isIP(cf) && CF.check(komsu, tur === 6 ? 'ipv6' : 'ipv4') ? cf : komsu;
  if (ip.toLowerCase().startsWith('::ffff:')) {
    const v4 = ip.slice(7);
    if (isIP(v4) === 4) ip = v4;
  }
  if (isIP(ip) !== 6) return ip;
  // IPv6'da bir eve 64 bitlik blok verilir: tek tek adres saymak sınırı boşa çıkarır
  const [bas, son = ''] = ip.split('::');
  const b = bas.split(':').filter(Boolean);
  const s = son.split(':').filter(Boolean);
  const tam = ip.includes('::') ? [...b, ...Array(Math.max(0, 8 - b.length - s.length)).fill('0'), ...s] : b;
  return tam.slice(0, 4).map((x) => parseInt(x, 16).toString(16)).join(':');
}

const json = (r, kod, d) => {
  r.writeHead(kod, { 'Content-Type': 'application/json; charset=utf-8', 'Cache-Control': 'no-store', 'X-Content-Type-Options': 'nosniff' });
  r.end(JSON.stringify(d));
};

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

export function olusturSunucu(ayar = {}) {
  const E = process.env;
  const MODEL = ayar.model || { host: '127.0.0.1', port: +(E.MODEL || 19101) };
  const HAK = +(ayar.hak ?? (E.HAK || 5)); // cihaz başına günde
  const ADRES_HAK = +(ayar.adresHak ?? (E.ADRES_HAK || 15)); // aynı ev ya da okuldan çizenler için; cihaz kodunu yenileyerek sınır aşılmasın
  const GUNLUK = +(ayar.gunluk ?? (E.GUNLUK || 1000)); // herkese birden
  const SIRA = +(ayar.sira ?? (E.SIRA || 20));
  const durumDizini = ayar.durumDizini ?? (E.STATE_DIRECTORY || '/tmp');
  const dosya = ayar.dosya ?? path.join(durumDizini, 'ebruli-sayac.json');
  const saat = ayar.saat || (() => Date.now());
  const uyar = ayar.uyar || console.warn;
  const xffUyariAralik = ayar.xffUyariAralik ?? XFF_UYARI_ARALIK;
  const uyandirAralik = ayar.uyandirAralik ?? UYANDIR_ARALIK;
  const uyandirMax = ayar.uyandirMax ?? UYANDIR_MAX;
  const kaydetGecikme = ayar.kaydetGecikme ?? KAYDET_GECIKME;
  const xffDurum = { son: 0 };

  try {
    fs.mkdirSync(path.dirname(dosya), { recursive: true });
  } catch {}

  const gun = () => new Date(saat() + 3 * 36e5).toISOString().slice(0, 10); // Türkiye günü
  const bos = () => ({ gun: gun(), tuz: randomBytes(16).toString('hex'), toplam: 0, sayi: {} });
  let sayac = bos();
  try {
    const d = JSON.parse(fs.readFileSync(dosya, 'utf8'));
    if (d.gun === gun() && d.sayi && d.tuz) sayac = d;
  } catch {}

  const tazele = () => {
    if (sayac.gun !== gun()) sayac = bos();
  };

  let kirli = false;
  let zamanlayici = null;
  let yaziliyor = false;
  let yazNo = 0;
  let bitisBekleyenler = [];

  const calistirYaz = async () => {
    if (yaziliyor) return;
    yaziliyor = true;
    try {
      while (kirli) {
        if (zamanlayici) {
          clearTimeout(zamanlayici);
          zamanlayici = null;
        }
        kirli = false;
        const veri = JSON.stringify(sayac);
        const gecici = `${dosya}.${process.pid}.${++yazNo}.tmp`;
        try {
          await fs.promises.writeFile(gecici, veri, { mode: 0o600 });
          await fs.promises.rename(gecici, dosya);
        } catch (e) {
          console.error('sayaç yazılamadı', e.code || e.message);
          await fs.promises.unlink(gecici).catch(() => {});
        }
      }
    } finally {
      yaziliyor = false;
      const bekleyen = bitisBekleyenler;
      bitisBekleyenler = [];
      for (const ok of bekleyen) ok();
    }
  };

  const kaydet = () => {
    kirli = true;
    if (zamanlayici) return;
    zamanlayici = setTimeout(() => {
      zamanlayici = null;
      calistirYaz();
    }, kaydetGecikme);
    zamanlayici.unref();
  };

  const kaydetSimdi = () => {
    if (zamanlayici) {
      clearTimeout(zamanlayici);
      zamanlayici = null;
    }
    if (!kirli && !yaziliyor) return Promise.resolve();
    const p = new Promise((ok) => bitisBekleyenler.push(ok));
    if (!yaziliyor) calistirYaz();
    return p;
  };

  const kaydetSync = () => {
    if (zamanlayici) {
      clearTimeout(zamanlayici);
      zamanlayici = null;
    }
    if (!kirli) return;
    kirli = false;
    const gecici = `${dosya}.${process.pid}.${++yazNo}.tmp`;
    try {
      fs.writeFileSync(gecici, JSON.stringify(sayac), { mode: 0o600 });
      fs.renameSync(gecici, dosya);
    } catch (e) {
      console.error('sayaç yazılamadı', e.code || e.message);
      try {
        fs.unlinkSync(gecici);
      } catch {}
    }
  };

  const oturumTuz = randomBytes(16).toString('hex');
  const ozet = (x) => createHash('sha256').update(sayac.tuz + x).digest('hex').slice(0, 24);
  const oturumOzet = (x) => createHash('sha256').update(oturumTuz + x).digest('hex').slice(0, 24);
  const kullanilan = (k) => sayac.sayi[k] || 0;
  const ekle = (k, n) => {
    sayac.sayi[k] = Math.max(0, kullanilan(k) + n);
  };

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
  const hata = (r, kod, neden, ek) => json(r, kod, { neden, error: MESAJ[neden], ...ek });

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
  const uyandirmaZamani = new Map();
  const uyandirmaTemizle = (simdi) => {
    for (const [k, t] of uyandirmaZamani) {
      if (simdi - t >= uyandirAralik) uyandirmaZamani.delete(k);
      else break;
    }
    while (uyandirmaZamani.size >= uyandirMax) {
      const ilk = uyandirmaZamani.keys().next().value;
      if (ilk === undefined) break;
      uyandirmaZamani.delete(ilk);
    }
  };

  let durumBellek = { an: 0, acik: false, surum: null };
  const modelDurumu = () =>
    new Promise((ok) => {
      if (saat() - durumBellek.an < 15000) return ok(durumBellek);
      const bitir = (acik, surum) => ok((durumBellek = { an: saat(), acik, surum }));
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

  const sunucu = http.createServer(async (q, r) => {
    try {
      const yol = new URL(q.url, 'http://x').pathname;
      tazele();
      const cihaz = String(q.headers['x-device-id'] || '');
      const xffVar = Boolean(String(q.headers['x-forwarded-for'] || '').split(',').pop().trim());
      const soketIp = ipv4Indirge(q.socket.remoteAddress);
      const xffEksik = !xffVar && (soketIp === '127.0.0.1' || soketIp === '::1');
      const ip = adres(q.headers, q.socket.remoteAddress, { saat, uyar, xffDurum, xffUyariAralik });
      const cihazNorm = UUID_RE.test(cihaz) ? cihaz.toLowerCase() : null;
      const a = 'a' + ozet(ip);
      const c = cihazNorm ? 'c' + ozet(cihazNorm) : null;

      if (yol === '/durum' && q.method === 'GET') {
        const d = await modelDurumu();
        tazele();
        const guncelA = 'a' + ozet(ip);
        const guncelC = cihazNorm ? 'c' + ozet(cihazNorm) : null;
        const yanit = { acik: d.acik, surum: d.surum, hak: HAK, kalan: guncelC ? kalan(guncelC, guncelA) : 0 };
        if (xffEksik) yanit.uyari = 'x-forwarded-for-eksik';
        return json(r, 200, yanit);
      }
      // Kullanıcı görsel kipini açtı: kart eğitimdeyse çizim sunucusu şimdiden uyansın. Hakkı biten uyandıramaz.
      if (yol === '/uyandir' && q.method === 'POST' && c && /^application\/json/.test(q.headers['content-type'] || '')) {
        q.resume();
        const simdi = saat();
        uyandirmaTemizle(simdi);
        const agKovasi = oturumOzet(ip);
        const onceki = uyandirmaZamani.get(agKovasi) || 0;
        if (kalan(c, a) > 0 && simdi - onceki >= uyandirAralik) {
          uyandirmaZamani.delete(agKovasi);
          uyandirmaZamani.set(agKovasi, simdi);
          http.get({ ...MODEL, path: '/uyandir', timeout: 4000 }, (y) => y.resume()).on('error', () => {}).on('timeout', function () { this.destroy(); });
        }
        return json(r, 202, {});
      }
      if (yol !== '/ciz' || q.method !== 'POST') return json(r, 404, {});
      // JSON başlığı ve cihaz kodu başka sitelerin sayfasından gönderilemez (tarayıcı önce izin sorar, izin vermiyoruz)
      if (!cihazNorm || !/^application\/json/.test(q.headers['content-type'] || '')) return hata(r, 400, 'bilinmiyor');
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

      // Gövde okunduktan sonra günü ve anahtarları tazele; hak kontrolü ile düşümü tek adımda yap
      tazele();
      const gunu = sayac.gun;
      const isA = 'a' + ozet(ip);
      const isC = 'c' + ozet(cihazNorm);
      const isOturumC = oturumOzet(cihazNorm);
      if (suren?.oturumC === isOturumC || sira.some((x) => x.oturumC === isOturumC)) return hata(r, 429, 'suruyor');
      if (kullanilan(isC) >= HAK) return hata(r, 429, 'hak', { kalan: 0 });
      if (kullanilan(isA) >= ADRES_HAK) return hata(r, 429, 'adres', { kalan: 0 });
      if (sayac.toplam >= GUNLUK) return hata(r, 429, 'dolu', { kalan: 0 });
      if (sira.length >= SIRA) return hata(r, 503, 'kalabalik');

      // Hak baştan düşülür (aynı anda gelen istekler sınırı aşmasın), çizim çıkmazsa geri verilir
      ekle(isC, 1);
      ekle(isA, 1);
      sayac.toplam++;
      const guncelKalan = () => {
        tazele();
        return kalan('c' + ozet(cihazNorm), 'a' + ozet(ip));
      };
      let bitti = false;
      let kapandi = false;
      let vazgecti = false;
      let m = null;
      const is = {
        oturumC: isOturumC,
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
          o.kalan = guncelKalan();
        }
        is.yaz(o);
      };
      let kapali = false;
      const son = (neden) => {
        if (kapali) return;
        kapali = true;
        // Çizim başladıktan sonra vazgeçilirse hak geri gelmez: yoksa başlat-durdur ile kart boşuna çalıştırılabilir.
        // İş başlarken alınan gün değeriyle iade kararı verilir; gece yarısı geçtiyse yeni günün sayacı bozulmaz.
        if (!bitti && !vazgecti && gunu === sayac.gun) {
          ekle(isC, -1);
          ekle(isA, -1);
          sayac.toplam = Math.max(0, sayac.toplam - 1);
        }
        tazele();
        kaydet();
        if (neden) is.yaz({ tur: 'hata', neden, mesaj: MESAJ[neden], kalan: guncelKalan() });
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

  // Uzun sırada ara sunucular bağlantıyı koparmasın; eski uyandırma kayıtlarını da temizle
  const kalpAtisi = setInterval(() => {
    [suren, ...sira].forEach((x) => x?.yaz({ tur: 'bekle' }));
    uyandirmaTemizle(saat());
  }, 15000);
  kalpAtisi.unref();

  let kapatildi = false;
  const kapat = async () => {
    if (kapatildi) return;
    kapatildi = true;
    clearInterval(kalpAtisi);
    await kaydetSimdi();
    sunucu.closeAllConnections();
    if (sunucu.listening) {
      await new Promise((ok) => sunucu.close(() => ok()));
    }
  };
  sunucu.on('close', () => {
    clearInterval(kalpAtisi);
    kaydetSync();
  });

  return { sunucu, kaydetSimdi, kapat, dosya, uyandirmaZamani };
}

const anaMod = (() => {
  if (!process.argv[1]) return false;
  try {
    return fs.realpathSync(process.argv[1]) === fs.realpathSync(fileURLToPath(import.meta.url));
  } catch {
    return path.resolve(process.argv[1]) === fileURLToPath(import.meta.url);
  }
})();

if (anaMod) {
  const KAPI = +(process.env.KAPI || 8100);
  const kapi = olusturSunucu();
  kapi.sunucu.listen(KAPI, '127.0.0.1', () => console.log('Ebruli kapısı hazır', kapi.sunucu.address().port));
  for (const sinyal of ['SIGTERM', 'SIGINT']) {
    process.on(sinyal, () => {
      kapi.kapat().finally(() => process.exit(0));
    });
  }
}
