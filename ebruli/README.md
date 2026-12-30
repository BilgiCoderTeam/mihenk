# Ebruli kapısı

Mihenk'teki "ebruli" düğmesinin sunucu tarafı. Herkese açık görsel çizimini Ebruli'nin model sunucusuna aktarır.

- Cihaz başına günde 5 çizim, aynı ağdan 15, herkese birden 1.000 (`HAK`, `ADRES_HAK`, `GUNLUK`). Çizim çıkmazsa hak geri verilir; başladıktan sonra vazgeçilirse verilmez.
- Modele aynı anda tek iş gider: Ebruli Atölye'deki ekip en çok bir çizim bekler.
- Tarif ve görsel kaydedilmez. Yalnız günün sayaçları, geri çevrilemeyen özetlerle tutulur.
- Tanınmış gerçek kişiler çizilmez (`suzgec.mjs`, `kisiler.txt`: Wikidata, CC0). Kaba bir önlemdir.
- `GET /durum`, `POST /ciz` (`{istek, bicim}`; yanıt satır satır JSON). Sınama: `node --test server.test.mjs`.

Kurulum: dosyalar `/opt/mihenk-ebruli`, servis `mihenk-ebruli.service` (127.0.0.1:8100). Caddy'de `mihenkai.com.tr` ve `bilge.bilgicoderteam.tr` için `handle_path /ebruli/*` → 8100 (`flush_interval -1`).
Servis kapalıysa düğme uygulamada hiç görünmez.
