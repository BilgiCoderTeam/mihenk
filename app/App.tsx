import { useCallback, useEffect, useMemo, useRef, useState, type ComponentRef, type ReactNode } from 'react';
import { AppState, FlatList, Keyboard, KeyboardAvoidingView, Platform, Pressable, ScrollView, StyleSheet, Text, useWindowDimensions, View } from 'react-native';
import Animated, { Extrapolation, interpolate, useAnimatedStyle, useSharedValue, withTiming } from 'react-native-reanimated';
import { GestureHandlerRootView } from 'react-native-gesture-handler';
import { SafeAreaProvider, useSafeAreaInsets } from 'react-native-safe-area-context';
import { StatusBar } from 'expo-status-bar';
import * as SplashScreen from 'expo-splash-screen';
import * as SystemUI from 'expo-system-ui';
import * as Haptics from 'expo-haptics';
import { useFonts } from 'expo-font';
import { Barlow_400Regular } from '@expo-google-fonts/barlow/400Regular';
import { Barlow_500Medium } from '@expo-google-fonts/barlow/500Medium';
import { Barlow_600SemiBold } from '@expo-google-fonts/barlow/600SemiBold';
import { Newsreader_400Regular } from '@expo-google-fonts/newsreader/400Regular';
import { Newsreader_500Medium } from '@expo-google-fonts/newsreader/500Medium';
import { IBMPlexMono_400Regular } from '@expo-google-fonts/ibm-plex-mono/400Regular';
import { Feather, Ionicons } from '@expo/vector-icons';
import { secilen } from './src/dosya';
import * as DocumentPicker from 'expo-document-picker';
import { ApiError, getStatus, quotaShare, type Quota, streamChat, uploadPdf, type DocRef, type HistoryTurn } from './src/api';
import * as db from './src/db';
import type { Conversation, Message } from './src/db';
import { DEFAULT_MODEL, getModel, useModels, type ModelId } from './src/models';
import { loadCatalog, refreshCatalog } from './src/katalog';
import { duration, easeOut, easeSheet, fonts, resolveTheme, ThemeContext, useColorScheme, useTheme, type ThemePref } from './src/theme';
import { MessageBubble } from './src/components/MessageBubble';
import { Composer, type Attachment, type ComposerHandle } from './src/components/Composer';
import { SettingsSheet } from './src/components/Panels';
import { DrawerContent } from './src/components/Kenar';
import { WebOneriler } from './src/components/WebOneriler';
import { Drawer } from './src/components/Drawer';
import { BrandMark } from './src/components/BrandMark';
import { VoiceMode, type AskHooks } from './src/components/VoiceMode';
import { OverlayContext } from './src/components/Overlay';
import { PressableScale, usePresence, useSystemReducedMotion } from './src/components/Motion';
import { Intro } from './src/components/Intro';
import { UpdateSheet } from './src/components/UpdateSheet';
import { uzunYanit } from './src/arkaplan';
import { cizimYaz } from './src/dosya';
import { EbruliOneriler, MurekkepUcusu, type Ucus } from './src/components/Ebruli';
import { ciz, EBRULI, ebruliDurum, ebruliUyandir, type Bicim, type EbruliDurum } from './src/ebruli';
import { checkUpdate, clearDownloads, snooze, snoozed, type Update } from './src/update';

SplashScreen.preventAutoHideAsync().catch(() => {});

const SUGGESTIONS = [
  { icon: 'map-outline', text: 'Türkiye’nin en uzun 5 nehrini anlat' },
  { icon: 'document-text-outline', text: 'Kısa bir kira sözleşmesi PDF hazırla' },
  { icon: 'mail-outline', text: 'Bu e-postayı daha resmî bir dille yeniden yaz:' },
  { icon: 'partly-sunny-outline', text: 'Bugün İstanbul’da hava nasıl?' },
] as const;

function greeting() {
  const h = new Date().getHours();
  if (h < 5) return 'İyi geceler, aklınızda ne var?';
  if (h < 12) return 'Günaydın, bugün ne yapalım?';
  if (h < 18) return 'İyi günler, nasıl yardımcı olabilirim?';
  return 'İyi akşamlar, neler konuşalım?';
}

const WEB = Platform.OS === 'web';

export default function App() {
  const system = useColorScheme();
  const [themePref, setThemePref] = useState<ThemePref>('system');
  const [ready, setReady] = useState(false);
  const theme = resolveTheme(themePref, system);
  const [fontsLoaded] = useFonts({
    Barlow_400Regular,
    Barlow_500Medium,
    Barlow_600SemiBold,
    Newsreader_400Regular,
    Newsreader_500Medium,
    IBMPlexMono_400Regular,
  });

  useEffect(() => {
    db.getSetting('theme')
      .then((v) => v && setThemePref(v as ThemePref))
      .finally(() => setReady(true));
  }, []);
  useEffect(() => {
    SystemUI.setBackgroundColorAsync(theme.bg).catch(() => {});
  }, [theme.bg]);
  useEffect(() => {
    if (fontsLoaded && ready) SplashScreen.hideAsync().catch(() => {});
  }, [fontsLoaded, ready]);

  const changeTheme = (p: ThemePref) => {
    setThemePref(p);
    db.setSetting('theme', p);
  };

  if (!fontsLoaded || !ready) return null;

  return (
    <GestureHandlerRootView style={{ flex: 1 }}>
      <SafeAreaProvider>
        <ThemeContext.Provider value={theme}>
          <StatusBar style={theme.dark ? 'light' : 'dark'} />
          <ChatScreen themePref={themePref} onTheme={changeTheme} />
        </ThemeContext.Provider>
      </SafeAreaProvider>
    </GestureHandlerRootView>
  );
}

/** Önceki mesajlardan sunucunun beklediği (soru, yanıt) çiftlerini çıkarır. */
function toHistory(msgs: Message[]): HistoryTurn[] {
  const out: HistoryTurn[] = [];
  for (let i = 0; i < msgs.length - 1; i++) {
    const a = msgs[i];
    const b = msgs[i + 1];
    // Bağlantısı yarıda kesilen yanıt da gider: kullanıcı onun devamını konuşuyor
    if (a.role === 'user' && b.role === 'assistant' && b.content) {
      out.push({ prompt: a.content, response: b.content });
      i++;
    }
  }
  return out.slice(-6);
}

const ANDROID = Platform.OS === 'android';

function ChatScreen({ themePref, onTheme }: { themePref: ThemePref; onTheme: (p: ThemePref) => void }) {
  const t = useTheme();
  const insets = useSafeAreaInsets();
  const kbProgress = useSharedValue(Keyboard.isVisible() ? 1 : 0);

  const [conversation, setConversation] = useState<Conversation | null>(null);
  const [messages, setMessages] = useState<Message[]>([]);
  const [conversations, setConversations] = useState<Conversation[]>([]);
  useModels(); // liste sunucudan yenilenince ekran da yenilenir
  const [modelId, setModelId] = useState<ModelId>(DEFAULT_MODEL);
  const [webSearch, setWebSearch] = useState(WEB); // web'de açık gelir; kullanıcı kapatırsa hatırlanır
  const [thinking, setThinking] = useState(false);
  const [busyId, setBusyId] = useState<string | null>(null);
  const [status, setStatus] = useState<string | null>(null);
  // Ebruli: görsel kipi. Durum null ise (hizmet yok) düğme görünmez
  const [ebruli, setEbruli] = useState<EbruliDurum | null>(null);
  const [gorselKipi, setGorselKipi] = useState(false);
  const [bicim, setBicim] = useState<Bicim>('kare');
  const [onizleme, setOnizleme] = useState<string | null>(null);
  const [ucus, setUcus] = useState<Ucus | null>(null); // yazı kutusundan resme sıçrayan mürekkep
  const [damlaBekler, setDamlaBekler] = useState<string | null>(null); // damla düşene kadar boş duracak çizim
  const cerceveRef = useRef<ComponentRef<typeof View>>(null);
  const durgun = useSystemReducedMotion();
  const ciziyor = gorselKipi && !!ebruli;
  const [quota, setQuota] = useState<number | null>(null); // Magibu'da bugün kalan pay, 0–1
  const [maxChars, setMaxChars] = useState(4000);
  const [sheet, setSheet] = useState<'none' | 'settings'>('none');
  const [drawerOpen, setDrawerOpen] = useState(false);
  const [toast, setToast] = useState<string | null>(null);
  // Sohbete bağlı PDF (yeni sohbette ilk mesajla birlikte kaydedilir) ve yükleme ilerlemesi
  const [doc, setDoc] = useState<DocRef | null>(null);
  const [docProgress, setDocProgress] = useState<number | null>(null);
  const [keyboardOpen, setKeyboardOpen] = useState(false);
  const [hello] = useState(greeting);
  const [voiceOpen, setVoiceOpen] = useState(false);
  const [feedbackDoneInChat, setFeedbackDoneInChat] = useState(false);
  const [overlayNode, setOverlayNode] = useState<ReactNode>(null);
  const hostRef = useRef<ComponentRef<typeof View>>(null);
  const overlayApi = useMemo(() => ({ show: setOverlayNode, hostRef }), []);

  const deviceId = useRef<string>('');
  const abortRef = useRef<AbortController | null>(null);
  const composerRef = useRef<ComposerHandle>(null);
  const listRef = useRef<FlatList<Message>>(null);
  const atBottomRef = useRef(true);
  const scrollOnOpenRef = useRef(false);
  const conversationRef = useRef<Conversation | null>(conversation);
  conversationRef.current = conversation;
  const messagesRef = useRef<Message[]>(messages);
  messagesRef.current = messages;
  // Seçili model listeden kalkmış ya da kapatılmışsa varsayılana dönülür
  const { width: ekranW, height: ekranH } = useWindowDimensions();
  const alcak = WEB && ekranH < 520; // telefonda klavye açık: selamlama yazma kutusunun altında kalmasın
  const chosen = getModel(modelId);
  const model = chosen.available ? chosen : getModel(DEFAULT_MODEL);
  useEffect(() => {
    if (model.id !== modelId) setModelId(model.id);
  }, [model.id, modelId]);

  const lastToastRef = useRef<string | null>(toast);
  if (toast) lastToastRef.current = toast;
  const { mounted: toastMounted, progress: toastProgress } = usePresence(!!toast, { enterDuration: 240, exitDuration: 180 });
  const toastStyle = useAnimatedStyle(() => ({
    opacity: toastProgress.get(),
    transform: [{ translateY: (1 - toastProgress.get()) * 8 }],
  }));

  // Klavye acilip kapanirken BrandMark, baslik, oneri kartlari ve alt uyariyi boyut/punto
  // sicramasi olmadan UI thread'de yumusakca kaydirir.
  const brandAnimStyle = useAnimatedStyle(() => {
    if (!ANDROID) return {};
    const p = kbProgress.get();
    return { transform: [{ translateY: p * 10 }, { scale: 1 - p * 0.22 }] };
  });
  const helloAnimStyle = useAnimatedStyle(() => {
    if (!ANDROID) return {};
    const p = kbProgress.get();
    return { transform: [{ scale: 1 - p * 0.12 }] };
  });
  const { mounted: suggestionsMounted, progress: suggestionsProgress } = usePresence(!keyboardOpen, { enterDuration: 200, exitDuration: 150 });
  const suggestionsStyle = useAnimatedStyle(() => {
    if (ANDROID) {
      const p = kbProgress.get();
      return {
        opacity: interpolate(p, [0, 0.45], [1, 0], Extrapolation.CLAMP),
        maxHeight: interpolate(p, [0, 1], [290, 0], Extrapolation.CLAMP),
        marginTop: interpolate(p, [0, 1], [14, 0], Extrapolation.CLAMP),
        transform: [{ translateY: p * 10 }],
      };
    }
    return {
      opacity: suggestionsProgress.get(),
      transform: [{ translateY: (1 - suggestionsProgress.get()) * 8 }],
    };
  });
  const disclaimerStyle = useAnimatedStyle(() => {
    if (!ANDROID) return {};
    const p = kbProgress.get();
    return {
      opacity: interpolate(p, [0, 0.5], [1, 0], Extrapolation.CLAMP),
      height: interpolate(p, [0, 1], [20, 0], Extrapolation.CLAMP),
    };
  });

  const feedbackCache = useRef(new Map<string, { key: string; info: { ask: boolean; model: string; prompt: string } }>());
  // Değerlendirme kartı ilk mesajda veya kısa selamlaşmada çıkmaz:
  // en az 3 tamamlanmış yanıtta ya da 2. turdan itibaren nitelikli (>=200 karakter) ilk yanıtta sorulur.
  const feedbackAskId = useMemo(() => {
    if (feedbackDoneInChat) return undefined;
    const done = messages.filter((m) => m.role === 'assistant' && !m.error && m.content.trim().length > 0);
    return done.find((m, idx) => idx >= 2 || (idx >= 1 && m.content.trim().length >= 200))?.id;
  }, [messages, feedbackDoneInChat]);
  const onFeedbackInteracted = useCallback(() => setFeedbackDoneInChat(true), []);
  const feedbackFor = (m: Message) => {
    const i = messages.findIndex((x) => x.id === m.id);
    let prompt = '';
    for (let j = i - 1; j >= 0; j--) if (messages[j].role === 'user') { prompt = messages[j].content; break; }
    const info = { ask: !WEB && m.id === feedbackAskId && !m.comparisons?.length, model: m.model ?? conversation?.model ?? modelId, prompt };
    // Aynı içerik için aynı nesne: mesaj balonları (memo) akış sırasında boşuna yeniden çizilmesin
    const key = `${info.ask}|${info.model}|${prompt}`;
    const prev = feedbackCache.current.get(m.id);
    if (prev && prev.key === key) return prev.info;
    feedbackCache.current.set(m.id, { key, info });
    return info;
  };

  useEffect(() => {
    const a = Keyboard.addListener('keyboardDidShow', () => {
      kbProgress.set(withTiming(1, { duration: duration.enter, easing: easeSheet }));
      setKeyboardOpen(true);
    });
    const b = Keyboard.addListener('keyboardDidHide', () => {
      kbProgress.set(withTiming(0, { duration: duration.exit, easing: easeOut }));
      setKeyboardOpen(false);
    });
    return () => {
      a.remove();
      b.remove();
    };
    // eslint-disable-next-line react-hooks/exhaustive-deps
  }, []);

  useEffect(() => {
    if (!toast) return;
    const id = setTimeout(() => setToast(null), 2600);
    return () => clearTimeout(id);
  }, [toast]);

  // İlk açılış tanıtımı ve yeni sürüm uyarısı (tanıtım açıkken uyarı bekler)
  const [intro, setIntro] = useState(false);
  const [introSeen, setIntroSeen] = useState(false);
  const [consented, setConsented] = useState(false); // veriyi yapay zekâ hizmetlerine gönderme onayı
  const [update, setUpdate] = useState<Update | null>(null);
  const [updateOpen, setUpdateOpen] = useState(false);
  const [updateNow, setUpdateNow] = useState(false); // Ayarlar'dan istendiyse sormadan indirmeye başlar
  const lastCheck = useRef(0);
  const lookForUpdate = useCallback(async () => {
    if (Date.now() - lastCheck.current < 6 * 3600 * 1000) return;
    lastCheck.current = Date.now();
    try {
      const u = await checkUpdate();
      setUpdate(u);
      if (!u) clearDownloads();
      else if (!(await snoozed(u))) setUpdateOpen(true);
    } catch {
      lastCheck.current = 0; // internet yoksa bir sonraki açılışta yeniden denenir
    }
  }, []);
  useEffect(() => {
    Promise.all([db.getSetting('tanitim'), db.getSetting('onay')]).then(([seen, ok]) => {
      setIntroSeen(seen === '1');
      setConsented(ok === '1');
      setIntro(seen !== '1' || ok !== '1');
    });
    lookForUpdate();
    const sub = AppState.addEventListener('change', (st) => {
      if (st !== 'active') return;
      if (!Keyboard.isVisible()) {
        kbProgress.set(0);
        setKeyboardOpen(false);
      }
      lookForUpdate();
      refreshCatalog();
    });
    return () => sub.remove();
  }, [lookForUpdate]);
  const manualCheck = async () => {
    try {
      const u = await checkUpdate();
      setUpdate(u);
      setSheet('none');
      if (u) {
        setUpdateNow(true);
        setUpdateOpen(true);
      } else setToast('Mihenk güncel');
    } catch {
      setSheet('none');
      setToast('Sürüm bilgisi alınamadı');
    }
  };

  const ebruliBak = useCallback(() => {
    if (!deviceId.current) return;
    ebruliDurum(deviceId.current).then((d) => d && setEbruli(d));
  }, []);
  const ebruliAc = () => {
    Haptics.impactAsync(Haptics.ImpactFeedbackStyle.Heavy).catch(() => {});
    setGorselKipi((v) => !v);
    if (!gorselKipi) {
      ebruliBak();
      if (deviceId.current) ebruliUyandir(deviceId.current);
      composerRef.current?.focus();
    }
  };

  const refreshConversations = useCallback(() => db.listConversations().then(setConversations), []);

  useEffect(() => {
    (async () => {
      deviceId.current = await db.getDeviceId();
      await loadCatalog();
      const saved = await db.getSetting('model');
      const known = !saved || getModel(saved).available;
      if (saved && known) setModelId(saved);
      // Liste ilk kez iniyorsa kayıtlı seçim ancak o zaman tanınır
      refreshCatalog().then(() => !known && getModel(saved).available && setModelId((m) => (m === DEFAULT_MODEL ? saved! : m)));
      const w = await db.getSetting('web');
      setWebSearch(w == null ? WEB : w === '1');
      setThinking((await db.getSetting('thinking')) === '1');
      refreshConversations();
      ebruliBak();
      try {
        const s = await getStatus(deviceId.current);
        setQuota(quotaShare(s));
        if (s.maxInputChars) setMaxChars(s.maxInputChars);
      } catch {}
    })();
  }, [refreshConversations, ebruliBak]);

  const toggleWeb = () =>
    setWebSearch((v) => {
      db.setSetting('web', v ? '0' : '1');
      return !v;
    });
  const toggleThinking = () =>
    setThinking((v) => {
      db.setSetting('thinking', v ? '0' : '1');
      return !v;
    });

  const pickModel = (id: ModelId) => {
    setModelId(id);
    db.setSetting('model', id);
    setSheet('none');
  };

  const newChat = useCallback(() => {
    abortRef.current?.abort();
    setFeedbackDoneInChat(false);
    abortRef.current = null;
    setBusyId(null);
    setStatus(null);
    feedbackCache.current.clear();
    conversationRef.current = null;
    messagesRef.current = [];
    setConversation(null);
    setMessages([]);
    setDoc(null);
    setDrawerOpen(false);
  }, []);

  const openChat = async (c: Conversation) => {
    abortRef.current?.abort();
    setFeedbackDoneInChat(false);
    abortRef.current = null;
    setBusyId(null);
    setStatus(null);
    feedbackCache.current.clear();
    conversationRef.current = c;
    setConversation(c);
    const loaded = await db.getMessages(c.id);
    if (conversationRef.current?.id !== c.id) return;
    atBottomRef.current = true;
    scrollOnOpenRef.current = true;
    messagesRef.current = loaded;
    setMessages(loaded);
    setDoc(await db.getConversationDoc(c.id));
    if (getModel(c.model).available) setModelId(c.model as ModelId);
    setDrawerOpen(false);
    const ratingChecks = await Promise.all(
      loaded.filter((m) => m.role === 'assistant').map((m) => db.getSetting(`rating:${m.id}`)),
    );
    if (ratingChecks.some((v) => v === '1' || v === '-1' || v === 'x')) setFeedbackDoneInChat(true);
  };

  /** Asistan yanıtını üretir; userMsg zaten veritabanında olmalı. */
  const generate = async (conv: Conversation, prior: Message[], userMsg: Message, image?: string, hooks?: AskHooks, docId?: string) => {
    const convModel = getModel(conv.model);
    const effectiveWeb = convModel.supportsWebSearch && webSearch;
    const effectiveThink = convModel.supportsThinking && thinking;
    const assistant: Message = { id: db.newId(), conversationId: conv.id, role: 'assistant', content: '', model: conv.model, createdAt: Date.now() + 1 };
    const nextList = [...prior, userMsg, assistant];
    if (conversationRef.current?.id === conv.id) {
      atBottomRef.current = true;
      messagesRef.current = nextList;
      setMessages(nextList);
      requestAnimationFrame(() => listRef.current?.scrollToEnd({ animated: true }));
    }
    setBusyId(assistant.id);
    setStatus(effectiveWeb ? 'Web’de aranıyor' : effectiveThink ? 'Düşünüyor' : 'Yanıt hazırlanıyor');

    const ac = new AbortController();
    abortRef.current = ac;
    let content = '';
    let thought = '';
    let sources: Message['sources'] = null;
    let flushTimer: ReturnType<typeof setTimeout> | null = null;

    const render = (text: string) => {
      if (conversationRef.current?.id !== conv.id) return;
      setMessages((ms) => ms.map((m) => (m.id === assistant.id ? { ...m, content: text, thinking: thought || null, sources } : m)));
    };
    const flush = () => {
      flushTimer = null;
      render(content);
    };
    const scheduleText = () => {
      if (!flushTimer) flushTimer = setTimeout(flush, 80);
    };
    const scheduleMeta = scheduleText;

    const bitti = hooks ? null : uzunYanit(); // sesli sohbette yanıt zaten okunur
    let error: string | null = null;
    try {
      await streamChat(
        { model: conv.model as ModelId, text: userMsg.content, history: toHistory(prior), webSearch: effectiveWeb, thinking: effectiveThink, image, docId, pdf: !hooks },
        {
          // Sayaç Magibu içindir; işlemci modellerinin ayrı sınırı var
          onStart: (d) => d.remaining != null && convModel.backend === 'magibu' && setQuota(quotaShare(d)),
          onQueue: (p) => setStatus(`Sırada ${p}. kişisiniz`),
          onDoc: (d) => setStatus(d.partial ? 'Belgenin ilgili bölümleri okunuyor' : 'Belge okunuyor'),
          onSearch: (tool) => setStatus(tool || 'Web’de aranıyor'),
          onSources: (s) => {
            if (s.length) sources = s;
            setStatus('Yanıt yazılıyor');
            scheduleMeta();
          },
          onThinking: (x) => {
            thought += x;
            setStatus('Düşünüyor');
            scheduleMeta();
          },
          onToken: (x) => {
            content += x;
            hooks?.onToken(x);
            scheduleText();
          },
          // Sayaç Magibu içindir; işlemci modellerinin ayrı sınırı var
          onDone: (d) => d.remaining != null && convModel.backend === 'magibu' && setQuota(quotaShare(d)),
        },
        deviceId.current,
        ac.signal,
      );
    } catch (e) {
      error = e instanceof ApiError ? e.message : 'Beklenmeyen bir hata oluştu.';
      // Sunucu PDF'i 1 saat kullanılmayınca siler: kaydı da bırakırız, kullanıcı yeniden ekler
      if (e instanceof ApiError && e.code === 'pdf_expired') {
        if (conversationRef.current?.id === conv.id) setDoc(null);
        db.setConversationDoc(conv.id, null).catch(() => {});
      }
    }
    if (flushTimer) {
      clearTimeout(flushTimer);
      flushTimer = null;
    }
    if (ac.signal.aborted && !content) error = error ?? 'Yanıt durduruldu.';
    hooks?.onEnd(error && !(ac.signal.aborted && hooks) ? error : null);
    if (!error) Haptics.notificationAsync(Haptics.NotificationFeedbackType.Success).catch(() => {});

    const final: Message = { ...assistant, content, thinking: thought || null, sources, error };
    if (conversationRef.current?.id === conv.id) {
      setMessages((ms) => ms.map((m) => (m.id === assistant.id ? final : m)));
    }
    await db.saveMessage(final);
    bitti?.(ac.signal.aborted ? null : error ? 'hata' : /<pdf>/i.test(content) ? 'pdf' : 'yanit');
    await db.touchConversation(conv.id, conv.model);
    refreshConversations();
    if (abortRef.current === ac) {
      abortRef.current = null;
      setBusyId(null);
      setStatus(null);
    }
  };

  /** Yerler ölçülür (yeni sohbette kutu aşağı iner, liste kayar: yerleşim otursun diye kısa beklenir), damla uçar. */
  const murekkepUcur = (id: string) => {
    if (durgun) return;
    setDamlaBekler(id);
    const doldur = () => setDamlaBekler((x) => (x === id ? null : x));
    const emniyet = setTimeout(doldur, 1600); // ölçülemezse de tekne dolar
    setTimeout(() => {
      const host = hostRef.current;
      const c = cerceveRef.current;
      if (!host || !c) return doldur();
      host.measureInWindow((hx, hy) =>
        c.measureInWindow((x, y, w, h) => {
          if (!w || !h) return doldur();
          composerRef.current?.yaziYeri((bx, by) => {
            clearTimeout(emniyet);
            setTimeout(doldur, 1600);
            setUcus({ id, x0: bx - hx, y0: by - hy, x1: x - hx + w / 2, y1: y - hy + h / 2 });
          });
        }),
      );
    }, 130);
  };

  /** Ebruli ile çizer; görsel yalnız bu cihazda saklanır. Çizim, sohbet modellerine giden geçmişe girmez (içeriği boştur). */
  const drawEbruli = async (conv: Conversation, prior: Message[], userMsg: Message, b: Bicim) => {
    const cizim: Message = { id: db.newId(), conversationId: conv.id, role: 'assistant', content: '', model: EBRULI, cizim: { bicim: b, surum: null }, createdAt: Date.now() + 1 };
    if (conversationRef.current?.id === conv.id) {
      atBottomRef.current = true;
      const l = [...prior, userMsg, cizim];
      messagesRef.current = l;
      setMessages(l);
      requestAnimationFrame(() => listRef.current?.scrollToEnd({ animated: false }));
      murekkepUcur(cizim.id);
    }
    const ac = new AbortController();
    abortRef.current = ac;
    setBusyId(cizim.id);
    setOnizleme(null);
    setStatus('Hazırlanıyor');
    const benim = () => abortRef.current === ac;
    const bitti = uzunYanit();
    let final: Message = cizim;
    try {
      const r = await ciz(
        userMsg.content,
        b,
        deviceId.current,
        {
          onDurum: (s) => benim() && setStatus(s),
          onOnizleme: (u) => benim() && setOnizleme(u),
          onKalan: (n) => setEbruli((d) => d && { ...d, kalan: n }),
        },
        ac.signal,
      );
      final = r ? { ...cizim, imageUri: cizimYaz(cizim.id, r.png), cizim: { bicim: b, surum: r.surum } } : { ...cizim, error: 'Çizim durduruldu.' };
    } catch (e) {
      if (!(e instanceof ApiError)) console.warn('çizim', String(e));
      final = { ...cizim, error: e instanceof ApiError ? e.message : 'Çizim kaydedilemedi.' };
    }
    if (final.imageUri) Haptics.notificationAsync(Haptics.NotificationFeedbackType.Success).catch(() => {});
    if (conversationRef.current?.id === conv.id) {
      const altta = atBottomRef.current;
      setMessages((ms) => ms.map((m) => (m.id === cizim.id ? final : m)));
      if (altta) setTimeout(() => listRef.current?.scrollToEnd({ animated: true }), 120);
    }
    await db.saveMessage(final).catch(() => setToast('Çizim cihaza kaydedilemedi; indirmeyi unutmayın.'));
    bitti(ac.signal.aborted ? null : final.error ? 'hata' : 'yanit');
    await db.touchConversation(conv.id, conv.model);
    refreshConversations();
    if (final.error) ebruliBak();
    if (benim()) {
      abortRef.current = null;
      setBusyId(null);
      setStatus(null);
      setOnizleme(null);
    }
  };

  /** PDF yalnızca Magibu (görsel destekli) modelle kullanılır; işlemci modelleri belgeyi görmez. */
  const activeDoc = getModel(modelId).supportsImage ? doc : null;

  const pickPdf = async (birakilan?: File) => {
    if (docProgress != null) return;
    let src: ReturnType<typeof secilen> | null = null;
    try {
      // Seçici dosyayı önbelleğe kopyalar ve gerçek adını verir
      const res = birakilan ? null : await DocumentPicker.getDocumentAsync({ type: '*/*', copyToCacheDirectory: true, multiple: false });
      const asset = birakilan ? { name: birakilan.name, size: birakilan.size, file: birakilan, uri: '', lastModified: birakilan.lastModified } : res?.assets?.[0];
      if (!asset) return;
      const name = asset.name || 'belge';
      const f = (src = secilen(asset));
      const size = f.size;
      if (size > 20 * 1024 * 1024) return setToast('Dosya en fazla 20 MB olabilir.');
      setDocProgress(0);
      const ref = await uploadPdf(
        { name, size, upload: f.upload, arrayBuffer: f.arrayBuffer },
        deviceId.current,
        (x) => setDocProgress(x),
      );
      setDoc(ref);
      if (conversation) await db.setConversationDoc(conversation.id, ref);
      Haptics.notificationAsync(Haptics.NotificationFeedbackType.Success).catch(() => {});
    } catch (e) {
      if (!(e instanceof ApiError)) console.warn('pdf pick failed', String(e));
      setToast(e instanceof ApiError ? e.message : 'Dosya eklenemedi.');
    } finally {
      src?.sil();
      setDocProgress(null);
    }
  };

  const clearDoc = () => {
    setDoc(null);
    if (conversation) db.setConversationDoc(conversation.id, null).catch(() => {});
  };

  const send = async (text: string, image?: Attachment, hooks?: AskHooks) => {
    if (abortRef.current) return;
    const cizilecek = ciziyor && !hooks;
    const d = cizilecek ? null : activeDoc;
    if (!text && d) text = 'Bu belgeyi özetle.';
    if (!text && image) text = 'Bu görselde ne var? Soruysa çöz.';
    if (!text) return;
    if (WEB && !consented) {
      setConsented(true); // bildirim yazma kutusunun altında duruyordu
      db.setSetting('onay', '1');
    }
    let conv = conversationRef.current;
    const prior = messagesRef.current;
    if (!conv) {
      conv = await db.createConversation(text.replace(/\s+/g, ' ').slice(0, 48), modelId);
      conversationRef.current = conv;
      setConversation(conv);
      if (d) await db.setConversationDoc(conv.id, d);
    } else if (conv.model !== modelId) {
      conv = { ...conv, model: modelId };
      conversationRef.current = conv;
      setConversation(conv);
    }
    const userMsg: Message = {
      id: db.newId(),
      conversationId: conv.id,
      role: 'user',
      content: text,
      imageUri: image?.uri ?? null,
      docName: d?.name ?? null,
      createdAt: Date.now(),
    };
    await db.saveMessage(userMsg);
    if (cizilecek) return drawEbruli(conv, prior, userMsg, bicim);
    await generate(conv, prior, userMsg, image?.dataUrl, hooks, d?.id);
  };

  const retry = async (assistantId: string) => {
    const conv = conversationRef.current;
    const currentMsgs = messagesRef.current;
    if (!conv || busyId || abortRef.current) return;
    const idx = currentMsgs.findIndex((m) => m.id === assistantId);
    const userMsg = currentMsgs[idx - 1];
    if (idx < 1 || userMsg?.role !== 'user') return;
    const eski = currentMsgs[idx];
    await db.deleteMessage(assistantId);
    if (eski.model === EBRULI) return drawEbruli(conv, currentMsgs.slice(0, idx - 1), userMsg, eski.cizim?.bicim ?? 'kare');
    // Görseller yeniden gönderilmez; yeniden oluşturma yalnızca metinle yapılır.
    await generate({ ...conv, model: modelId }, currentMsgs.slice(0, idx - 1), userMsg, undefined, undefined, userMsg.docName ? activeDoc?.id : undefined);
  };
  const retryRef = useRef(retry);
  retryRef.current = retry;
  const onRetry = useCallback((id: string) => {
    retryRef.current(id);
  }, []);

  /** Mihenk: aynı soruyu, aynı geçmişle başka bir modele sorar; cevap ilkinin altında durur. */
  const compare = async (messageId: string, target: ModelId) => {
    const currentMsgs = messagesRef.current;
    const convId = conversationRef.current?.id;
    const idx = currentMsgs.findIndex((m) => m.id === messageId);
    const userMsg = currentMsgs[idx - 1];
    if (busyId || abortRef.current || idx < 1 || userMsg?.role !== 'user') return;
    const others = (currentMsgs[idx].comparisons ?? []).filter((c) => c.model !== target);
    const id = db.newId();
    let content = '';
    let thought = '';
    let error: string | null = null;
    let timer: ReturnType<typeof setTimeout> | null = null;
    const list = (): db.Comparison[] => [...others, { id, model: target, content, thinking: thought || null, error }];
    const flush = () => {
      timer = null;
      if (conversationRef.current?.id !== convId) return;
      setMessages((ms) => ms.map((m) => (m.id === messageId ? { ...m, comparisons: list() } : m)));
    };
    const ac = new AbortController();
    abortRef.current = ac;
    setBusyId(id);
    setStatus('Yanıt hazırlanıyor');
    flush();
    const bitti = uzunYanit();
    const onUsage = (d: Quota) => {
      if (d.remaining != null && getModel(target).backend === 'magibu') setQuota(quotaShare(d));
    };
    try {
      // Karşılaştırma cevabı modelin kendi bilgisiyle yazılır: web araması ve düşünme kapalı
      await streamChat(
        { model: target, text: userMsg.content, history: toHistory(currentMsgs.slice(0, idx - 1)), webSearch: false, thinking: false },
        {
          onStart: onUsage,
          onDone: onUsage,
          onQueue: (n) => setStatus(`Sırada ${n}. kişisiniz`),
          onThinking: (x) => {
            thought += x;
            setStatus('Düşünüyor');
            if (!timer) timer = setTimeout(flush, 50);
          },
          onToken: (x) => {
            content += x;
            if (!timer) timer = setTimeout(flush, 50);
          },
        },
        deviceId.current,
        ac.signal,
      );
    } catch (e) {
      error = e instanceof ApiError ? e.message : 'Beklenmeyen bir hata oluştu.';
    }
    if (timer) clearTimeout(timer);
    if (!content && !error) error = ac.signal.aborted ? 'Yanıt durduruldu.' : 'Model boş yanıt verdi.';
    flush();
    if (!error) Haptics.notificationAsync(Haptics.NotificationFeedbackType.Success).catch(() => {});
    await db.saveComparisons(messageId, list()).catch(() => {});
    bitti(ac.signal.aborted ? null : error ? 'hata' : 'yanit');
    // Bu sırada yeni bir yanıt başladıysa onun durumuna dokunmayız
    if (abortRef.current === ac) {
      abortRef.current = null;
      setBusyId(null);
      setStatus(null);
    }
  };
  const compareRef = useRef(compare);
  compareRef.current = compare;
  const onCompare = useCallback((id: string, target: ModelId) => {
    compareRef.current(id, target);
  }, []);

  const stop = () => abortRef.current?.abort();

  const lastAssistantId = useMemo(() => {
    for (let i = messages.length - 1; i >= 0; i--) {
      if (messages[i].role === 'assistant') return messages[i].id;
    }
    return undefined;
  }, [messages]);
  const empty = messages.length === 0;

  return (
    <Drawer
      open={drawerOpen}
      onOpenChange={setDrawerOpen}
      drawer={
        <DrawerContent
          items={conversations}
          currentId={conversation?.id ?? null}
          onOpen={openChat}
          onNew={newChat}
          onDelete={async (c) => {
            await db.deleteConversation(c.id);
            if (c.id === conversation?.id) newChat();
            refreshConversations();
          }}
          {...(WEB ? { quota } : null)}
          onSettings={() => {
            setDrawerOpen(false);
            setSheet('settings');
          }}
        />
      }
    >
      <View style={[styles.header, { paddingTop: insets.top + 4 }, WEB && { height: 52, paddingTop: 0, paddingBottom: 0, paddingLeft: 56, paddingRight: 14 }]}>
        {WEB ? null : (
        <PressableScale
          onPress={() => {
            Keyboard.dismiss();
            setDrawerOpen(true);
          }}
          hitSlop={6}
          activeScale={0.94}
          style={({ pressed }) => [styles.headerBtn, pressed && { backgroundColor: t.hover }]}
          accessibilityLabel="Sohbetler"
        >
          <Ionicons name="reorder-two-outline" size={28} color={t.text} />
        </PressableScale>
        )}
        {!empty ? (
          <Text numberOfLines={1} style={[styles.headerTitle, { color: t.text }, WEB && { textAlign: 'left', fontSize: 15 }]}>
            {conversation?.title ?? ''}
          </Text>
        ) : (
          <View style={{ flex: 1 }} />
        )}
        <PressableScale
          onPress={newChat}
          disabled={empty}
          hitSlop={6}
          activeScale={0.94}
          style={({ pressed }) => [styles.headerBtn, WEB && ekranW >= 900 && { display: 'none' as const }, { opacity: empty ? 0 : 1 }, pressed && { backgroundColor: t.hover }]}
          accessibilityLabel="Yeni sohbet"
        >
          <Feather name="edit" size={20} color={t.text} />
        </PressableScale>
      </View>

      <OverlayContext.Provider value={overlayApi}>
        <KeyboardAvoidingView style={{ flex: 1 }} behavior="padding">
          <View style={{ flex: 1 }}>
            {empty ? (
              <ScrollView
                key="empty"
                style={{ flex: 1 }}
                contentContainerStyle={[styles.empty, !ANDROID && keyboardOpen && styles.emptyKb, WEB && styles.webBas, alcak && styles.webAlcak]}
                keyboardShouldPersistTaps="handled"
                showsVerticalScrollIndicator={false}
                bounces={false}
              >
                {ANDROID ? (
                  <Animated.View style={brandAnimStyle}>
                    <BrandMark size={52} />
                  </Animated.View>
                ) : alcak ? null : (
                  <BrandMark size={WEB ? 38 : keyboardOpen ? 40 : 52} />
                )}
                <Animated.Text
                  style={[
                    styles.hello,
                    { color: t.text },
                    !ANDROID && keyboardOpen && { fontSize: 24, lineHeight: 31 },
                    WEB && { fontSize: ekranW < 600 ? 27 : 38, lineHeight: ekranW < 600 ? 34 : 48, letterSpacing: -0.8 },
                    alcak && { fontSize: 23, lineHeight: 29 },
                    ANDROID && helloAnimStyle,
                  ]}
                >
                  {ciziyor ? 'Ne çizelim?' : hello}
                </Animated.Text>
                {ciziyor && !WEB && !keyboardOpen ? (
                  <EbruliOneriler onSec={(s) => composerRef.current?.setText(s)} />
                ) : (ANDROID || suggestionsMounted) && !WEB ? (
                  <Animated.View
                    pointerEvents={!keyboardOpen ? 'auto' : 'none'}
                    style={[styles.suggestions, ANDROID && { overflow: 'hidden' }, suggestionsStyle]}
                  >
                    {SUGGESTIONS.map((s) => (
                      <Pressable
                        key={s.text}
                        onPress={() => {
                          Haptics.selectionAsync().catch(() => {});
                          if (s.text.endsWith(':')) {
                            composerRef.current?.setText(s.text + ' ');
                            composerRef.current?.focus();
                          } else send(s.text);
                        }}
                        disabled={!model.available || !!busyId}
                        style={({ pressed }) => [
                          styles.suggestion,
                          { borderColor: t.border, backgroundColor: pressed ? t.hover : t.surface },
                        ]}
                      >
                        <Ionicons name={s.icon} size={18} color={t.accent} />
                        <Text style={[styles.suggestionText, { color: t.text }]} numberOfLines={2}>
                          {s.text}
                        </Text>
                      </Pressable>
                    ))}
                  </Animated.View>
                ) : null}
              </ScrollView>
            ) : (
              <FlatList
                ref={listRef}
                key="list"
                data={messages}
                keyExtractor={(m) => m.id}
                contentContainerStyle={styles.list}
                keyboardShouldPersistTaps="handled"
                keyboardDismissMode="interactive"
                scrollEventThrottle={16}
                onScroll={(e) => {
                  const { contentOffset, layoutMeasurement, contentSize } = e.nativeEvent;
                  atBottomRef.current = contentOffset.y + layoutMeasurement.height >= contentSize.height - 80;
                }}
                onContentSizeChange={() => {
                  if (scrollOnOpenRef.current) {
                    scrollOnOpenRef.current = false;
                    listRef.current?.scrollToEnd({ animated: false });
                  } else if (atBottomRef.current && busyId) {
                    listRef.current?.scrollToEnd({ animated: false });
                  }
                }}
                renderItem={({ item, index }) => {
                  const comparing = !!busyId && !!item.comparisons?.some((c) => c.id === busyId);
                  const question = index > 0 ? messages[index - 1] : undefined;
                  // Görselli sorular yalnız Magibu'da çalışır; onlarda karşılaştırma yok
                  const comparable = item.role === 'assistant' && question?.role === 'user' && !question.imageUri && !question.docName;
                  return (
                  <MessageBubble
                    message={item}
                    streaming={item.id === busyId}
                    status={item.id === busyId || comparing ? status : null}
                    onRetry={item.role === 'assistant' && item.id === lastAssistantId && !busyId ? onRetry : undefined}
                    feedback={item.role === 'assistant' && !item.error && item.id !== busyId ? feedbackFor(item) : undefined}
                    onFeedbackInteracted={onFeedbackInteracted}
                    onCompare={comparable ? onCompare : undefined}
                    compareDisabled={!!busyId}
                    compareBusyId={comparing ? busyId : null}
                    question={question?.content}
                    onizleme={item.id === busyId ? onizleme : null}
                    cerceveRef={item.id === busyId ? cerceveRef : undefined}
                    dolu={item.id !== damlaBekler}
                  />
                  );
                }}
              />
            )}

            {toastMounted && lastToastRef.current ? (
              <Animated.View
                pointerEvents="none"
                style={[styles.toast, { backgroundColor: t.text }, toastStyle]}
              >
                <Text style={{ color: t.bg, fontFamily: fonts.sansMedium }}>{toast ?? lastToastRef.current}</Text>
              </Animated.View>
            ) : null}

            <View style={[styles.kolon, { paddingBottom: keyboardOpen ? 2 : Math.max(insets.bottom, 6) }]}>
              <Composer
                ref={composerRef}
                model={model}
                busy={!!busyId}
                maxChars={model.backend === 'cpu' ? Math.min(maxChars, 2000) : maxChars}
                webSearch={webSearch}
                thinking={thinking}
                onToggleWeb={toggleWeb}
                onToggleThinking={toggleThinking}
                onPickModel={pickModel}
                onSend={send}
                doc={doc}
                docProgress={docProgress}
                onPickPdf={() => pickPdf()}
                onDropFile={pickPdf}
                onClearDoc={clearDoc}
                ebruli={ebruli ? { ...ebruli, kip: gorselKipi, bicim, onAc: ebruliAc, onBicim: setBicim } : null}
                onStop={stop}
                onError={setToast}
                onVoice={() => {
                  Keyboard.dismiss();
                  setVoiceOpen(true);
                }}
              />
              {ANDROID ? (
                <Animated.View style={[{ overflow: 'hidden' }, disclaimerStyle]} pointerEvents="none">
                  <Text style={[styles.disclaimer, { color: t.faint }]}>Yapay zekâ hata yapabilir. Önemli bilgileri doğrulayın.</Text>
                </Animated.View>
              ) : !keyboardOpen && !(WEB && empty) ? (
                <Text style={[styles.disclaimer, { color: t.faint }]}>Yapay zekâ hata yapabilir. Önemli bilgileri doğrulayın.</Text>
              ) : null}
            </View>
            {WEB && empty && ciziyor ? (
              <View style={alcak ? null : { flex: 1.25 }}>{alcak ? null : <EbruliOneriler onSec={(s) => composerRef.current?.setText(s)} />}<WebOneriler onaylandi={consented} alcak={alcak} /></View>
            ) : WEB && empty ? (
              <WebOneriler onaylandi={consented} alcak={alcak} />
            ) : null}
            {/* Ekran içi katman: + menüsü ve model paneli burada, klavyenin hemen üstünde açılır */}
            <View ref={hostRef} style={StyleSheet.absoluteFill} pointerEvents="box-none" collapsable={false}>
              {overlayNode}
            </View>
            {ucus && ucus.id === busyId ? (
              <MurekkepUcusu
                key={ucus.id}
                ucus={ucus}
                onIndi={() => {
                  setDamlaBekler(null);
                  Haptics.impactAsync(Haptics.ImpactFeedbackStyle.Medium).catch(() => {});
                }}
                onBitti={() => setUcus(null)}
              />
            ) : null}
          </View>
        </KeyboardAvoidingView>
      </OverlayContext.Provider>

      <VoiceMode
        visible={voiceOpen}
        modelName={model.name}
        onClose={() => {
          stop();
          setVoiceOpen(false);
        }}
        ask={(text, hooks) => {
          send(text, undefined, hooks);
        }}
        stopAnswer={stop}
      />
      <SettingsSheet
        visible={sheet === 'settings'}
        themePref={themePref}
        onTheme={onTheme}
        quota={quota}
        onDeleteAll={async () => {
          await db.deleteAllConversations();
          newChat();
          refreshConversations();
        }}
        updateAvailable={update?.version ?? null}
        onCheckUpdate={manualCheck}
        onShowIntro={() => {
          setSheet('none');
          setIntro(true);
        }}
        onClose={() => setSheet('none')}
      />
      <UpdateSheet
        update={update}
        visible={updateOpen && !intro && !voiceOpen}
        autoStart={updateNow}
        onLater={() => {
          setUpdateOpen(false);
          setUpdateNow(false);
          if (update) snooze(update);
        }}
      />
      <Intro
        visible={intro}
        consented={consented}
        consentOnly={introSeen && !consented}
        onDone={() => {
          setIntro(false);
          setIntroSeen(true);
          setConsented(true);
          db.setSetting('tanitim', '1');
          db.setSetting('onay', '1');
        }}
      />
    </Drawer>
  );
}

const styles = StyleSheet.create({
  header: { flexDirection: 'row', alignItems: 'center', gap: 8, paddingHorizontal: 12, paddingBottom: 8 },
  headerBtn: { width: 42, height: 42, borderRadius: 21, alignItems: 'center', justifyContent: 'center' },
  headerTitle: { flex: 1, textAlign: 'center', fontSize: 16.5, lineHeight: 22, fontFamily: fonts.sansSemi, letterSpacing: -0.1 },
  // Normal yonlu liste: Android scale:-1 secim tutamaci kaymasini onler.
  list: { ...(Platform.OS === 'web' ? { width: '100%', maxWidth: 768, alignSelf: 'center' } : null), flexGrow: 1, paddingHorizontal: 20, paddingTop: 10, paddingBottom: 18 },
  /** Tarayıcıda geniş ekranda satırlar uzamasın */
  kolon: Platform.OS === 'web' ? { width: '100%', maxWidth: 768, alignSelf: 'center' } : {},
  webBas: { justifyContent: 'center', flexDirection: 'row', flexWrap: 'wrap', alignContent: 'flex-end', gap: 14, paddingBottom: 26 },
  webAlcak: { alignContent: 'center', paddingVertical: 4, paddingBottom: 8 },
  empty: { ...(Platform.OS === 'web' ? { width: '100%', maxWidth: 768, alignSelf: 'center' } : null), flexGrow: 1, justifyContent: 'center', alignItems: 'center', paddingHorizontal: 24, paddingVertical: 16, gap: 16 },
  emptyKb: { paddingVertical: 12, gap: 12 },
  hello: { fontSize: 29, lineHeight: 37, textAlign: 'center', fontFamily: fonts.serif, letterSpacing: -0.3 },
  suggestions: { alignSelf: 'stretch', gap: 8, marginTop: 14 },
  suggestion: {
    flexDirection: 'row',
    alignItems: 'center',
    gap: 12,
    borderWidth: StyleSheet.hairlineWidth,
    borderRadius: 16,
    paddingHorizontal: 14,
    paddingVertical: 13,
  },
  suggestionText: { flex: 1, fontSize: 15, fontFamily: fonts.sans },
  disclaimer: { fontSize: 11.5, lineHeight: 16, letterSpacing: 0.1, textAlign: 'center', fontFamily: fonts.sans, marginBottom: 4 },
  toast: { alignSelf: 'center', borderRadius: 999, paddingHorizontal: 16, paddingVertical: 10, marginBottom: 8 },
});
