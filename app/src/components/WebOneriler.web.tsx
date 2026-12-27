import { StyleSheet, Text, View } from 'react-native';
import { LINKS } from '../config';
import { fonts, useTheme } from '../theme';

/** Boş sohbetin altındaki tek satır: ilk mesajdan önce hukuki bildirim, sonra doğrulama uyarısı */
export function WebOneriler({ onaylandi, alcak }: { onaylandi: boolean; alcak: boolean }) {
  const t = useTheme();
  return (
    <View style={[{ alignItems: 'center', justifyContent: 'flex-end', paddingHorizontal: 16 }, alcak ? null : { flex: 1.25 }]}>
      <Text style={[st.not, { color: t.faint }, alcak && { paddingBottom: 6, paddingTop: 4 }]}>
        {onaylandi ? (
          'Yapay zekâ hata yapabilir. Önemli bilgileri doğrulayın.'
        ) : (
          <>
            {'Mesaj göndererek '}
            <a className="mh-ic" href={LINKS.terms} target="_blank" rel="noopener">Kullanım koşullarını</a>
            {' ve yazdıklarınızın '}
            <a className="mh-ic" href={LINKS.kvkk} target="_blank" rel="noopener">KVKK metninde</a>
            {' anlatıldığı gibi işlenmesini kabul edersiniz.'}
          </>
        )}
      </Text>
    </View>
  );
}

const st = StyleSheet.create({
  not: { fontSize: 12, lineHeight: 17, fontFamily: fonts.sans, textAlign: 'center', maxWidth: 600, paddingBottom: 12 },
});
