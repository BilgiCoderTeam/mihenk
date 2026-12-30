import { fetch } from 'expo/fetch';
import { ApiError } from './api';
import { EBRULI_BASE } from './config';

/** Ebruli: Türkçe istekten görsel çizen modelimiz. Günlük hak sunucuda sayılır. */
export const EBRULI = 'ebruli';
export type Bicim = 'kare' | 'dikey' | 'yatay';
export const BICIMLER: { id: Bicim; ad: string; w: number; h: number }[] = [
  { id: 'kare', ad: 'Kare', w: 1024, h: 1024 },
  { id: 'dikey', ad: 'Dikey', w: 896, h: 1152 },
  { id: 'yatay', ad: 'Yatay', w: 1152, h: 896 },
];
export const oran = (b: Bicim | undefined) => {
  const x = BICIMLER.find((y) => y.id === b) ?? BICIMLER[0];
  return x.w / x.h;
};
export type EbruliDurum = { acik: boolean; kalan: number; hak: number; surum: string | null };
/** Mesajla birlikte saklanan çizim bilgisi */
export type CizimBilgi = { bicim: Bicim; surum: string | null };

/** null: hizmet yok, düğme gösterilmez */
export async function ebruliDurum(deviceId: string): Promise<EbruliDurum | null> {
  try {
    const r = await fetch(`${EBRULI_BASE}/durum`, { headers: { 'X-Device-Id': deviceId } });
    if (!r.ok) return null;
    const d = (await r.json()) as EbruliDurum;
    return typeof d?.hak === 'number' && typeof d.kalan === 'number' ? d : null;
  } catch {
    return null;
  }
}

/** Düğmeye basılınca: kart o sırada ders çalışıyorsa çizim sunucusu, kullanıcı yazarken açılmaya başlar. */
export function ebruliUyandir(deviceId: string) {
  fetch(`${EBRULI_BASE}/uyandir`, { method: 'POST', headers: { 'Content-Type': 'application/json', 'X-Device-Id': deviceId }, body: '{}' }).catch(() => {});
}

type Olaylar = { onDurum: (s: string) => void; onOnizleme: (dataUri: string) => void; onKalan: (n: number) => void };

/** Çizer ve PNG'yi base64 olarak döner; durdurulursa null. */
export async function ciz(istek: string, bicim: Bicim, deviceId: string, o: Olaylar, signal: AbortSignal): Promise<{ png: string; surum: string | null } | null> {
  let r;
  try {
    r = await fetch(`${EBRULI_BASE}/ciz`, {
      method: 'POST',
      headers: { 'Content-Type': 'application/json', 'X-Device-Id': deviceId },
      body: JSON.stringify({ istek, bicim }),
      signal,
    });
  } catch {
    if (signal.aborted) return null;
    throw new ApiError('İnternet bağlantısı yok ya da Ebruli’ye ulaşılamıyor.');
  }
  if (!r.ok || !r.body) {
    let j: { error?: string; neden?: string; kalan?: number } = {};
    try {
      j = (await r.json()) as typeof j;
    } catch {}
    if (typeof j.kalan === 'number') o.onKalan(j.kalan);
    throw new ApiError(j.error ?? 'Ebruli şu an kapalı. Biraz sonra yeniden deneyin.', j.neden);
  }
  let sonuc: { png: string; surum: string | null } | null = null;
  const satir = (s: string) => {
    let d: any;
    try {
      d = JSON.parse(s);
    } catch {
      return;
    }
    if (typeof d.kalan === 'number') o.onKalan(d.kalan);
    switch (d.tur) {
      case 'sira': o.onDurum(d.onunde > 0 ? `Sırada, önünüzde ${d.onunde} çizim var` : 'Sıra sizde'); break;
      case 'uyaniyor': o.onDurum('Ebruli uyanıyor, bir dakika kadar sürer'); break;
      case 'anliyor': o.onDurum('İsteğiniz okunuyor'); break;
      case 'anladi': o.onDurum('Boyalar hazırlanıyor'); break;
      case 'adim':
        o.onDurum('Çiziliyor');
        if (d.resim) o.onOnizleme(`data:image/jpeg;base64,${d.resim}`);
        break;
      case 'okuyor': o.onDurum('Yazılar denetleniyor'); break;
      case 'hata': throw new ApiError(String(d.mesaj || 'Çizim yapılamadı.'), d.neden);
      case 'bitti': if (d.dosya) sonuc = { png: String(d.dosya), surum: d.surum ? String(d.surum) : null }; break;
    }
  };
  const reader = r.body.getReader();
  const decoder = new TextDecoder();
  // Son satır birkaç MB: parçalar dizide toplanır, her parçada baştan aranmaz
  let parca: string[] = [];
  try {
    while (true) {
      const { done, value } = await reader.read();
      if (done) break;
      const l = decoder.decode(value, { stream: true }).split('\n');
      for (let i = 0; i < l.length - 1; i++) {
        parca.push(l[i]);
        const s = parca.join('');
        parca = [];
        if (s.trim()) satir(s);
      }
      parca.push(l[l.length - 1]);
    }
  } catch (e) {
    if (signal.aborted) return null;
    if (e instanceof ApiError) throw e;
    throw new ApiError('Bağlantı yarıda kesildi.');
  }
  if (!sonuc && !signal.aborted) throw new ApiError('Çizim tamamlanmadan bağlantı kapandı.');
  return sonuc;
}
