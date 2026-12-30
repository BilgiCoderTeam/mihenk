// Uygulamanın konuştuğu sunucu. API anahtarları burada değil, sunucuda durur.
export const API_BASE = process.env.EXPO_PUBLIC_API_BASE ?? 'https://bilge.bilgicoderteam.tr';

export const LINKS = {
  privacy: 'https://mihenkai.com.tr/gizlilik',
  kvkk: 'https://mihenkai.com.tr/kvkk',
  terms: 'https://mihenkai.com.tr/kosullar',
  site: 'https://hkyazilim.com.tr',
};

// Ses servisi (konuşmayı yazıya çevirme ve seslendirme). Sunucuda Caddy /ses/* yolunu 127.0.0.1:8091'e iletir.
/** Bizim sunucuda işlemcide çalışan modeller (Kıvılcım, Ersa, Cisimcik, Vorn, Kumru, ufakzeka-2) */
export const LLM_BASE = process.env.EXPO_PUBLIC_LLM_BASE ?? 'https://bilge.bilgicoderteam.tr/llm';
/** Ebruli görsel çizimi (Caddy /ebruli/* yolunu 127.0.0.1:8100'e iletir) */
export const EBRULI_BASE = process.env.EXPO_PUBLIC_EBRULI_BASE ?? 'https://bilge.bilgicoderteam.tr/ebruli';
export const VOICE_BASE = process.env.EXPO_PUBLIC_VOICE_BASE ?? 'https://bilge.bilgicoderteam.tr/ses';
