import { forwardRef, useEffect, useRef, useState, type ComponentRef, type Ref } from 'react';
import { Image, Modal, Platform, Pressable, StyleSheet, Text, useWindowDimensions, View } from 'react-native';
import Animated, {
  cancelAnimation,
  Easing,
  FadeIn,
  useAnimatedStyle,
  useSharedValue,
  withDelay,
  withRepeat,
  withSequence,
  withSpring,
  withTiming,
} from 'react-native-reanimated';
import { Ionicons } from '@expo/vector-icons';
import type { Message } from '../db';
import { cizimAdres, cizimPaylas } from '../dosya';
import { BICIMLER, oran, type Bicim } from '../ebruli';
import { easeOut, fonts, useTheme } from '../theme';
import { PressableScale, useSystemReducedMotion } from './Motion';

const EBRU = require('../../assets/ebru.webp');
const EBRU_ORAN = 1.6;
export const KREM = '#F6F0E4';
export const KREM_SOLUK = 'rgba(246, 240, 228, 0.72)';
export const NOKTA = '#EE5A34';
const WEB = Platform.OS === 'web';

/** Ebruli adı: noktasız "ı" üstünde turuncu nokta, logodaki gibi */
function Ad({ boy = 20, renk = KREM }: { boy?: number; renk?: string }) {
  const yazi = { color: renk, fontSize: boy, lineHeight: boy * 1.25, fontFamily: fonts.serifMedium, letterSpacing: -0.2 };
  return (
    <View style={{ flexDirection: 'row', paddingTop: boy * 0.1 }} accessible={false}>
      <Text style={yazi}>ebrul</Text>
      <View>
        <Text style={yazi}>ı</Text>
        <View style={{ position: 'absolute', alignSelf: 'center', top: boy * 0.15, width: boy * 0.21, height: boy * 0.21, borderRadius: boy, backgroundColor: NOKTA }} />
      </View>
    </View>
  );
}

/** Ağır ağır yüzen ebru. `serit`: ince kutuda ebru kenarda kalmasın diye yüksekliğe sığdırılır (ebru zaten akışkandır). */
function Yuzen({ genis, yuksek, hiz = 9000, serit }: { genis: number; yuksek: number; hiz?: number; serit?: boolean }) {
  const durgun = useSystemReducedMotion();
  const s = useSharedValue(0);
  useEffect(() => {
    cancelAnimation(s);
    if (durgun) s.set(0);
    else s.set(withRepeat(withTiming(1, { duration: hiz, easing: Easing.inOut(Easing.sin) }), -1, true));
    return () => cancelAnimation(s);
    // eslint-disable-next-line react-hooks/exhaustive-deps
  }, [durgun, hiz]);
  const w = Math.max(genis * 1.12, yuksek * EBRU_ORAN * 1.12);
  const h = serit ? Math.min(w / EBRU_ORAN, yuksek * 2.5) : w / EBRU_ORAN;
  const st = useAnimatedStyle(() => ({ transform: [{ translateX: (s.get() - 0.5) * w * 0.07 }, { translateY: (0.5 - s.get()) * h * 0.05 }, { scale: 1.04 + s.get() * 0.08 }] }));
  return (
    <Animated.View style={[{ position: 'absolute', left: (genis - w) / 2, top: (yuksek - h) / 2, width: w, height: h }, st]}>
      <Image source={EBRU} style={{ width: w, height: h }} resizeMode="stretch" fadeDuration={0} />
    </Animated.View>
  );
}

/** Dururken simsiyah; basınca içinden ebru fışkırır. */
export const EbruliTus = forwardRef<ComponentRef<typeof View>, { acik: boolean; dar?: boolean; onPress: () => void }>(function EbruliTus({ acik, dar, onPress }, ref) {
  const t = useTheme();
  const durgun = useSystemReducedMotion();
  const v = useSharedValue(acik ? 1 : 0);
  const zip = useSharedValue(1);
  useEffect(() => {
    v.set(withTiming(acik ? 1 : 0, { duration: durgun ? 0 : acik ? 420 : 200, easing: easeOut }));
    if (acik && !durgun) zip.set(withSequence(withTiming(1.13, { duration: 110, easing: easeOut }), withSpring(1, { damping: 7, stiffness: 190 })));
    // eslint-disable-next-line react-hooks/exhaustive-deps
  }, [acik]);
  const W = dar ? 38 : 82;
  const zipSt = useAnimatedStyle(() => ({ transform: [{ scale: zip.get() }] }));
  const ebruSt = useAnimatedStyle(() => ({ opacity: Math.min(1, v.get() * 2), transform: [{ scale: 0.15 + v.get() * 0.85 }] }));
  return (
    <Animated.View ref={ref} collapsable={false} style={zipSt}>
      <PressableScale
        onPress={onPress}
        hitSlop={6}
        activeScale={0.93}
        style={[st.tus, { width: W, borderColor: acik ? 'rgba(246,240,228,.55)' : t.dark ? 'rgba(246,240,228,.2)' : '#000' }]}
        accessibilityRole="switch"
        accessibilityState={{ checked: acik }}
        accessibilityLabel="Ebruli ile görsel çiz"
      >
        <Animated.View style={[StyleSheet.absoluteFill, { overflow: 'hidden', borderRadius: 19 }, ebruSt]}>
          {/* ebrunun en renkli köşesi: sol üst */}
          <View style={{ position: 'absolute', left: dar ? -10 : -22, top: dar ? -8 : -12, width: 230, height: 144 }}>
            <Yuzen genis={230} yuksek={144} hiz={3600} />
          </View>
          <View style={[StyleSheet.absoluteFill, { backgroundColor: 'rgba(0,0,0,.24)' }]} />
        </Animated.View>
        {dar ? <View style={st.damla} /> : <Ad />}
      </PressableScale>
    </Animated.View>
  );
});

export type Patlama = { x: number; y: number };

/** Yazma kutusunun arkası: ebru, düğmenin bulunduğu yerden daire hâlinde yayılıp kutuyu doldurur. */
export function EbruliZemin({ acik, merkez, genis, yuksek }: { acik: boolean; merkez: Patlama; genis: number; yuksek: number }) {
  const durgun = useSystemReducedMotion();
  const [var_, setVar] = useState(acik);
  const r = useSharedValue(acik ? 1 : 0);
  const parla = useSharedValue(0);
  useEffect(() => {
    if (acik) setVar(true);
    r.set(withTiming(acik ? 1 : 0, { duration: durgun ? 0 : acik ? 620 : 260, easing: acik ? Easing.bezier(0.16, 0.84, 0.3, 1) : easeOut }));
    if (acik && !durgun) parla.set(withSequence(withTiming(1, { duration: 60 }), withTiming(0, { duration: 1100, easing: easeOut })));
    if (acik) return;
    const z = setTimeout(() => setVar(false), 320);
    return () => clearTimeout(z);
    // eslint-disable-next-line react-hooks/exhaustive-deps
  }, [acik]);
  const { x, y } = merkez;
  const R = Math.hypot(Math.max(x, genis - x), Math.max(y, yuksek - y)) + 4;
  const daire = useAnimatedStyle(() => {
    const k = r.get() * R;
    return { left: x - k, top: y - k, width: 2 * k, height: 2 * k, borderRadius: k };
  });
  const ic = useAnimatedStyle(() => {
    const k = r.get() * R;
    return { left: k - x, top: k - y };
  });
  // Önce ebru bütün parlaklığıyla çıkar, sonra yazı okunsun diye kararır
  const isik = useAnimatedStyle(() => ({ opacity: parla.get() * 0.22 }));
  const karart = useAnimatedStyle(() => ({ opacity: 1 - parla.get() }));
  const halka = useAnimatedStyle(() => ({ opacity: parla.get(), transform: [{ scale: 0.2 + r.get() * 2.4 }] }));
  if (!var_ || !genis) return null;
  return (
    <View pointerEvents="none" style={StyleSheet.absoluteFill}>
      <Animated.View style={[{ position: 'absolute', overflow: 'hidden', backgroundColor: '#000' }, daire]}>
        <Animated.View style={[{ position: 'absolute', width: genis, height: yuksek, overflow: 'hidden' }, ic]}>
          <Yuzen genis={genis} yuksek={yuksek} serit />
          <Animated.View style={[StyleSheet.absoluteFill, { backgroundColor: 'rgba(0,0,0,.44)' }, karart]} />
          <Animated.View style={[StyleSheet.absoluteFill, { backgroundColor: '#FFF3DC' }, isik]} />
        </Animated.View>
      </Animated.View>
      <Animated.View style={[{ position: 'absolute', left: x - 60, top: y - 60, width: 120, height: 120, borderRadius: 60, borderWidth: 5, borderColor: NOKTA }, halka]} />
    </View>
  );
}

/** Kutunun çevresine vuran renkli ışık: açılırken parlar, sonra sakinleşir. */
export function EbruliIsik({ acik, stil }: { acik: boolean; stil: object }) {
  const durgun = useSystemReducedMotion();
  const v = useSharedValue(acik ? 0.5 : 0);
  useEffect(() => {
    if (!acik) v.set(withTiming(0, { duration: 220 }));
    else if (durgun) v.set(0.5);
    else v.set(withSequence(withTiming(1, { duration: 160, easing: easeOut }), withTiming(0.5, { duration: 900, easing: easeOut })));
    // eslint-disable-next-line react-hooks/exhaustive-deps
  }, [acik]);
  const s = useAnimatedStyle(() => ({ opacity: v.get() }));
  return (
    <Animated.View
      pointerEvents="none"
      style={[{ position: 'absolute', boxShadow: '-14px 0 34px rgba(238,90,52,.6), 14px 0 34px rgba(31,170,190,.6), 0 -8px 30px rgba(222,167,40,.4), 0 10px 34px rgba(91,63,190,.5)' }, stil, s] as never}
    />
  );
}

export type Ucus = { id: string; x0: number; y0: number; x1: number; y1: number };
const BOYALAR = [
  { renk: NOKTA, boy: 36, gec: 0, dx: 0, dy: 0 },
  { renk: '#1FAABE', boy: 15, gec: 55, dx: -20, dy: 12 },
  { renk: '#DEA728', boy: 11, gec: 95, dx: 22, dy: 6 },
  { renk: '#5B3FBE', boy: 13, gec: 125, dx: 9, dy: 22 },
  { renk: KREM, boy: 6, gec: 160, dx: -9, dy: -14 },
];
const TOPLAN = 170; // kutunun üstünde birikme
const UCUS = 560;

function UcanDamla({ u, d }: { u: Ucus; d: (typeof BOYALAR)[number] }) {
  const b = useSharedValue(0); // birikme
  const p = useSharedValue(0); // uçuş
  useEffect(() => {
    b.set(withDelay(d.gec / 2, withTiming(1, { duration: TOPLAN, easing: easeOut })));
    p.set(withDelay(TOPLAN + d.gec, withTiming(1, { duration: UCUS, easing: Easing.linear })));
    return () => {
      cancelAnimation(b);
      cancelAnimation(p);
    };
    // eslint-disable-next-line react-hooks/exhaustive-deps
  }, []);
  const X = u.x1 + d.dx - u.x0;
  const Y = u.y1 + d.dy - u.y0;
  // Tepe noktası hedefin üstünde kalsın: damla resme yukarıdan düşer
  const H = Math.max(60, Math.min(130, Math.abs(Y) * 0.3)) + Math.max(0, -Y) * 0.25;
  const s = useAnimatedStyle(() => {
    const t = p.get();
    const vx = X;
    const vy = Y - 4 * H * (1 - 2 * t);
    const hiz = t > 0 && t < 1 ? Math.min(1, Math.hypot(vx, vy) / 900) : 0;
    return {
      opacity: t >= 1 ? 0 : Math.min(1, b.get() * 2),
      transform: [
        { translateX: X * t },
        { translateY: Y * t - 4 * H * t * (1 - t) },
        { rotate: `${Math.atan2(vy, vx)}rad` },
        { scaleX: b.get() * (1 + hiz * 0.75) },
        { scaleY: b.get() * (1 - hiz * 0.28) },
      ],
    };
  });
  return <Animated.View style={[{ position: 'absolute', left: u.x0 - d.boy / 2, top: u.y0 - d.boy / 2, width: d.boy, height: d.boy, borderRadius: d.boy / 2, backgroundColor: d.renk }, s]} />;
}

/** İstek gönderilince mürekkep yazı kutusundan sıçrar, resmin yerine düşer. */
export function MurekkepUcusu({ ucus, onIndi, onBitti }: { ucus: Ucus; onIndi: () => void; onBitti: () => void }) {
  useEffect(() => {
    // Ebru, damla suya değerken açılmaya başlasın: ekranın yenilenme payı kadar erken
    const a = setTimeout(onIndi, TOPLAN + UCUS - 70);
    const z = setTimeout(onBitti, TOPLAN + UCUS + 260);
    return () => {
      clearTimeout(a);
      clearTimeout(z);
    };
    // eslint-disable-next-line react-hooks/exhaustive-deps
  }, []);
  return (
    <View pointerEvents="none" style={StyleSheet.absoluteFill} accessible={false}>
      {BOYALAR.map((d, i) => (
        <UcanDamla key={i} u={ucus} d={d} />
      ))}
    </View>
  );
}

/** Bekleme teknesi: damla düşene kadar siyah su, düşünce halkalar açılır ve ebru yayılır. */
function Tekne({ genis, yuksek, dolu }: { genis: number; yuksek: number; dolu: boolean }) {
  const v = useSharedValue(dolu ? 1 : 0);
  const ilk = useRef(true);
  useEffect(() => {
    if (ilk.current && dolu) return;
    ilk.current = false;
    if (dolu) v.set(withTiming(1, { duration: 900, easing: Easing.bezier(0.12, 0.8, 0.3, 1) }));
  }, [dolu, v]);
  const R = Math.hypot(genis, yuksek) / 2 + 4;
  const cx = genis / 2;
  const cy = yuksek / 2;
  const daire = useAnimatedStyle(() => {
    const k = v.get() * R;
    return { left: cx - k, top: cy - k, width: 2 * k, height: 2 * k, borderRadius: k };
  });
  const ic = useAnimatedStyle(() => {
    const k = v.get() * R;
    return { left: k - cx, top: k - cy };
  });
  return (
    <View style={[StyleSheet.absoluteFill, { backgroundColor: '#000', overflow: 'hidden' }]}>
      <Animated.View style={[{ position: 'absolute', overflow: 'hidden' }, daire]}>
        <Animated.View style={[{ position: 'absolute', width: genis, height: yuksek }, ic]}>
          <Yuzen genis={genis} yuksek={yuksek} hiz={5200} />
        </Animated.View>
      </Animated.View>
      {['#EE5A34', '#1FAABE', KREM].map((renk, i) => (
        <Halka key={renk} v={v} renk={renk} i={i} cx={cx} cy={cy} />
      ))}
      {Array.from({ length: 9 }, (_, i) => (
        <Sicrama key={i} v={v} i={i} cx={cx} cy={cy} />
      ))}
    </View>
  );
}
type Deger = ReturnType<typeof useSharedValue<number>>;
function Halka({ v, renk, i, cx, cy }: { v: Deger; renk: string; i: number; cx: number; cy: number }) {
  const s = useAnimatedStyle(() => {
    const t = Math.max(0, v.get() - i * 0.12) / (1 - i * 0.12);
    return { opacity: v.get() > 0 ? (1 - t) * 0.9 : 0, transform: [{ scale: 0.1 + t * (1.5 - i * 0.25) }] };
  });
  return <Animated.View style={[{ position: 'absolute', left: cx - 110, top: cy - 110, width: 220, height: 220, borderRadius: 110, borderWidth: 3, borderColor: renk }, s]} />;
}
function Sicrama({ v, i, cx, cy }: { v: Deger; i: number; cx: number; cy: number }) {
  const aci = (i / 9) * Math.PI * 2 + 0.3;
  const uzak = 62 + (i % 3) * 26;
  const boy = 6 + (i % 4) * 2;
  const s = useAnimatedStyle(() => {
    const t = v.get();
    return { opacity: t > 0 ? 1 - t : 0, transform: [{ translateX: Math.cos(aci) * uzak * t }, { translateY: Math.sin(aci) * uzak * t - 46 * t * (1 - t) }, { scale: 1 - t * 0.5 }] };
  });
  return <Animated.View style={[{ position: 'absolute', left: cx - boy / 2, top: cy - boy / 2, width: boy, height: boy, borderRadius: boy, backgroundColor: BOYALAR[i % 4].renk }, s]} />;
}

export function BicimSec({ secili, onSec }: { secili: Bicim; onSec: (b: Bicim) => void }) {
  return (
    <View style={st.bicimler} accessibilityRole="radiogroup">
      {BICIMLER.map((b) => {
        const k = 17 / Math.max(b.w, b.h);
        const on = b.id === secili;
        return (
          <Pressable
            key={b.id}
            onPress={() => onSec(b.id)}
            hitSlop={{ top: 6, bottom: 6 }}
            style={[st.bicim, on && { backgroundColor: 'rgba(246,240,228,.2)' }]}
            accessibilityRole="radio"
            accessibilityState={{ checked: on }}
            accessibilityLabel={b.ad}
          >
            <View style={{ width: b.w * k, height: b.h * k * (b.id === 'kare' ? 0.94 : 1), borderRadius: 3, borderWidth: 1.6, borderColor: on ? KREM : KREM_SOLUK }} />
          </Pressable>
        );
      })}
    </View>
  );
}

const ORNEK = ['İnce belli bardakta çay, arkada Boğaz, sabah ışığı', 'Üzerinde "HOŞ GELDİN" yazan ahşap tabela', 'Karlı bir Anadolu köyü, bacalardan duman', 'Suluboya: vapurun peşinde martılar'];
export function EbruliOneriler({ onSec }: { onSec: (s: string) => void }) {
  const t = useTheme();
  return (
    <Animated.View entering={FadeIn.duration(260)} style={st.oneriler}>
      {ORNEK.map((o) => (
        <Pressable key={o} onPress={() => onSec(o)} style={({ pressed }) => [st.oneri, { borderColor: t.border, backgroundColor: pressed ? t.hover : t.surface }]}>
          <View style={[st.damla, { width: 7, height: 7 }]} />
          <Text style={{ color: t.text, fontSize: 14.5, lineHeight: 20, fontFamily: fonts.sans, flexShrink: 1 }}>{o}</Text>
        </Pressable>
      ))}
    </Animated.View>
  );
}

/** Asistan tarafındaki çizim: beklerken ebru teknesi, sonra görselin kendisi. */
export function EbruliYanit({ message, streaming, status, onizleme, onRetry, istek, cerceveRef, dolu = true }: { message: Message; streaming?: boolean; status?: string | null; onizleme?: string | null; onRetry?: (id: string) => void; istek?: string; cerceveRef?: Ref<ComponentRef<typeof View>>; dolu?: boolean }) {
  const t = useTheme();
  const { width, height } = useWindowDimensions();
  const [buyuk, setBuyuk] = useState(false);
  const [bozuk, setBozuk] = useState(false);
  const o = oran(message.cizim?.bicim);
  const enCok = Math.min(width - 40, 440, Math.max(240, height * 0.58) * o);
  const adres = message.imageUri ? cizimAdres(message.imageUri) : null;
  const boy = { width: enCok, height: enCok / o };
  const B = Math.min((width - 24) / o, height - 150);
  const surum = message.cizim?.surum;
  const kunye = `Ebruli${surum ? ` ${surum}` : ''} · Yapay zekâ ile çizildi`;
  const paylas = () => adres && cizimPaylas(adres, `ebruli-${message.id.slice(0, 8)}.png`).catch(() => {});
  const dugme = (icon: 'download-outline' | 'share-outline' | 'refresh' | 'expand-outline', ad: string, bas: () => void) => (
    <PressableScale key={ad} onPress={bas} hitSlop={6} activeScale={0.94} style={({ pressed }) => [st.ikon, pressed && { backgroundColor: t.hover }]} accessibilityRole="button" accessibilityLabel={ad}>
      <Ionicons name={icon} size={19} color={t.muted} />
    </PressableScale>
  );
  return (
    <View style={{ marginVertical: 10 }}>
      {streaming || (adres && !bozuk) ? (
        <Pressable ref={cerceveRef} onPress={() => setBuyuk(true)} disabled={!adres} style={[st.cerceve, boy]} accessibilityRole={adres ? 'imagebutton' : undefined} accessibilityLabel={adres ? `${istek ?? 'Çizim'}, büyüt` : undefined}>
          {adres ? null : <Tekne genis={boy.width} yuksek={boy.height} dolu={dolu} />}
          {!adres && onizleme ? <Image source={{ uri: onizleme }} style={[StyleSheet.absoluteFill, boy, { transform: [{ scale: 1.04 }] }]} blurRadius={3} fadeDuration={0} /> : null}
          {adres ? (
            <Animated.View entering={FadeIn.duration(500)} style={StyleSheet.absoluteFill}>
              <Image source={{ uri: adres }} style={boy} resizeMode="cover" onError={() => setBozuk(true)} />
            </Animated.View>
          ) : (
            <View style={st.durum} accessibilityLiveRegion="polite">
              <Text style={{ color: KREM, fontSize: 13.5, lineHeight: 18, fontFamily: fonts.sansMedium }}>{status || 'Hazırlanıyor'}…</Text>
            </View>
          )}
        </Pressable>
      ) : null}
      {bozuk ? <Text style={{ color: t.muted, fontSize: 14, fontFamily: fonts.sans }}>Bu çizim cihazda bulunamadı.</Text> : null}
      {message.error ? (
        <View style={[st.hata, { borderColor: t.border, backgroundColor: t.surface }]}>
          <View style={[st.damla, { width: 8, height: 8 }]} />
          <Text style={{ color: t.text, flex: 1, fontSize: 15, lineHeight: 21, fontFamily: fonts.sans }}>{message.error}</Text>
          {onRetry ? dugme('refresh', 'Yeniden çiz', () => onRetry(message.id)) : null}
        </View>
      ) : null}
      {adres && !streaming && !bozuk ? (
        <View style={{ flexDirection: 'row', alignItems: 'center', width: enCok, marginTop: 6 }}>
          <Text numberOfLines={1} style={{ color: t.faint, fontSize: 12.5, fontFamily: fonts.sans, flex: 1 }}>{kunye}</Text>
          {onRetry ? dugme('refresh', 'Yeniden çiz', () => onRetry(message.id)) : null}
          {dugme('expand-outline', 'Büyüt', () => setBuyuk(true))}
          {dugme(WEB ? 'download-outline' : 'share-outline', WEB ? 'İndir' : 'Kaydet ya da paylaş', paylas)}
        </View>
      ) : null}
      <Modal visible={buyuk && !!adres} transparent animationType="fade" onRequestClose={() => setBuyuk(false)} statusBarTranslucent>
        <View style={st.perde}>
          <Pressable style={StyleSheet.absoluteFill} onPress={() => setBuyuk(false)} accessibilityLabel="Kapat" />
          {adres ? <Image source={{ uri: adres }} style={{ width: B * o, height: B, borderRadius: 6 }} resizeMode="contain" accessibilityLabel={istek} /> : null}
          <Text style={{ color: KREM_SOLUK, fontSize: 13, fontFamily: fonts.sans, marginTop: 14 }}>{kunye}</Text>
          <Pressable onPress={() => setBuyuk(false)} style={st.kapat} accessibilityLabel="Görseli kapat">
            <Ionicons name="close" size={22} color="#fff" />
          </Pressable>
        </View>
      </Modal>
    </View>
  );
}

const st = StyleSheet.create({
  tus: { height: 38, borderRadius: 19, backgroundColor: '#000', borderWidth: 1, alignItems: 'center', justifyContent: 'center', overflow: 'hidden' },
  damla: { width: 11, height: 11, borderRadius: 6, backgroundColor: NOKTA },
  bicimler: { flexDirection: 'row', alignItems: 'center', gap: 2 },
  bicim: { width: 36, height: 34, borderRadius: 11, alignItems: 'center', justifyContent: 'center' },
  oneriler: { width: '100%', maxWidth: 620, alignSelf: 'center', flexDirection: 'row', flexWrap: 'wrap', justifyContent: 'center', gap: 8, paddingHorizontal: 16, marginTop: 12 },
  oneri: { flexDirection: 'row', alignItems: 'center', gap: 9, borderWidth: StyleSheet.hairlineWidth, borderRadius: 14, paddingHorizontal: 13, paddingVertical: 10, maxWidth: '100%' },
  cerceve: { borderRadius: 14, overflow: 'hidden', backgroundColor: '#000' },
  durum: { position: 'absolute', left: 12, bottom: 12, maxWidth: '90%', borderRadius: 999, backgroundColor: 'rgba(0,0,0,.66)', paddingHorizontal: 13, paddingVertical: 7 },
  hata: { flexDirection: 'row', alignItems: 'center', gap: 11, borderWidth: 1, borderRadius: 14, paddingVertical: 11, paddingHorizontal: 14, maxWidth: 520 },
  ikon: { width: 36, height: 36, borderRadius: 18, alignItems: 'center', justifyContent: 'center' },
  perde: { flex: 1, alignItems: 'center', justifyContent: 'center', backgroundColor: 'rgba(0,0,0,.92)' },
  kapat: { position: 'absolute', right: 18, top: 28, width: 42, height: 42, borderRadius: 21, alignItems: 'center', justifyContent: 'center', backgroundColor: 'rgba(255,255,255,.14)' },
});
