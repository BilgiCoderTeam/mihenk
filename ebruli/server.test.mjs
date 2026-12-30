import test from 'node:test';
import assert from 'node:assert/strict';
import http from 'node:http';
import fs from 'node:fs';
import os from 'node:os';
import path from 'node:path';
import { randomUUID } from 'node:crypto';

let uyandi = 0;
let ayni = 0;
let enCok = 0;
let sayi = 0;
let kip = 'iyi';
let bekle = 20;
const model = http.createServer((q, r) => {
  if (q.url === '/uyandir') uyandi++;
  if (q.method === 'GET') return r.end(JSON.stringify({ hazir: true, surum: '2.5.0' }));
  sayi++;
  enCok = Math.max(enCok, ++ayni);
  let bitti = false;
  const cik = () => !bitti && ((bitti = true), ayni--);
  r.on('close', cik);
  q.resume();
  r.writeHead(200);
  r.write('{"tur":"anliyor"}\n{"tur":"anladi","tarif":"bir çay"}\n');
  setTimeout(() => {
    r.end(kip === 'iyi' ? '{"tur":"bitti","dosya":"AAAA","surum":"2.5.0"}\n' : '{"tur":"hata","neden":"uygunsuz"}\n');
    cik();
  }, bekle);
});
await new Promise((ok) => model.listen(0, '127.0.0.1', ok));
process.env.MODEL = String(model.address().port);
process.env.KAPI = '18100';
process.env.STATE_DIRECTORY = fs.mkdtempSync(path.join(os.tmpdir(), 'ebruli-'));
const { sunucu, adres } = await import('./server.mjs');
if (!sunucu.listening) await new Promise((ok) => sunucu.once('listening', ok));
test.after(() => {
  sunucu.closeAllConnections();
  sunucu.close();
  model.closeAllConnections();
  model.close();
});

const U = 'http://127.0.0.1:18100';
const ciz = async (cihaz, ip, istek = 'ince belli bardakta çay', signal) => {
  const r = await fetch(U + '/ciz', { method: 'POST', signal, headers: { 'Content-Type': 'application/json', 'X-Device-Id': cihaz, 'X-Forwarded-For': ip }, body: JSON.stringify({ istek, bicim: 'kare' }) });
  const s = (await r.text()).trim().split('\n').map((x) => JSON.parse(x));
  return { kod: r.status, son: s.at(-1) };
};
const kalan = async (cihaz, ip) => (await (await fetch(U + '/durum', { headers: { 'X-Device-Id': cihaz, 'X-Forwarded-For': ip } })).json()).kalan;

test('cihaz başına günde 5 çizim', async () => {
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
test('cihaz kodu değiştirilse de ağ sınırı 15', async () => {
  for (let i = 0; i < 15; i++) assert.equal((await ciz(randomUUID(), '10.0.0.2')).kod, 200);
  assert.equal((await ciz(randomUUID(), '10.0.0.2')).son.neden, 'adres');
});
test('çizim çıkmazsa hak geri gelir', async () => {
  const c = randomUUID();
  kip = 'kotu';
  assert.equal((await ciz(c, '10.0.0.3')).son.neden, 'uygunsuz');
  kip = 'iyi';
  assert.equal(await kalan(c, '10.0.0.3'), 5);
});
test('çizim başladıktan sonra vazgeçen hakkı geri alamaz', async () => {
  const c = randomUUID();
  bekle = 300;
  const ac = new AbortController();
  setTimeout(() => ac.abort(), 100);
  await assert.rejects(ciz(c, '10.0.0.4', 'çay', ac.signal));
  bekle = 20;
  await new Promise((ok) => setTimeout(ok, 50));
  assert.equal(await kalan(c, '10.0.0.4'), 4);
});
test('modele aynı anda tek iş gider, hepsi biter', async () => {
  enCok = 0;
  const l = await Promise.all(Array.from({ length: 8 }, (_, i) => ciz(randomUUID(), `10.0.1.${i}`)));
  assert.ok(l.every((x) => x.son.tur === 'bitti'));
  assert.equal(enCok, 1);
});
test('gerçek kişi modele hiç gitmez', async () => {
  const n = sayi;
  assert.equal((await ciz(randomUUID(), '10.0.0.5', 'Barış Manço sahnede')).son.neden, 'kisi');
  assert.equal(sayi, n);
});
test('düğmeye basınca model uyandırılır, hakkı biten uyandıramaz', async () => {
  const iste = (c, ip) => fetch(U + '/uyandir', { method: 'POST', body: '{}', headers: { 'Content-Type': 'application/json', 'X-Device-Id': c, 'X-Forwarded-For': ip } });
  assert.equal((await iste(randomUUID(), '10.0.0.2')).status, 202); // ağın hakkı yukarıda bitti
  await new Promise((ok) => setTimeout(ok, 60));
  assert.equal(uyandi, 0);
  assert.equal((await iste(randomUUID(), '10.0.0.7')).status, 202);
  await new Promise((ok) => setTimeout(ok, 60));
  assert.equal(uyandi, 1);
});
test('bozuk istek reddedilir', async () => {
  assert.equal((await ciz('kod', '10.0.0.6')).kod, 400);
  assert.equal((await ciz(randomUUID(), '10.0.0.6', '')).kod, 400);
  assert.equal((await ciz(randomUUID(), '10.0.0.6', 'a'.repeat(501))).kod, 400);
});
test('Cloudflare başlığı yalnız Cloudflare’den gelince geçerli', () => {
  assert.equal(adres({ 'x-forwarded-for': '9.9.9.9', 'cf-connecting-ip': '1.2.3.4' }), '9.9.9.9');
  assert.equal(adres({ 'x-forwarded-for': '172.64.1.1', 'cf-connecting-ip': '1.2.3.4' }), '1.2.3.4');
  assert.equal(adres({ 'x-forwarded-for': '172.64.1.1', 'cf-connecting-ip': '2001:db8::1' }), adres({ 'x-forwarded-for': '2001:db8:0:0:ffff::9' }));
});
