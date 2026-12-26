import { Fragment, type ReactNode } from 'react';
import { Platform, Text } from 'react-native';
import Markdown, { MarkdownIt, type RenderRules } from 'react-native-markdown-display';
import { fonts, type Theme } from '../theme';

type Token = {
  type: string;
  tag: string;
  nesting: number;
  content: string;
  markup: string;
  info: string;
  attrs: [string, string][] | null;
  children: Token[] | null;
};

type Props = {
  children: string;
  theme: Theme;
  styles: Record<string, any>;
  rules: RenderRules;
  onLinkPress: (url: string) => boolean;
};

const MD = MarkdownIt({ typographer: true });

const BOX_OPENS = new Set(['blockquote_open', 'table_open']);
const BOX_CLOSES: Record<string, string> = {
  blockquote_open: 'blockquote_close',
  table_open: 'table_close',
};
const PROSE_OPENS = new Set(['paragraph_open', 'heading_open', 'bullet_list_open', 'ordered_list_open']);

function getAttr(t: Token, name: string): string | undefined {
  return t.attrs?.find(([k]) => k === name)?.[1];
}

function renderInline(tokens: Token[] | null, theme: Theme, onLinkPress: (url: string) => boolean, keyPrefix: string): ReactNode[] {
  if (!tokens?.length) return [];
  const out: ReactNode[] = [];
  let i = 0;

  while (i < tokens.length) {
    const tk = tokens[i];
    const key = `${keyPrefix}-${i}`;

    if (tk.type === 'text') {
      out.push(tk.content);
      i++;
    } else if (tk.type === 'softbreak' || tk.type === 'hardbreak') {
      out.push('\n');
      i++;
    } else if (tk.type === 'code_inline') {
      out.push(
        <Text key={key} style={{ fontFamily: fonts.mono, fontSize: 14.5, backgroundColor: theme.codeBg, color: theme.text }}>
          {` ${tk.content} `}
        </Text>,
      );
      i++;
    } else if (tk.type === 'strong_open' || tk.type === 'em_open' || tk.type === 's_open' || tk.type === 'link_open') {
      const closeType = tk.type.replace('_open', '_close');
      const inner: Token[] = [];
      let depth = 1;
      i++;
      while (i < tokens.length && depth > 0) {
        if (tokens[i].type === tk.type) depth++;
        else if (tokens[i].type === closeType) depth--;
        if (depth > 0) inner.push(tokens[i]);
        i++;
      }
      const kids = renderInline(inner, theme, onLinkPress, key);
      if (tk.type === 'strong_open') {
        out.push(<Text key={key} style={{ fontFamily: fonts.sansSemi, fontWeight: 'normal' }}>{kids}</Text>);
      } else if (tk.type === 'em_open') {
        out.push(<Text key={key} style={{ fontStyle: 'italic' }}>{kids}</Text>);
      } else if (tk.type === 's_open') {
        out.push(<Text key={key} style={{ textDecorationLine: 'line-through' }}>{kids}</Text>);
      } else {
        const href = getAttr(tk, 'href');
        out.push(
          <Text
            key={key}
            style={{ color: theme.accent, textDecorationLine: 'underline' }}
            onPress={href ? () => onLinkPress(href) : undefined}
          >
            {kids}
          </Text>,
        );
      }
    } else if (tk.type === 'image') {
      const alt = tk.content || getAttr(tk, 'alt') || '';
      if (alt) out.push(alt);
      i++;
    } else {
      i++;
    }
  }
  return out;
}

function headingStyle(tag: string, theme: Theme) {
  if (tag === 'h1') return { fontSize: 22, lineHeight: 28, fontFamily: fonts.serifMedium, color: theme.text };
  if (tag === 'h2') return { fontSize: 19.5, lineHeight: 27, fontFamily: fonts.serifMedium, color: theme.text };
  return { fontSize: 17, lineHeight: 27, fontFamily: fonts.sansSemi, color: theme.text };
}

function renderList(
  tokens: Token[],
  startIdx: number,
  ordered: boolean,
  depth: number,
  theme: Theme,
  onLinkPress: (url: string) => boolean,
  keyPrefix: string,
): { nodes: ReactNode[]; nextIdx: number } {
  const closeType = ordered ? 'ordered_list_close' : 'bullet_list_close';
  const nodes: ReactNode[] = [];
  let i = startIdx + 1;
  let itemNum = Number(getAttr(tokens[startIdx], 'start') ?? 1) || 1;
  const indent = '  '.repeat(depth);

  while (i < tokens.length && tokens[i].type !== closeType) {
    if (tokens[i].type !== 'list_item_open') {
      i++;
      continue;
    }
    const bullet = ordered ? `${indent}${itemNum++}.  ` : `${indent}${depth === 0 ? '•' : '◦'}  `;
    if (nodes.length > 0) nodes.push('\n');
    nodes.push(<Text key={`${keyPrefix}-b-${i}`} style={{ color: theme.muted }}>{bullet}</Text>);
    i++;
    let firstBlock = true;
    while (i < tokens.length && tokens[i].type !== 'list_item_close') {
      const tk = tokens[i];
      if (tk.type === 'inline') {
        if (!firstBlock) nodes.push('\n' + indent + '    ');
        nodes.push(...renderInline(tk.children, theme, onLinkPress, `${keyPrefix}-li-${i}`));
        firstBlock = false;
        i++;
      } else if (tk.type === 'bullet_list_open' || tk.type === 'ordered_list_open') {
        nodes.push('\n');
        const sub = renderList(tokens, i, tk.type === 'ordered_list_open', depth + 1, theme, onLinkPress, `${keyPrefix}-sub-${i}`);
        nodes.push(...sub.nodes);
        firstBlock = false;
        i = sub.nextIdx;
      } else {
        i++;
      }
    }
    if (i < tokens.length && tokens[i].type === 'list_item_close') i++;
  }
  return { nodes, nextIdx: i + 1 };
}

type Run = { kind: 'prose'; nodes: ReactNode[]; key: string } | { kind: 'box'; raw: string; key: string };

function sliceLines(src: string, map: [number, number] | undefined): string {
  if (!map) return '';
  const lines = src.split('\n');
  return lines.slice(map[0], map[1]).join('\n');
}

function splitRuns(src: string, theme: Theme, onLinkPress: (url: string) => boolean): Run[] {
  const tokens = MD.parse(src, {}) as (Token & { map?: [number, number] | null })[];
  const runs: Run[] = [];
  let prose: ReactNode[] = [];
  let proseIdx = 0;
  let afterHeading = false;

  const flushProse = () => {
    if (!prose.length) return;
    runs.push({ kind: 'prose', nodes: prose, key: `p-${proseIdx++}` });
    prose = [];
    afterHeading = false;
  };

  let i = 0;
  while (i < tokens.length) {
    const tk = tokens[i];

    if (tk.type === 'paragraph_open') {
      if (prose.length > 0) prose.push(afterHeading ? '\n' : '\n\n');
      const inline = tokens[i + 1];
      if (inline?.type === 'inline') {
        prose.push(...renderInline(inline.children, theme, onLinkPress, `par-${i}`));
      }
      afterHeading = false;
      i += 3;
    } else if (tk.type === 'heading_open') {
      if (prose.length > 0) prose.push('\n\n');
      const inline = tokens[i + 1];
      const kids = inline?.type === 'inline' ? renderInline(inline.children, theme, onLinkPress, `h-${i}`) : [];
      prose.push(<Text key={`hd-${i}`} style={headingStyle(tk.tag, theme)}>{kids}</Text>);
      afterHeading = true;
      i += 3;
    } else if (tk.type === 'bullet_list_open' || tk.type === 'ordered_list_open') {
      if (prose.length > 0) prose.push(afterHeading ? '\n' : '\n\n');
      const list = renderList(tokens, i, tk.type === 'ordered_list_open', 0, theme, onLinkPress, `l-${i}`);
      prose.push(...list.nodes);
      afterHeading = false;
      i = list.nextIdx;
    } else if (tk.type === 'fence' || tk.type === 'code_block' || tk.type === 'hr') {
      flushProse();
      let raw = '';
      if (tk.type === 'hr') raw = '---';
      else if (tk.map) raw = sliceLines(src, tk.map);
      else raw = `\`\`\`${tk.info || ''}\n${tk.content}\`\`\``;
      runs.push({ kind: 'box', raw, key: `b-${i}` });
      i++;
    } else if (BOX_OPENS.has(tk.type)) {
      flushProse();
      const closeType = BOX_CLOSES[tk.type];
      const startMap = tk.map ?? undefined;
      let endLine = startMap?.[1];
      let depth = 1;
      let j = i + 1;
      while (j < tokens.length && depth > 0) {
        if (tokens[j].map?.[1] != null) endLine = Math.max(endLine ?? 0, tokens[j].map![1]);
        if (tokens[j].type === tk.type) depth++;
        else if (tokens[j].type === closeType) depth--;
        j++;
      }
      const raw = startMap && endLine != null ? sliceLines(src, [startMap[0], endLine]) : '';
      if (raw.trim()) runs.push({ kind: 'box', raw, key: `b-${i}` });
      i = j;
    } else if (!PROSE_OPENS.has(tk.type)) {
      i++;
    } else {
      i++;
    }
  }
  flushProse();
  return runs;
}

/**
 * Android/iOS'ta ardisik tum paragraf, baslik ve listeleri tek bir <Text selectable>
 * icinde birlestirir; boylece kullanici ek bir dugmeye ihtiyac duymadan dogrudan
 * paragraflar arasi metin secip kopyalayabilir (ChatGPT/Claude deneyimi).
 * Kod kutulari, tablolar, alintilar ve yatay cizgiler mevcut Markdown bileşenine birakilir.
 */
export function RichMarkdown({ children, theme, styles, rules, onLinkPress }: Props) {
  if (Platform.OS === 'web') {
    return (
      <Markdown style={styles} rules={rules} onLinkPress={onLinkPress}>
        {children}
      </Markdown>
    );
  }

  const runs = splitRuns(children, theme, onLinkPress);
  if (!runs.length) return null;

  return (
    <>
      {runs.map((r) =>
        r.kind === 'prose' ? (
          <Text
            key={r.key}
            selectable
            selectionColor={theme.selection}
            style={{ color: theme.body, fontSize: 17, lineHeight: 27, fontFamily: fonts.sans, marginBottom: 10 }}
          >
            {r.nodes.map((n, idx) => (
              <Fragment key={idx}>{n}</Fragment>
            ))}
          </Text>
        ) : (
          <Markdown key={r.key} style={styles} rules={rules} onLinkPress={onLinkPress}>
            {r.raw}
          </Markdown>
        ),
      )}
    </>
  );
}
