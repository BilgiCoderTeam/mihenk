// kisiler.txt'i üretir: node kisiler.mjs liste1.csv liste2.csv (Wikidata Query Service çıktısı, CC0; 1850'den sonra doğanlar)
import fs from 'node:fs';
import { sade } from './suzgec.mjs';
const EK = ['mustafa kemal', 'kemal ataturk', 'recep tayyip', 'donald trump', 'devlet bahceli', 'ozgur ozel', 'ekrem imamoglu', 'mansur yavas', 'abdullah ocalan', 'fethullah gulen', 'adolf hitler', 'cristiano ronaldo', 'lionel messi', 'arda guler', 'baris manco', 'cem karaca', 'kenan yildiz', 'hakan fidan'];
const s = new Set(EK);
for (const f of process.argv.slice(2))
  for (const x of fs.readFileSync(f, 'utf8').split(/\r?\n/).slice(1)) {
    const ad = sade(x.replace(/^"|"$/g, '').replace(/\(.*?\)/g, ''));
    const n = ad.split(' ');
    if (n.length >= 2 && n.length <= 4 && ad.length >= 7) s.add(ad);
  }
fs.writeFileSync(new URL('./kisiler.txt', import.meta.url), [...s].sort().join('\n') + '\n');
console.log(s.size);
