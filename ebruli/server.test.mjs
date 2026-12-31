import test from 'node:test';
import assert from 'node:assert/strict';
import http from 'node:http';
import fs from 'node:fs';
import os from 'node:os';
import path from 'node:path';
import { randomUUID } from 'node:crypto';
import { olusturSunucu, adres } from './server.mjs';
import { gercekKisi, adlariOku, adlar } from './suzgec.mjs';

async function ortamKur(t, ayar = {}) {
  const durum = {
    uyandi: 0,
    ayni: 0,
    enCok: 0,
    sayi: 0,
    kip: 'iyi',
    bekle: 20,
    onCiz: null,
  };
  const model = http.createServer((q, r) => {
    if (q.url === '/uyandir') durum.uyandi++;
    if (q.method === 'GET') return r.end(JSON.stringify({ hazir: true, surum: '2.5.0' }));
    durum.sayi++;
    durum.enCok = Math.max(durum.enCok, ++durum.ayni);
    let bitti = false;
    const cik = () => !bitti && ((bitti = true), durum.ayni--);
    r.on('close', cik);
    q.resume();
    r.writeHead(200);
    r.write('{"tur":"anliyor"}\n{"tur":"anladi","tarif":"bir çay"}\n');
    const isKipi = durum.kip;
    const bitir = () => {
      if (durum.onCiz) durum.onCiz();
      r.end(isKipi === 'iyi' ? '{"tur":"bitti","dosya":"AAAA","surum":"2.5.0"}\n' : '{"tur":"hata","neden":"uygunsuz"}\n');
      cik();
    };
    setTimeout(bitir, durum.bekle);
  });
  await new Promise((ok) => model.listen(0, '127.0.0.1', ok));

  const durumDizini = ayar.durumDizini || fs.mkdtempSync(path.join(os.tmpdir(), 'ebruli-test-'));
  const temizleDizin = !ayar.durumDizini;
  const kapi = olusturSunucu({
    model: { host: '127.0.0.1', port: model.address().port },
    durumDizini,
    kaydetGecikme: 20,
    ...ayar,
  });
  await new Promise((ok) => kapi.sunucu.listen(0, '127.0.0.1', ok));
  const U = `http://127.0.0.1:${kapi.sunucu.address().port}`;

  t.after(async () => {
    await kapi.kapat();
    model.closeAllConnections();
    if (model.listening) await new Promise((ok) => model.close(() => ok()));
    if (temizleDizin) fs.rmSync(durumDizini, { recursive: true, force: true });
  });

  const ciz = async (cihaz, ip, istek = 'ince belli bardakta çay', signal) => {
    const headers = { 'Content-Type': 'application/json', 'X-Device-Id': cihaz };
    if (ip !== undefined) headers['X-Forwarded-For'] = ip;
    const r = await fetch(U + '/ciz', { method: 'POST', signal, headers, body: JSON.stringify({ istek, bicim: 'kare' }) });
    const s = (await r.text()).trim().split('\n').map((x) => JSON.parse(x));
    return { kod: r.status, son: s.at(-1) };
  };
  const durumOku = async (cihaz, ip) => {
    const headers = {};
    if (cihaz !== undefined) headers['X-Device-Id'] = cihaz;
    if (ip !== undefined) headers['X-Forwarded-For'] = ip;
    const r = await fetch(U + '/durum', { headers });
    return { kod: r.status, veri: await r.json() };
  };
  const kalan = async (cihaz, ip) => (await durumOku(cihaz, ip)).veri.kalan;

  return { U, kapi, model, durum, durumDizini, ciz, durumOku, kalan };
}

test('cihaz başına günde 5 çizim', async (t) => {
  const { ciz } = await ortamKur(t);
  const c = randomUUID();
  for (let i = 4; i >= 0; i--) {
    const x = await ciz(c, '10.0.0.1');
    assert.equal(x.son.tur, 'bitti');
    assert.equal(x.son.kalan, i);
  }
  const y = await ciz(c, '10.0.0.1');
  assert.equal(y.kod, 429);
  assert.equal(y.son.neden, 'hak');
});

test('cihaz kodu değiştirilse de ağ sınırı 15', async (t) => {
  const { ciz } = await ortamKur(t);
  for (let i = 0; i < 15; i++) assert.equal((await ciz(randomUUID(), '10.0.0.2')).kod, 200);
  assert.equal((await ciz(randomUUID(), '10.0.0.2')).son.neden, 'adres');
});

test('çizim çıkmazsa hak geri gelir', async (t) => {
  const { ciz, kalan, durum } = await ortamKur(t);
  const c = randomUUID();
  durum.kip = 'kotu';
  assert.equal((await ciz(c, '10.0.0.3')).son.neden, 'uygunsuz');
  durum.kip = 'iyi';
  assert.equal(await kalan(c, '10.0.0.3'), 5);
});

test('çizim başladıktan sonra vazgeçen hakkı geri alamaz', async (t) => {
  const { ciz, kalan, durum } = await ortamKur(t);
  const c = randomUUID();
  durum.bekle = 300;
  const ac = new AbortController();
  setTimeout(() => ac.abort(), 100);
  await assert.rejects(ciz(c, '10.0.0.4', 'çay', ac.signal));
  durum.bekle = 20;
  await new Promise((ok) => setTimeout(ok, 50));
  assert.equal(await kalan(c, '10.0.0.4'), 4);
});

test('modele aynı anda tek iş gider, hepsi biter', async (t) => {
  const { ciz, durum } = await ortamKur(t);
  const l = await Promise.all(Array.from({ length: 8 }, (_, i) => ciz(randomUUID(), `10.0.1.${i}`)));
  assert.ok(l.every((x) => x.son.tur === 'bitti'));
  assert.equal(durum.enCok, 1);
});

test('gerçek kişi modele hiç gitmez', async (t) => {
  const { ciz, durum } = await ortamKur(t);
  const n = durum.sayi;
  assert.equal((await ciz(randomUUID(), '10.0.0.5', 'Barış Manço sahnede')).son.neden, 'kisi');
  assert.equal(durum.sayi, n);
});

test('düğmeye basınca model uyandırılır, hakkı biten uyandıramaz', async (t) => {
  const { U, ciz, durum } = await ortamKur(t, { adresHak: 2, hak: 2 });
  const iste = (c, ip) => fetch(U + '/uyandir', { method: 'POST', body: '{}', headers: { 'Content-Type': 'application/json', 'X-Device-Id': c, 'X-Forwarded-For': ip } });
  // Bu test kendi ağının hakkını kendi tüketir (tek başına çalıştırılınca da geçer)
  assert.equal((await ciz(randomUUID(), '10.0.0.2')).kod, 200);
  assert.equal((await ciz(randomUUID(), '10.0.0.2')).kod, 200);
  assert.equal((await iste(randomUUID(), '10.0.0.2')).status, 202);
  await new Promise((ok) => setTimeout(ok, 60));
  assert.equal(durum.uyandi, 0);
  assert.equal((await iste(randomUUID(), '10.0.0.7')).status, 202);
  await new Promise((ok) => setTimeout(ok, 60));
  assert.equal(durum.uyandi, 1);
});

test('bozuk istek reddedilir', async (t) => {
  const { ciz } = await ortamKur(t);
  assert.equal((await ciz('kod', '10.0.0.6')).kod, 400);
  assert.equal((await ciz(randomUUID(), '10.0.0.6', '')).kod, 400);
  assert.equal((await ciz(randomUUID(), '10.0.0.6', 'a'.repeat(501))).kod, 400);
});

test('Cloudflare başlığı yalnız Cloudflare’den gelince geçerli', () => {
  assert.equal(adres({ 'x-forwarded-for': '9.9.9.9', 'cf-connecting-ip': '1.2.3.4' }), '9.9.9.9');
  assert.equal(adres({ 'x-forwarded-for': '172.64.1.1', 'cf-connecting-ip': '1.2.3.4' }), '1.2.3.4');
  assert.equal(adres({ 'x-forwarded-for': '172.64.1.1', 'cf-connecting-ip': '2001:db8::1' }), adres({ 'x-forwarded-for': '2001:db8:0:0:ffff::9' }));
});

test('P0: kisiler.txt satırları CRLF, boşluk ve büyük harfle doğru okunur', () => {
  const k = adlariOku('Baris Manco\r\n  KEMAL ATATURK  \r\n\n  Ahmet Kaya\n');
  assert.equal(k.size, 3);
  assert.ok(k.has('baris manco'));
  assert.ok(k.has('kemal ataturk'));
  assert.ok(k.has('ahmet kaya'));
  assert.ok(adlar.has('baris manco'));
});

test('P1: ::ffff: önekli IPv4-mapped IPv6 adresleri IPv4’e indirgenir', async (t) => {
  assert.equal(adres({ 'x-forwarded-for': '::ffff:1.2.3.4' }), '1.2.3.4');
  assert.equal(adres({ 'x-forwarded-for': '::ffff:5.6.7.8' }), '5.6.7.8');
  assert.notEqual(adres({ 'x-forwarded-for': '::ffff:1.2.3.4' }), adres({ 'x-forwarded-for': '::ffff:5.6.7.8' }));
  assert.equal(adres({ 'x-forwarded-for': '::FFFF:10.20.30.40' }), '10.20.30.40');
  assert.equal(adres({}, '::ffff:9.8.7.6'), '9.8.7.6');
  assert.equal(adres({ 'x-forwarded-for': '::ffff:172.64.1.1', 'cf-connecting-ip': '::ffff:4.3.2.1' }), '4.3.2.1');

  // İki farklı ::ffff: IPv4 adresi aynı ağ kovasına düşmemeli
  const { ciz } = await ortamKur(t, { adresHak: 1, hak: 5 });
  assert.equal((await ciz(randomUUID(), '::ffff:1.2.3.4')).kod, 200);
  assert.equal((await ciz(randomUUID(), '::ffff:1.2.3.4')).son.neden, 'adres');
  assert.equal((await ciz(randomUUID(), '::ffff:5.6.7.8')).kod, 200);
});

test('P1: yerel komşudan X-Forwarded-For gelmezse seyrek uyarı yazar ve /durum sinyali verir', async (t) => {
  const uyarilar = [];
  let simdi = 1_700_000_000_000;
  const { durumOku } = await ortamKur(t, {
    saat: () => simdi,
    uyar: (m) => uyarilar.push(m),
    xffUyariAralik: 60_000,
  });

  const c = randomUUID();
  const ilk = await durumOku(c, undefined);
  assert.equal(ilk.kod, 200);
  assert.equal(ilk.veri.acik, true);
  assert.equal(ilk.veri.hak, 5);
  assert.equal(ilk.veri.kalan, 5);
  assert.equal(ilk.veri.uyari, 'x-forwarded-for-eksik');
  assert.equal(uyarilar.length, 1);

  // Aynı pencerede ikinci istek uyarıyı tekrar spamlemez
  const ikinci = await durumOku(c, undefined);
  assert.equal(ikinci.veri.uyari, 'x-forwarded-for-eksik');
  assert.equal(uyarilar.length, 1);

  // Süre geçince tekrar uyarır
  simdi += 61_000;
  await durumOku(c, undefined);
  assert.equal(uyarilar.length, 2);

  // X-Forwarded-For varsa mevcut istemci yanıtında uyari alanı olmaz
  const normal = await durumOku(c, '203.0.113.5');
  assert.equal(normal.kod, 200);
  assert.equal(normal.veri.uyari, undefined);
  assert.equal(uyarilar.length, 2);

  // ::1 yerel komşusu için de uyarı tetiklenir
  const v6Uyari = [];
  adres({}, '::1', { saat: () => simdi, uyar: (m) => v6Uyari.push(m), xffDurum: { son: 0 } });
  assert.equal(v6Uyari.length, 1);
});

test('P2: YER süzgeci çekimli kelimelerle gerçek kişiyi kaçırmaz, yer ve heykelleri korur', () => {
  // Gerçek kişiler çekimli yer/sıfat kelimeleriyle gizlenememeli
  assert.equal(gercekKisi('Messi parkta'), true);
  assert.equal(gercekKisi('Messi müzede'), true);
  assert.equal(gercekKisi('Messi kültürlü'), true);
  assert.equal(gercekKisi('Atatürk kültürlü bir lider'), true);
  assert.equal(gercekKisi('Ronaldo heykeltraş'), true);
  assert.equal(gercekKisi('Tarkan okulda şarkı söylüyor'), true);
  assert.equal(gercekKisi('Messi evinde çay içiyor'), true);
  assert.equal(gercekKisi('Messi havalimanında bekliyor'), true);
  assert.equal(gercekKisi('Messi stadyumda koşuyor'), true);
  assert.equal(gercekKisi('Barış Manço parkta gitar çalıyor'), true);
  assert.equal(gercekKisi('Erdoğan meydan okuyor'), true);
  assert.equal(gercekKisi('Messi sokak futbolu'), true);

  // Gerçek yer, anıt ve heykel kalıpları korunmalı
  assert.equal(gercekKisi('Atatürk Caddesi'), false);
  assert.equal(gercekKisi("Atatürk Caddesi'nde sonbahar"), false);
  assert.equal(gercekKisi('Ronaldo heykeli'), false);
  assert.equal(gercekKisi('Barış Manço heykeli'), false);
  assert.equal(gercekKisi('Atatürk Parkı'), false);
  assert.equal(gercekKisi('Atatürk Müzesi'), false);
  assert.equal(gercekKisi('Atatürk Kültür Merkezi'), false);
  assert.equal(gercekKisi('Atatürk Stadyumu'), false);
  assert.equal(gercekKisi('Atatürk Havalimanı'), false);
  assert.equal(gercekKisi("Atatürk Havalimanı'nda uçak"), false);
  assert.equal(gercekKisi('Barış Manço Evi'), false);
  assert.equal(gercekKisi('Atatürk büstü'), false);
  assert.equal(gercekKisi('Atatürk Anıtı'), false);
});

test('P2: /uyandir hız sınırı IP/ağ kovası başınadır ve eski kayıtlar temizlenir', async (t) => {
  let simdi = 1_700_000_000_000;
  const { U, kapi, durum } = await ortamKur(t, {
    saat: () => simdi,
    uyandirAralik: 5000,
    uyandirMax: 3,
  });
  const iste = (ip) => fetch(U + '/uyandir', { method: 'POST', body: '{}', headers: { 'Content-Type': 'application/json', 'X-Device-Id': randomUUID(), 'X-Forwarded-For': ip } });

  // IP A ilk kez uyandırır
  assert.equal((await iste('10.1.0.1')).status, 202);
  await new Promise((ok) => setTimeout(ok, 40));
  assert.equal(durum.uyandi, 1);

  // IP A 5 sn içinde tekrar uyandıramaz
  assert.equal((await iste('10.1.0.1')).status, 202);
  await new Promise((ok) => setTimeout(ok, 40));
  assert.equal(durum.uyandi, 1);

  // Farklı IP B hemen uyandırabilir (küresel kilit yok)
  assert.equal((await iste('10.1.0.2')).status, 202);
  await new Promise((ok) => setTimeout(ok, 40));
  assert.equal(durum.uyandi, 2);

  // Harita üst sınırı (uyandirMax=3) aşılmaz
  await iste('10.1.0.3');
  await iste('10.1.0.4');
  await new Promise((ok) => setTimeout(ok, 40));
  assert.ok(kapi.uyandirmaZamani.size <= 3);

  // Süre geçince eski kayıtlar temizlenir ve IP A yeniden uyandırabilir
  simdi += 6000;
  await iste('10.1.0.1');
  await new Promise((ok) => setTimeout(ok, 40));
  assert.equal(kapi.uyandirmaZamani.size, 1);
  assert.equal(durum.uyandi, 5);
});

test('P2: cihaz kodu sıkı UUID biçimi ister, 36 tire veya bozuk kod reddedilir', async (t) => {
  const { ciz, durumOku } = await ortamKur(t);
  const otuzAltiTire = '-'.repeat(36);
  const otuzAltiHarf = 'a'.repeat(36);
  const gecersizHex = '550e8400-e29b-41d4-a716-44665544000g';
  const gecerliBuyuk = '550E8400-E29B-41D4-A716-446655440000';

  assert.equal((await ciz(otuzAltiTire, '10.2.0.1')).kod, 400);
  assert.equal((await ciz(otuzAltiHarf, '10.2.0.1')).kod, 400);
  assert.equal((await ciz(gecersizHex, '10.2.0.1')).kod, 400);
  assert.equal((await durumOku(otuzAltiTire, '10.2.0.1')).veri.kalan, 0);

  const gecerli = await ciz(gecerliBuyuk, '10.2.0.1');
  assert.equal(gecerli.kod, 200);
  assert.equal(gecerli.son.tur, 'bitti');
  assert.equal(gecerli.son.kalan, 4);
});

test('P2: kaydet() yapılandırılabilir dizine atomik yazar, geçici dosya bırakmaz ve kapatmada boşaltır', async (t) => {
  const kok = fs.mkdtempSync(path.join(os.tmpdir(), 'ebruli-atomic-'));
  const altDizin = path.join(kok, 'durum');
  t.after(() => fs.rmSync(kok, { recursive: true, force: true }));

  const c = randomUUID();
  const ilk = await ortamKur(t, { durumDizini: altDizin, kaydetGecikme: 60_000 });
  assert.equal((await ilk.ciz(c, '10.3.0.1')).son.kalan, 4);

  // Debounce süresi dolmadan kapatıldığında atomik olarak diske yazılmalı
  await ilk.kapi.kapat();
  const dosyalar = fs.readdirSync(altDizin);
  assert.deepEqual(dosyalar, ['ebruli-sayac.json']);
  const stat = fs.statSync(path.join(altDizin, 'ebruli-sayac.json'));
  assert.equal(stat.mode & 0o777, 0o600);
  const kayit = JSON.parse(fs.readFileSync(path.join(altDizin, 'ebruli-sayac.json'), 'utf8'));
  assert.equal(kayit.toplam, 1);

  // Yeni sunucu aynı dizinden sayacı yükleyip kalan hakkı korumalı ve asenkron debounce ile güncelleyebilmeli
  const ikinci = await ortamKur(t, { durumDizini: altDizin, kaydetGecikme: 30 });
  assert.equal(await ikinci.kalan(c, '10.3.0.1'), 4);
  assert.equal((await ikinci.ciz(c, '10.3.0.1')).son.kalan, 3);
  await new Promise((ok) => setTimeout(ok, 100));
  assert.deepEqual(fs.readdirSync(altDizin), ['ebruli-sayac.json']);
  assert.equal(JSON.parse(fs.readFileSync(path.join(altDizin, 'ebruli-sayac.json'), 'utf8')).toplam, 2);
});

test('P3: gece yarısını geçen hata durumunda kullanıcı hakkını kaybetmez ve yeni gün sayacı bozulmaz', async (t) => {
  // 2026-06-01 23:59:55 UTC+3 = 2026-06-01T20:59:55Z
  let simdi = Date.parse('2026-06-01T20:59:55.000Z');
  const { ciz, kalan, durum } = await ortamKur(t, { saat: () => simdi });

  // Senaryo A: Başka istek gelmeden gece yarısı geçerken hata oluşur
  const c1 = randomUUID();
  for (let i = 0; i < 4; i++) assert.equal((await ciz(c1, '10.4.0.1')).son.tur, 'bitti');
  assert.equal(await kalan(c1, '10.4.0.1'), 1);

  durum.kip = 'kotu';
  durum.bekle = 40;
  durum.onCiz = () => {
    // 2026-06-02 00:00:05 UTC+3
    simdi = Date.parse('2026-06-01T21:00:05.000Z');
    durum.onCiz = null;
  };
  const hataYanit = await ciz(c1, '10.4.0.1');
  assert.equal(hataYanit.son.neden, 'uygunsuz');
  assert.equal(hataYanit.son.kalan, 5);
  assert.equal(await kalan(c1, '10.4.0.1'), 5);

  // Senaryo B: 2. günün 23:59:55'inde başlayan iş hata vermeden önce başka kullanıcı 3. günde çizim yapar
  // (gunluk=2 ile 3. günün toplam sayacının bozulmadığı doğrulanır)
  let simdi2 = Date.parse('2026-06-02T20:59:55.000Z');
  const o2 = await ortamKur(t, { saat: () => simdi2, gunluk: 2 });
  o2.durum.kip = 'kotu';
  o2.durum.bekle = 120;
  const c2 = randomUUID();
  const c3 = randomUUID();
  const c4 = randomUUID();
  const basarisizIs = o2.ciz(c2, '10.4.0.2');

  // Gece yarısı geçti (3. gün); c3 3. günün sayacını başlatır ve 1 hakkını düşer
  await new Promise((ok) => setTimeout(ok, 30));
  simdi2 = Date.parse('2026-06-02T21:00:05.000Z');
  o2.durum.kip = 'iyi';
  const c3Is = o2.ciz(c3, '10.4.0.3');

  // c2'nin 2. gün işi hata verse bile 3. günün sayacını (toplam=1) düşürmemeli
  const sonuc2 = await basarisizIs;
  assert.equal(sonuc2.son.neden, 'uygunsuz');
  const c3Son = await c3Is;
  assert.equal(c3Son.son.tur, 'bitti');

  // 3. günde c2'nin yeni gün hakkı bozulmamış, c3'ün 1 kullanımı da eksilmemiş olmalı (gunluk=2 -> kalan 1)
  assert.equal(await o2.kalan(c2, '10.4.0.2'), 1);
  assert.equal(await o2.kalan(c4, '10.4.0.4'), 1);
});
