// Tarayıcı sürümü sunucuyla aynı adresten konuşur (Caddy ilgili servise iletir): başka alan adına istek gitmez.
export const API_BASE = process.env.EXPO_PUBLIC_API_BASE ?? '';
export const LINKS = { privacy: 'https://mihenkai.com.tr/gizlilik', kvkk: 'https://mihenkai.com.tr/kvkk', terms: 'https://mihenkai.com.tr/kosullar', site: 'https://hkyazilim.com.tr' };
export const LLM_BASE = process.env.EXPO_PUBLIC_LLM_BASE ?? '/llm';
export const EBRULI_BASE = process.env.EXPO_PUBLIC_EBRULI_BASE ?? '/ebruli';
export const VOICE_BASE = process.env.EXPO_PUBLIC_VOICE_BASE ?? '/ses';
