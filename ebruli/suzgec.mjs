// Gerçek kişi süzgeci: herkese açık çizimde tanınmış kişilerin görseli yapılmaz (kisiler.txt: Wikidata, CC0).
// Kaba bir önlemdir, tam güvence değildir: listede olmayan ya da yanlış yazılan ad geçebilir.
import fs from 'node:fs';

const sade = (s) =>
  String(s || '')
    .toLocaleLowerCase('tr-TR')
    .replace(/['’`´][a-zçğıöşü]*/g, '') // Tarkan'ın -> tarkan
    .normalize('NFD')
    .replace(/[\u0300-\u036f]/g, '')
    .replace(/ı/g, 'i')
    .replace(/[^a-z0-9]+/g, ' ')
    .trim();

// Tek sözcükle anılanlar; günlük dilde başka anlamı olanlar (Can, Deniz, Tarkan'ın aksine) buraya yazılmaz
const TEK = new Set('ataturk erdogan tarkan ronaldo messi neymar mbappe trump putin biden obama hitler stalin zelenski netanyahu kilicdaroglu imamoglu bahceli ocalan gulen ladin mussolini rihanna beyonce shakira eminem maradona'.split(' '));
// "Atatürk Caddesi", "Barış Manço heykeli": kişi değil, yer
const YER = /^(cadde|bulvar|sokak|sokag|meydan|park|havaliman|havaalan|stad|kopru|baraj|universite|lise|okul|ilkokul|ortaokul|muze|kultur|mahalle|orman|heykel|bust|anit|vapur|hastane|kutuphane|evi$)/;

export const adlar = new Set();
try {
  for (const raw of fs.readFileSync(new URL('./kisiler.txt', import.meta.url), 'utf8').split(/\r?\n/)) {
    const s = raw.trim();
    if (s) adlar.add(s);
  }
} catch (e) {
  console.error('kisiler.txt okunamadı', e.code);
}

export function gercekKisi(metin) {
  // Tırnak içi görsele yazılacak yazıdır ("Ahmet Yılmaz" tabelası): orada yalnız kısa listeye bakılır
  const disi = String(metin || '').replace(/["“”«»][^"“”«»]*["“”«»]/g, ' , ');
  return ara(sade(disi), true) || ara(sade(metin), false);
}
function ara(s, liste) {
  const w = s.split(' ');
  for (let i = 0; i < w.length; i++)
    for (let n = 1; n <= 4 && i + n <= w.length; n++) {
      const ad = w.slice(i, i + n).join(' ');
      if ((n === 1 ? TEK.has(ad) : liste && adlar.has(ad)) && !YER.test(w[i + n] || '')) return true;
    }
  return false;
}
export { sade };
