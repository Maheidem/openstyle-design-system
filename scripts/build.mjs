#!/usr/bin/env node
/**
 * Deterministic compiler:
 *   tokens/ + components/ + icons/ + consumers/ + fonts/
 *   -> dist/index.html + dist/fonts/ + dist/data/ + dist/targets/web/tokens.css
 *   -> the generated part of swift/ (committed)
 * Zero external dependencies. Cross-agent / tool-agnostic Living UI Kit.
 */
import fs from "node:fs";
import path from "node:path";
import { consumerIds, contrastRatio, readJson, repoRoot } from "./lib.mjs";
import { writeSwift } from "./swift.mjs";

const distDir = path.join(repoRoot, "dist");

const tokens = JSON.parse(fs.readFileSync(path.join(repoRoot, "tokens/tokens.json"), "utf8"));
const icons = JSON.parse(fs.readFileSync(path.join(repoRoot, "icons/mobile.json"), "utf8"));
const consumers = consumerIds().map((id) => ({ id, ...readJson(`consumers/${id}.json`) }));

const esc = (s) =>
  String(s)
    .replaceAll("&", "&amp;")
    .replaceAll("<", "&lt;")
    .replaceAll(">", "&gt;")
    .replaceAll('"', "&quot;");

// Crisp Material Outlined-equivalent inline SVGs (24x24 viewBox)
const ICON_SVG = {
  arrow_back: `<path d="M19 12H5M12 19l-7-7 7-7"/>`,
  arrow_forward: `<path d="M5 12h14M12 5l7 7-7 7"/>`,
  chevron_right: `<path d="M9 18l6-6-6-6"/>`,
  close: `<path d="M18 6L6 18M6 6l12 12"/>`,
  more_vert: `<circle cx="12" cy="5" r="1.5" fill="currentColor" stroke="none"/><circle cx="12" cy="12" r="1.5" fill="currentColor" stroke="none"/><circle cx="12" cy="19" r="1.5" fill="currentColor" stroke="none"/>`,
  tune: `<path d="M4 6h10M18 6h2M14 4v4M4 12h4M12 12h8M8 10v4M4 18h12M20 18h0M16 16v4"/>`,
  mic: `<rect x="9" y="3" width="6" height="11" rx="3"/><path d="M5 11a7 7 0 0 0 14 0M12 18v3M8 21h8"/>`,
  stop: `<rect x="6" y="6" width="12" height="12" rx="2" fill="currentColor" stroke="none"/>`,
  play_arrow: `<polygon points="7,5 19,12 7,19" fill="currentColor" stroke="none"/>`,
  pause: `<rect x="6" y="5" width="4" height="14" rx="1" fill="currentColor" stroke="none"/><rect x="14" y="5" width="4" height="14" rx="1" fill="currentColor" stroke="none"/>`,
  replay_10: `<path d="M12 5V2L7 6l5 4V7a5 5 0 1 1-5 5"/><text x="12" y="15" text-anchor="middle" font-size="6.5" font-family="JetBrains Mono" fill="currentColor" stroke="none" font-weight="700">10</text>`,
  forward_10: `<path d="M12 5V2l5 4-5 4V7a5 5 0 1 0 5 5"/><text x="12" y="15" text-anchor="middle" font-size="6.5" font-family="JetBrains Mono" fill="currentColor" stroke="none" font-weight="700">10</text>`,
  audio_file: `<path d="M14 2H6a2 2 0 0 0-2 2v16a2 2 0 0 0 2 2h12a2 2 0 0 0 2-2V8z"/><polyline points="14 2 14 8 20 8"/><path d="M12 18v-6l4-1v4"/><circle cx="10.5" cy="18" r="1.5"/>`,
  my_location: `<circle cx="12" cy="12" r="3"/><circle cx="12" cy="12" r="7"/><path d="M12 2v3M12 19v3M2 12h3M19 12h3"/>`,
  search: `<circle cx="11" cy="11" r="7"/><path d="M20 20l-4.2-4.2"/>`,
  content_copy: `<rect x="9" y="9" width="11" height="11" rx="2"/><path d="M5 15H4a2 2 0 0 1-2-2V4a2 2 0 0 1 2-2h9a2 2 0 0 1 2 2v1"/>`,
  share: `<circle cx="18" cy="5" r="2.5"/><circle cx="6" cy="12" r="2.5"/><circle cx="18" cy="19" r="2.5"/><path d="M8.2 13.2l7.6 4.4M15.8 6.4l-7.6 4.4"/>`,
  edit: `<path d="M12 20h9"/><path d="M16.5 3.5a2.1 2.1 0 0 1 3 3L7 19l-4 1 1-4z"/>`,
  delete: `<polyline points="3 6 5 6 21 6"/><path d="M19 6l-1 14a2 2 0 0 1-2 2H8a2 2 0 0 1-2-2L5 6"/><path d="M10 11v6M14 11v6M9 6V4a1 1 0 0 1 1-1h4a1 1 0 0 1 1 1v2"/>`,
  restore: `<polyline points="3 6 5 6 21 6"/><path d="M19 6l-1 14a2 2 0 0 1-2 2H8a2 2 0 0 1-2-2L5 6"/><path d="M12 17v-6M9 13l3-3 3 3"/>`,
  select_all: `<rect x="4" y="4" width="16" height="16" rx="2" stroke-dasharray="3 2"/><rect x="8" y="8" width="8" height="8" rx="1"/>`,
  download: `<path d="M12 3v12M7 10l5 5 5-5M4 20h16"/>`,
  star_filled: `<polygon points="12 2 15.1 8.3 22 9.3 17 14.1 18.2 21 12 17.8 5.8 21 7 14.1 2 9.3 8.9 8.3" fill="currentColor" stroke="currentColor"/>`,
  star_outline: `<polygon points="12 2 15.1 8.3 22 9.3 17 14.1 18.2 21 12 17.8 5.8 21 7 14.1 2 9.3 8.9 8.3"/>`,
  check: `<polyline points="20 6 9 17 4 12"/>`,
  info: `<circle cx="12" cy="12" r="9"/><path d="M12 16v-4M12 8h.01"/>`,
  subtitles: `<rect x="3" y="5" width="18" height="14" rx="2"/><path d="M7 13h4M13 13h4M7 16h7"/>`,
  description: `<path d="M14 2H6a2 2 0 0 0-2 2v16a2 2 0 0 0 2 2h12a2 2 0 0 0 2-2V8z"/><polyline points="14 2 14 8 20 8"/><path d="M8 13h8M8 17h6"/>`,
  refresh: `<path d="M21 12a9 9 0 1 1-2.6-6.4L21 8"/><polyline points="21 3 21 8 16 8"/>`,
  schedule: `<circle cx="12" cy="12" r="9"/><polyline points="12 7 12 12 15 14"/>`,
  chevron_up: `<path d="M18 15l-6-6-6 6"/>`,
  chevron_down: `<path d="M6 9l6 6 6-6"/>`,
};

function icon(id, size = 18, cls = "") {
  const body = ICON_SVG[id];
  if (!body) return `<span class="mono-cell" title="No preview drawn yet">—</span>`;
  return `<svg class="ic ${cls}" width="${size}" height="${size}" viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="1.9" stroke-linecap="round" stroke-linejoin="round" aria-hidden="true">${body}</svg>`;
}

const brandMarkSvg = (size = 24) => `
<span class="brand-tile" style="width:${size}px;height:${size}px;border-radius:${Math.max(6, Math.round(size * 0.25))}px;">
  <svg width="${Math.round(size * 0.68)}" height="${Math.round(size * 0.68)}" viewBox="0 0 512 512" aria-hidden="true">
    <rect x="124" y="210" width="40" height="92" rx="20" fill="#FFFFFF"/>
    <rect x="182" y="168" width="40" height="176" rx="20" fill="#FFFFFF"/>
    <rect x="240" y="150" width="40" height="218" rx="20" fill="#FFFFFF"/>
    <rect x="298" y="168" width="40" height="176" rx="20" fill="#FFFFFF"/>
    <rect x="356" y="210" width="40" height="92" rx="20" fill="#FFFFFF"/>
    <circle cx="260" cy="146" r="20" fill="#E4574D"/>
  </svg>
</span>`;

const typoSamples = {
  displayLarge: "Biblioteca",
  headlineLarge: "Alinhamento de Produto · Q4",
  headlineMedium: "Baixe um modelo local Cohere 2.0",
  liveTimer: "04:52",
  transcriptProse: "A mesma prosa confortável guia a leitura no Detalhe e na Gravação ao Vivo.",
  titleMedium: "Gravação · 15 dez. · 15:19",
  bodyMedium: "Gravações ao vivo e áudios importados transcritos localmente no aparelho.",
  bodySmall: "Itens na Lixeira são removidos automaticamente após 30 dias.",
  monoLabel: "04:12 · 1.0×",
  monoEyebrow: "AO VIVO · 07:21 · 15 DEZ, 15:19",
  pageTitle: "Biblioteca",
  documentTitle: "Alinhamento de Produto · Q4",
  sectionTitle: "Excluir permanentemente?",
  prose: "A mesma prosa confortável guia a leitura da transcrição e do resumo.",
  title: "Gravação · 15 dez. · 15:19",
  body: "Gravações transcritas localmente neste Mac.",
  label: "Importar áudio",
  caption: "Toca um som ao iniciar.",
  monoBadge: "Em uso",
};

const typoRows = (scale) => Object.entries(scale)
  .map(([key, t]) => {
    const v = t.$value;
    const pxSize = parseFloat(v.fontSize);
    const pxLine = parseFloat(v.lineHeight);
    const pxTrack = parseFloat(v.letterSpacing);
    const upper = key === "monoEyebrow" || key === "monoBadge" ? "text-transform:uppercase;" : "";
    const tnum = key === "liveTimer" || key === "monoLabel" ? "font-variant-numeric:tabular-nums;" : "";
    return `
      <tr>
        <td class="mono-cell"><strong>${esc(key)}</strong></td>
        <td class="sample-cell">
          <div style="font-family:'${esc(v.fontFamily)}',sans-serif;font-weight:${v.fontWeight};font-size:${pxSize}px;line-height:${pxLine}px;letter-spacing:${pxTrack}px;${upper}${tnum}">
            ${esc(typoSamples[key] || key)}
          </div>
        </td>
        <td class="meta-cell">${esc(v.fontFamily)}</td>
        <td class="mono-cell">${v.fontWeight}</td>
        <td class="mono-cell">${esc(v.fontSize)} / ${esc(v.lineHeight)}</td>
        <td class="mono-cell">${esc(v.letterSpacing)}</td>
        <td class="desc-cell">${esc(t.$description)}</td>
      </tr>`;
  })
  .join("\n");

const colorGroupMeta = [
  { key: "neutral", title: "Neutral — Paper & Ink (Base · ~90% of UI)", badge: "10 TOKENS", note: "Calm canvas, flat surfaces, crisp 1dp hairlines, and high-contrast ink." },
  { key: "live", title: "Coral Fence — Live Recording Signal ONLY", badge: "4 TOKENS · STRICT", note: "Restricted exclusively to brand peak, pulsing ● dot, 5-bar equalizer, live waveform tip, ■ stop icon, and compact AO VIVO badge. Full-width red buttons are banned." },
  { key: "focus", title: "Blue Fence — Active Focus, Progress & Selection ONLY", badge: "4 TOKENS · SINGLE FOCUS", note: "Used for active playback highlight, waveform focus, 1.5dp inline edit ring, active model pill, and multi-select. Never show two competing blue focuses at once." },
  { key: "feedback", title: "Semantic Feedback — Success, Warning, Destructive & Favorite", badge: "4 TOKENS", note: "Paired with icons and helper copy; never rely on color alone." },
  { key: "speaker", title: "Speakers — Diarization Accents", badge: "4 TOKENS", note: "Speaker dot and label only. They never compete with the Coral or Blue fence." },
  { key: "folder", title: "Folders — Desaturated Accents", badge: "5 TOKENS", note: "Folder icon or dot only, next to the folder name. No red and no blue, so they do not break a fence." },
  { key: "material", title: "Material — Desktop Window Tints", badge: "6 TOKENS · DESKTOP", note: "Tints over the window blur of macOS. With Reduce Transparency each pane is opaque." },
  { key: "overlay", title: "Overlay — Voice Pill & Meeting Capsule", badge: "3 TOKENS · DESKTOP", note: "The same in light and dark, because the capsule floats over any app." },
];
const colorCount = colorGroupMeta.reduce((n, g) => n + Object.keys(tokens.color[g.key]).length, 0);

const colorGroupsHtml = colorGroupMeta
  .map((g) => {
    const groupObj = tokens.color[g.key];
    const cards = Object.entries(groupObj)
      .map(([name, tok]) => {
        const lightVal = tok.$value;
        const darkVal = tok.$extensions?.openstyle?.dark || lightVal;
        const isDarkChip = (contrastRatio(lightVal, "#FFFFFF") ?? 0) > 3;
        const darkBg = darkVal.startsWith("rgba") ? `linear-gradient(${darkVal}, ${darkVal}), #1F2126` : darkVal;
        const darkText = darkVal.startsWith("rgba") || ["#17181B", "#1F2126", "#2A2D33", "#3E434E"].includes(darkVal) ? "#E8E9EB" : "#17181B";
        return `
          <div class="swatch-card">
            <div class="swatch-split">
              <div class="swatch-half" style="background:${esc(lightVal)};color:${isDarkChip ? "#FFFFFF" : "#1D2129"};"><span>LIGHT</span></div>
              <div class="swatch-half" style="background:${esc(darkBg)};color:${darkText};"><span>DARK</span></div>
            </div>
            <div class="swatch-body">
              <div class="swatch-token">color.${esc(g.key)}.${esc(name)}</div>
              <div class="swatch-hexes"><code>${esc(lightVal)}</code> · <code>${esc(darkVal)}</code></div>
              <div class="swatch-desc">${esc(tok.$description)}</div>
            </div>
          </div>`;
      })
      .join("\n");
    return `
      <div class="color-group">
        <div class="sub-head">
          <div><h3>${esc(g.title)}</h3><p class="sub-note">${esc(g.note)}</p></div>
          <span class="count-pill">${esc(g.badge)}</span>
        </div>
        <div class="swatch-grid">${cards}</div>
      </div>`;
  })
  .join("\n");

const spacingRowsHtml = Object.entries(tokens.spacing)
  .map(([k, t]) => {
    const dp = parseFloat(t.$value);
    const pct = Math.min(100, Math.round((dp / 32) * 100));
    return `
      <div class="space-row">
        <span class="mono-cell"><strong>${esc(k)}</strong></span>
        <span class="mono-cell">${esc(t.$value)}</span>
        <div class="space-track"><div class="space-fill" style="width:${pct}%"></div></div>
        <span class="desc-cell">${esc(t.$description)}</span>
      </div>`;
  })
  .join("\n");

const radiiHtml = Object.entries(tokens.radius)
  .map(([k, t]) => {
    const v = t.$value.replace("dp", "px");
    return `
      <div class="radius-card">
        <div class="radius-box" style="border-radius:${esc(v)};"></div>
        <div class="mono-cell"><strong>radius.${esc(k)}</strong> · ${esc(t.$value)}</div>
        <div class="desc-cell">${esc(t.$description)}</div>
      </div>`;
  })
  .join("\n");

const iconsTotal = icons.categories.reduce((acc, c) => acc + c.icons.length, 0);
const iconsHtml = icons.categories
  .map((cat) => {
    const items = cat.icons
      .map(
        (ic) => `
      <div class="icon-tile" title="${esc(ic.compose)} — ${esc(ic.usage)}">
        <div class="icon-preview">${icon(ic.id, 22)}</div>
        <div class="icon-name">${esc(ic.id)}</div>
        <div class="icon-size">${esc(ic.size)}</div>
      </div>`,
      )
      .join("\n");
    return `
      <div class="icon-cat">
        <div class="sub-head"><h3>${esc(cat.name)}</h3><span class="count-pill">${cat.icons.length} ICONS</span></div>
        <div class="icon-grid">${items}</div>
      </div>`;
  })
  .join("\n");

const buttonStates = ["Default", "Pressed", "Focused", "Loading", "Disabled"];
const buttonMatrixRows = buttonStates
  .map((st) => {
    const cls = st.toLowerCase();
    const spin = `<span class="spinner" aria-hidden="true"></span>`;
    const primaryIcon = st === "Loading" ? spin : icon("mic", 16);
    const liveIcon = st === "Loading" ? spin : `<span class="sq-coral"></span>`;
    const outlineIcon = st === "Loading" ? spin : icon("audio_file", 16);
    const destrIcon = st === "Loading" ? spin : icon("delete", 16);
    return `
      <tr>
        <td class="state-label">${st}</td>
        <td>
          <div class="btn-pair">
            <span class="os-btn os-btn-primary state-${cls}">${primaryIcon}<span>${st === "Loading" ? "Salvando..." : "Gravar ao vivo"}</span></span>
            <span class="os-icon-btn os-btn-primary state-${cls}">${st === "Loading" ? spin : icon("play_arrow", 16)}</span>
          </div>
        </td>
        <td>
          <div class="btn-pair">
            <span class="os-btn os-btn-primary state-${cls}">${liveIcon}<span>${st === "Loading" ? "Finalizando..." : "Finalizar"}</span></span>
            <span class="os-btn os-btn-primary state-${cls}">${st === "Loading" ? spin : `<span class="dot-coral"></span>`}<span>04:52 · Voltar</span></span>
          </div>
        </td>
        <td>
          <div class="btn-pair">
            <span class="os-btn os-btn-outline state-${cls}">${outlineIcon}<span>Importar</span></span>
            <span class="os-icon-btn os-btn-outline state-${cls}">${st === "Loading" ? spin : icon("share", 16)}</span>
          </div>
        </td>
        <td>
          <div class="btn-pair">
            <span class="os-btn os-btn-destructive state-${cls}">${destrIcon}<span>Excluir</span></span>
          </div>
        </td>
      </tr>`;
  })
  .join("\n");

const inputStates = [
  { key: "default", label: "Default", searchVal: "", searchPlaceholder: "Buscar por título ou palavra transcrita...", searchHelper: "Altura mínima 48dp · borda 1dp neutra", fieldVal: "", fieldPlaceholder: "Digite o título da gravação...", fieldHelper: "Texto auxiliar opcional" },
  { key: "focused", label: "Focused", searchVal: "design", searchPlaceholder: "", searchHelper: "Anel de foco azul 1.5dp (color.focus.ring)", fieldVal: "Alinhamento de Produto", fieldPlaceholder: "", fieldHelper: "Anel de foco azul 1.5dp (color.focus.ring)" },
  { key: "filled", label: "Filled", searchVal: "Cohere 2.0", searchPlaceholder: "", searchHelper: "Ação rápida limpar (×) disponível", fieldVal: "Revisão do Design System", fieldPlaceholder: "", fieldHelper: "Ação rápida limpar (×) disponível" },
  { key: "disabled", label: "Disabled", searchVal: "Busca indisponível", searchPlaceholder: "", searchHelper: "Superfície neutra e baixa ênfase (α 0.55)", fieldVal: "Somente leitura durante transcrição", fieldPlaceholder: "", fieldHelper: "Superfície neutra e baixa ênfase (α 0.55)" },
  { key: "success", label: "Success", searchVal: "3 resultados encontrados", searchPlaceholder: "", searchHelper: "Exibindo 3 gravações correspondentes", fieldVal: "Gravação renomeada", fieldPlaceholder: "", fieldHelper: "Alteração salva localmente com sucesso" },
  { key: "error", label: "Error", searchVal: "Nenhum resultado para 'xyz'", searchPlaceholder: "", searchHelper: "Tente outro termo ou limpe os filtros ativos", fieldVal: "", fieldPlaceholder: "O título não pode ficar vazio", fieldHelper: "Informe pelo menos 1 caractere para salvar" },
];

const inputMatrixRows = inputStates
  .map((s) => {
    const showClear = s.key === "focused" || s.key === "filled";
    const statusIcon =
      s.key === "success"
        ? `<span class="status-ic success">${icon("check", 16)}</span>`
        : s.key === "error"
          ? `<span class="status-ic error">${icon("info", 16)}</span>`
          : showClear
            ? `<span class="status-ic muted">${icon("close", 16)}</span>`
            : "";
    return `
      <tr>
        <td class="state-label">${s.label}</td>
        <td>
          <div class="input-stack">
            <div class="os-search input-${s.key}">
              <span class="input-lead">${icon("search", 17)}</span>
              <span class="input-val ${s.searchVal ? "" : "is-ph"}">${esc(s.searchVal || s.searchPlaceholder)}${s.key === "focused" ? `<span class="caret"></span>` : ""}</span>
              ${statusIcon}
            </div>
            <div class="input-helper helper-${s.key}">${esc(s.searchHelper)}</div>
          </div>
        </td>
        <td>
          <div class="input-stack">
            <div class="os-field input-${s.key}">
              <span class="input-val ${s.fieldVal ? "" : "is-ph"}">${esc(s.fieldVal || s.fieldPlaceholder)}${s.key === "focused" ? `<span class="caret"></span>` : ""}</span>
              ${statusIcon}
            </div>
            <div class="input-helper helper-${s.key}">${esc(s.fieldHelper)}</div>
          </div>
        </td>
      </tr>`;
  })
  .join("\n");

// Written contract of each app: components with their rules, then icons
const contractsHtml = consumers
  .map((app) => {
    const { components, meta } = readJson(app.contract.components);
    const iconSet = readJson(app.contract.icons);
    const cards = components
      .map((comp) => {
        const list = (label, items) => (items?.length ? `<p class="desc-cell"><strong>${label}:</strong> ${items.map((i) => esc(i.label ?? i)).join(" · ")}</p>` : "");
        return `
          <div class="info-card" id="${app.id}-${esc(comp.id)}">
            <div class="sub-head"><h3>${esc(comp.name)}</h3><span class="count-pill neutral">${esc(comp.category)}</span></div>
            <p class="mono-cell">${esc(comp.reactName ?? comp.composeName ?? comp.swiftName)}</p>
            <p class="desc-cell">${esc(comp.description)}</p>
            ${list("Styles", comp.styles)}${list("Variants", comp.variants)}${list("Sizes", comp.sizes)}${list("States", comp.states)}
            <ul class="desc-cell" style="padding-left:18px;margin-top:8px;">${comp.constraints.map((x) => `<li>${esc(x)}</li>`).join("")}</ul>
          </div>`;
      })
      .join("\n");
    const iconRows = iconSet.categories
      .flatMap((cat) => cat.icons)
      .map((ic) => `<tr><td class="mono-cell">${esc(ic.id)}</td><td class="mono-cell">${esc(ic.sfSymbol ?? ic.vector ?? ic.compose ?? ic.lucide)}</td><td class="mono-cell">${esc(ic.size)}</td><td class="desc-cell">${esc(ic.usage)}</td></tr>`)
      .join("\n");
    return `
    <section class="ds-section" id="app-${app.id}">
      <div class="section-banner">
        <h2>${esc(app.app)}: contract</h2>
        <span class="count-pill">${components.length} COMPONENTS</span>
      </div>
      <div class="board">
        <p class="board-lead">${esc(meta.note)}</p>
        <div class="two-col">${cards}</div>
        <div class="sub-head" style="margin-top:24px;"><h3>Icons</h3><span class="count-pill neutral">${esc(iconSet.meta.pack)}</span></div>
        <div class="table-scroll"><table class="spec-table"><thead><tr><th>Id</th><th>Symbol</th><th>Size</th><th>Usage</th></tr></thead><tbody>${iconRows}</tbody></table></div>
      </div>
    </section>`;
  })
  .join("\n");

const html = `<!doctype html>
<html lang="pt-BR" data-theme="light">
<head>
<meta charset="utf-8" />
<meta name="viewport" content="width=device-width, initial-scale=1" />
<title>Openstyle — Design System &amp; Living UI Kit v${esc(tokens.meta.version)}</title>
<style>
  @font-face { font-family: 'Space Grotesk'; src: url('./fonts/space_grotesk.ttf') format('truetype'); font-weight: 300 700; font-display: swap; }
  @font-face { font-family: 'Urbanist'; src: url('./fonts/urbanist.ttf') format('truetype'); font-weight: 300 800; font-style: normal; font-display: swap; }
  @font-face { font-family: 'Urbanist'; src: url('./fonts/urbanist_italic.ttf') format('truetype'); font-weight: 300 700; font-style: italic; font-display: swap; }
  @font-face { font-family: 'JetBrains Mono'; src: url('./fonts/jetbrains_mono.ttf') format('truetype'); font-weight: 400 700; font-display: swap; }

  :root, html[data-theme="light"] {
    --canvas: #ECEFF4;
    --bg: ${tokens.color.neutral.background.$value};
    --surface: ${tokens.color.neutral.surface.$value};
    --fg: ${tokens.color.neutral.foreground.$value};
    --primary: ${tokens.color.neutral.foreground.$value};
    --primary-fg: ${tokens.color.neutral.primaryForeground.$value};
    --secondary: ${tokens.color.neutral.secondary.$value};
    --muted-fg: ${tokens.color.neutral.mutedForeground.$value};
    --border: ${tokens.color.neutral.border.$value};
    --border-soft: rgba(207, 213, 221, 0.65);
    --capsule-bg: ${tokens.color.neutral.darkCapsuleBg.$value};
    --capsule-ink: ${tokens.color.neutral.darkCapsuleInk.$value};

    --live-peak: ${tokens.color.live.brandCoral.$value};
    --live: ${tokens.color.live.signal.$value};
    --live-tint: ${tokens.color.live.tint.$value};
    --live-border: ${tokens.color.live.border.$value};

    --ring: ${tokens.color.focus.ring.$value};
    --focus-ink: ${tokens.color.focus.ink.$value};
    --focus-wash: ${tokens.color.focus.wash.$value};
    --focus-border: ${tokens.color.focus.border.$value};

    --success: ${tokens.color.feedback.success.$value};
    --success-tint: ${tokens.color.feedback.success.$extensions.openstyle.tintLight};
    --warning: ${tokens.color.feedback.warning.$value};
    --warning-tint: ${tokens.color.feedback.warning.$extensions.openstyle.tintLight};
    --destructive: ${tokens.color.feedback.destructive.$value};
    --destructive-tint: ${tokens.color.feedback.destructive.$extensions.openstyle.tintLight};
    --star: ${tokens.color.feedback.starAccent.$value};

    --section-pill-bg: #EEF3FC;
    --section-pill-border: rgba(37, 99, 235, 0.35);
    --shadow-board: 0 2px 12px rgba(29, 33, 41, 0.04);
  }

  html[data-theme="dark"] {
    --canvas: #101114;
    --bg: ${tokens.color.neutral.background.$extensions.openstyle.dark};
    --surface: ${tokens.color.neutral.surface.$extensions.openstyle.dark};
    --fg: ${tokens.color.neutral.foreground.$extensions.openstyle.dark};
    --primary: ${tokens.color.neutral.foreground.$extensions.openstyle.dark};
    --primary-fg: ${tokens.color.neutral.primaryForeground.$extensions.openstyle.dark};
    --secondary: ${tokens.color.neutral.secondary.$extensions.openstyle.dark};
    --muted-fg: ${tokens.color.neutral.mutedForeground.$extensions.openstyle.dark};
    --border: ${tokens.color.neutral.border.$extensions.openstyle.dark};
    --border-soft: rgba(62, 67, 78, 0.7);
    --capsule-bg: ${tokens.color.neutral.darkCapsuleBg.$extensions.openstyle.dark};
    --capsule-ink: ${tokens.color.neutral.darkCapsuleInk.$extensions.openstyle.dark};

    --live-peak: ${tokens.color.live.brandCoral.$extensions.openstyle.dark};
    --live: ${tokens.color.live.signal.$extensions.openstyle.dark};
    --live-tint: ${tokens.color.live.tint.$extensions.openstyle.dark};
    --live-border: ${tokens.color.live.border.$extensions.openstyle.dark};

    --ring: ${tokens.color.focus.ring.$extensions.openstyle.dark};
    --focus-ink: ${tokens.color.focus.ink.$extensions.openstyle.dark};
    --focus-wash: ${tokens.color.focus.wash.$extensions.openstyle.dark};
    --focus-border: ${tokens.color.focus.border.$extensions.openstyle.dark};

    --success: ${tokens.color.feedback.success.$extensions.openstyle.dark};
    --success-tint: ${tokens.color.feedback.success.$extensions.openstyle.tintDark};
    --warning: ${tokens.color.feedback.warning.$extensions.openstyle.dark};
    --warning-tint: ${tokens.color.feedback.warning.$extensions.openstyle.tintDark};
    --destructive: ${tokens.color.feedback.destructive.$extensions.openstyle.dark};
    --destructive-tint: ${tokens.color.feedback.destructive.$extensions.openstyle.tintDark};
    --star: ${tokens.color.feedback.starAccent.$extensions.openstyle.dark};

    --section-pill-bg: rgba(91, 141, 239, 0.14);
    --section-pill-border: rgba(91, 141, 239, 0.42);
    --shadow-board: 0 2px 14px rgba(0, 0, 0, 0.25);
  }

  * { box-sizing: border-box; margin: 0; padding: 0; }
  html { scroll-behavior: smooth; overflow-x: clip; }
  body {
    background: var(--canvas);
    color: var(--fg);
    font-family: 'Urbanist', -apple-system, BlinkMacSystemFont, sans-serif;
    line-height: 1.5;
    -webkit-font-smoothing: antialiased;
    display: flex;
    min-height: 100vh;
    max-width: 100vw;
    overflow-x: clip;
  }

  /* Mobile Sticky Top Bar (hidden on desktop) */
  .mobile-bar {
    display: none;
    position: sticky;
    top: 0;
    z-index: 50;
    background: var(--surface);
    border-bottom: 1px solid var(--border);
  }
  .mobile-bar-top {
    display: flex;
    align-items: center;
    justify-content: space-between;
    padding: 12px 16px;
    gap: 12px;
  }
  .mobile-pills {
    display: flex;
    gap: 6px;
    overflow-x: auto;
    padding: 0 16px 10px;
    -webkit-overflow-scrolling: touch;
    scrollbar-width: none;
  }
  .mobile-pills::-webkit-scrollbar { display: none; }
  .mobile-pill {
    flex-shrink: 0;
    font-size: 12.5px;
    font-weight: 600;
    color: var(--fg);
    text-decoration: none;
    padding: 5px 11px;
    border-radius: 999px;
    background: var(--bg);
    border: 1px solid var(--border);
  }

  /* Desktop Sidebar */
  .sidebar {
    width: 256px;
    flex-shrink: 0;
    position: sticky;
    top: 0;
    height: 100vh;
    overflow-y: auto;
    background: var(--surface);
    border-right: 1px solid var(--border);
    padding: 20px 16px 28px;
    display: flex;
    flex-direction: column;
    gap: 18px;
  }
  .sidebar-brand {
    display: flex;
    align-items: center;
    gap: 11px;
    padding-bottom: 14px;
    border-bottom: 1px solid var(--border-soft);
  }
  .brand-tile {
    display: inline-flex;
    align-items: center;
    justify-content: center;
    background: #1D2129;
    flex-shrink: 0;
    border: 1px solid rgba(255,255,255,0.08);
  }
  .sidebar-title { font-family: 'Space Grotesk', sans-serif; font-weight: 600; font-size: 15px; line-height: 1.2; }
  .sidebar-ver { font-family: 'JetBrains Mono', monospace; font-size: 10.5px; color: var(--muted-fg); margin-top: 2px; }
  .theme-switch {
    display: flex;
    background: var(--bg);
    border: 1px solid var(--border);
    border-radius: 999px;
    padding: 3px;
    gap: 3px;
  }
  .theme-btn {
    flex: 1;
    border: none;
    background: transparent;
    color: var(--muted-fg);
    font-family: 'JetBrains Mono', monospace;
    font-size: 11px;
    font-weight: 600;
    padding: 6px 10px;
    border-radius: 999px;
    cursor: pointer;
    transition: all 0.15s ease;
  }
  .theme-btn.active { background: var(--primary); color: var(--primary-fg); }
  .nav-group-label {
    font-family: 'JetBrains Mono', monospace;
    font-size: 10px;
    font-weight: 600;
    letter-spacing: 0.9px;
    text-transform: uppercase;
    color: var(--muted-fg);
    margin: 0 8px 6px;
  }
  .nav-list { list-style: none; display: flex; flex-direction: column; gap: 2px; }
  .nav-list a {
    display: flex;
    align-items: center;
    justify-content: space-between;
    padding: 7px 10px;
    border-radius: 8px;
    color: var(--fg);
    text-decoration: none;
    font-size: 13.5px;
    font-weight: 500;
  }
  .nav-list a:hover { background: var(--bg); }
  .nav-list a .nav-tag { font-family: 'JetBrains Mono', monospace; font-size: 10px; color: var(--muted-fg); }
  .sidebar-foot {
    margin-top: auto;
    padding-top: 12px;
    border-top: 1px solid var(--border-soft);
    font-family: 'JetBrains Mono', monospace;
    font-size: 10px;
    color: var(--muted-fg);
    line-height: 1.6;
  }
  .sidebar-foot a { color: var(--focus-ink); text-decoration: none; }
  .sidebar-foot a:hover { text-decoration: underline; }

  /* Main canvas */
  .main {
    flex: 1;
    min-width: 0;
    padding: 34px 40px 64px;
    max-width: 1320px;
    margin: 0 auto;
    display: flex;
    flex-direction: column;
    gap: 40px;
  }
  .hero {
    display: flex;
    align-items: flex-end;
    justify-content: space-between;
    gap: 20px;
    flex-wrap: wrap;
    padding-bottom: 20px;
    border-bottom: 1.5px solid var(--border);
  }
  .hero h1 { font-family: 'Space Grotesk', sans-serif; font-size: 32px; font-weight: 500; letter-spacing: -0.64px; line-height: 1.15; }
  .hero p { color: var(--muted-fg); font-size: 14.5px; margin-top: 6px; max-width: 720px; }
  .hero-pills { display: flex; gap: 8px; flex-wrap: wrap; }
  .count-pill {
    display: inline-flex;
    align-items: center;
    font-family: 'JetBrains Mono', monospace;
    font-size: 10.5px;
    font-weight: 600;
    letter-spacing: 0.7px;
    text-transform: uppercase;
    padding: 4px 10px;
    border-radius: 999px;
    background: var(--focus-wash);
    border: 1px solid var(--focus-border);
    color: var(--focus-ink);
    white-space: nowrap;
  }
  .count-pill.neutral { background: var(--surface); border-color: var(--border); color: var(--muted-fg); }

  /* Sections */
  .ds-section { display: flex; flex-direction: column; gap: 14px; scroll-margin-top: 112px; min-width: 0; max-width: 100%; }
  .section-banner {
    display: flex;
    align-items: center;
    justify-content: space-between;
    gap: 10px;
    flex-wrap: wrap;
    padding: 12px 18px;
    border-radius: 12px;
    background: var(--section-pill-bg);
    border: 1.5px dashed var(--section-pill-border);
  }
  .section-banner h2 { font-family: 'Space Grotesk', sans-serif; font-size: 20px; font-weight: 600; letter-spacing: -0.35px; color: var(--focus-ink); }
  .board {
    background: var(--surface);
    border: 1px solid var(--border);
    border-radius: 16px;
    padding: 24px 26px;
    box-shadow: var(--shadow-board);
    min-width: 0;
    max-width: 100%;
  }
  .board-lead { font-size: 13.5px; color: var(--muted-fg); margin-bottom: 18px; max-width: 820px; }
  .sub-head { display: flex; align-items: flex-start; justify-content: space-between; gap: 12px; flex-wrap: wrap; margin-bottom: 12px; }
  .sub-head h3 { font-family: 'Space Grotesk', sans-serif; font-size: 15.5px; font-weight: 600; letter-spacing: -0.2px; }
  .sub-note { font-size: 12.5px; color: var(--muted-fg); margin-top: 2px; }

  .two-col { display: grid; grid-template-columns: 1fr 1fr; gap: 18px; }
  .info-card { background: var(--bg); border: 1px solid var(--border); border-radius: 12px; padding: 18px 20px; }
  .font-specimen-row { display: flex; gap: 18px; align-items: baseline; margin-top: 12px; padding-top: 12px; border-top: 1px solid var(--border-soft); }
  .font-aa { font-size: 38px; line-height: 1; font-weight: 500; }

  /* Scrollable table wrapper for mobile */
  .table-scroll { width: 100%; overflow-x: auto; -webkit-overflow-scrolling: touch; }
  .spec-table { width: 100%; border-collapse: collapse; min-width: 720px; }
  .spec-table th {
    text-align: left;
    font-family: 'JetBrains Mono', monospace;
    font-size: 10.5px;
    font-weight: 600;
    letter-spacing: 0.7px;
    text-transform: uppercase;
    color: var(--muted-fg);
    padding: 10px 12px;
    border-bottom: 1.5px solid var(--border);
    background: var(--bg);
  }
  .spec-table td { padding: 13px 12px; border-bottom: 1px solid var(--border-soft); vertical-align: middle; }
  .spec-table tr:last-child td { border-bottom: none; }
  .mono-cell { font-family: 'JetBrains Mono', monospace; font-size: 11.5px; white-space: nowrap; }
  .meta-cell { font-size: 12.5px; white-space: nowrap; }
  .desc-cell { font-size: 12.5px; color: var(--muted-fg); line-height: 1.4; }
  .sample-cell { min-width: 240px; }
  .state-label {
    font-family: 'JetBrains Mono', monospace;
    font-size: 11px;
    font-weight: 600;
    color: var(--muted-fg);
    text-transform: uppercase;
    letter-spacing: 0.6px;
    white-space: nowrap;
    width: 96px;
  }

  /* Colors */
  .color-group { margin-bottom: 24px; }
  .color-group:last-child { margin-bottom: 0; }
  .swatch-grid { display: grid; grid-template-columns: repeat(auto-fill, minmax(210px, 1fr)); gap: 12px; }
  .swatch-card { border: 1px solid var(--border); border-radius: 10px; overflow: hidden; background: var(--bg); }
  .swatch-split { display: grid; grid-template-columns: 1fr 1fr; height: 50px; border-bottom: 1px solid var(--border-soft); }
  .swatch-half { display: flex; align-items: flex-end; padding: 5px 8px; font-family: 'JetBrains Mono', monospace; font-size: 9px; font-weight: 700; letter-spacing: 0.6px; }
  .swatch-body { padding: 9px 11px; }
  .swatch-token { font-family: 'JetBrains Mono', monospace; font-size: 11px; font-weight: 600; }
  .swatch-hexes { font-family: 'JetBrains Mono', monospace; font-size: 10px; color: var(--muted-fg); margin: 3px 0 5px; word-break: break-word; }
  .swatch-desc { font-size: 11.5px; color: var(--muted-fg); line-height: 1.35; }

  /* Spacing & Radii */
  .space-list { display: flex; flex-direction: column; gap: 10px; }
  .space-row { display: grid; grid-template-columns: 130px 56px 180px 1fr; gap: 12px; align-items: center; }
  .space-track { height: 14px; background: var(--bg); border: 1px solid var(--border-soft); border-radius: 4px; overflow: hidden; }
  .space-fill { height: 100%; background: var(--ring); border-radius: 3px; }
  .radii-grid { display: grid; grid-template-columns: repeat(5, 1fr); gap: 12px; margin-top: 14px; }
  .radius-card { background: var(--bg); border: 1px solid var(--border); border-radius: 10px; padding: 12px; display: flex; flex-direction: column; gap: 8px; }
  .radius-box { width: 44px; height: 44px; background: var(--surface); border: 2px solid var(--fg); }
  .touch-strip { display: grid; grid-template-columns: repeat(3, 1fr); gap: 12px; margin-top: 18px; }
  .touch-card { background: var(--bg); border: 1px solid var(--border); border-radius: 10px; padding: 12px 14px; display: flex; align-items: center; justify-content: space-between; gap: 10px; }

  /* Icons */
  .icon-cat { margin-bottom: 20px; }
  .icon-cat:last-child { margin-bottom: 0; }
  .icon-grid { display: grid; grid-template-columns: repeat(auto-fill, minmax(116px, 1fr)); gap: 10px; }
  .icon-tile { background: var(--bg); border: 1px solid var(--border); border-radius: 10px; padding: 12px 8px; display: flex; flex-direction: column; align-items: center; gap: 6px; text-align: center; }
  .icon-preview { width: 36px; height: 36px; border-radius: 8px; background: var(--surface); border: 1px solid var(--border-soft); display: flex; align-items: center; justify-content: center; color: var(--fg); }
  .icon-name { font-family: 'JetBrains Mono', monospace; font-size: 10.5px; font-weight: 600; }
  .icon-size { font-family: 'JetBrains Mono', monospace; font-size: 9.5px; color: var(--muted-fg); }

  /* Navbar: Top */
  .slot-diagram { display: grid; grid-template-columns: 1fr 1.2fr 1fr; gap: 12px; padding: 16px; background: var(--bg); border: 1px solid var(--border); border-radius: 12px; margin-bottom: 20px; }
  .slot-box { border: 1.5px dashed var(--section-pill-border); background: var(--surface); border-radius: 10px; padding: 12px 14px; }
  .slot-title { font-family: 'JetBrains Mono', monospace; font-size: 10.5px; font-weight: 700; text-transform: uppercase; color: var(--focus-ink); margin-bottom: 8px; }
  .slot-items { list-style: none; display: flex; flex-direction: column; gap: 5px; font-size: 12.5px; color: var(--muted-fg); }
  .nav-examples { display: flex; flex-direction: column; gap: 14px; }
  .nav-ex-row { display: grid; grid-template-columns: 230px 1fr; gap: 16px; align-items: center; }
  .nav-ex-meta strong { display: block; font-size: 13.5px; margin-bottom: 2px; }
  .nav-ex-meta span { font-size: 12px; color: var(--muted-fg); line-height: 1.35; display: block; }
  .phone-bar { background: var(--bg); border: 1px solid var(--border); border-radius: 12px; overflow: hidden; max-width: 440px; width: 100%; }
  .l0-bar { padding: 14px 18px 16px; }
  .l0-top { display: flex; align-items: center; justify-content: space-between; gap: 8px; margin-bottom: 8px; flex-wrap: wrap; }
  .l0-brand { display: flex; align-items: center; gap: 8px; font-family: 'JetBrains Mono', monospace; font-size: 10.5px; font-weight: 600; color: var(--muted-fg); letter-spacing: 0.7px; }
  .l0-title-row { display: flex; align-items: center; justify-content: space-between; gap: 8px; }
  .l0-title { font-family: 'Space Grotesk', sans-serif; font-size: 26px; font-weight: 500; letter-spacing: -0.5px; }
  .l0-sub { font-size: 12.5px; color: var(--muted-fg); margin-top: 3px; }
  .l1-bar { height: 56px; padding: 0 12px; display: flex; align-items: center; justify-content: space-between; border-bottom: 1px solid var(--border-soft); background: var(--bg); }
  .l1-bar.selection { background: var(--focus-wash); border-bottom-color: var(--focus-border); }
  .l1-left, .l1-right { display: flex; align-items: center; gap: 8px; }
  .back-circle { width: 40px; height: 40px; border-radius: 999px; background: var(--surface); border: 1px solid var(--border); display: inline-flex; align-items: center; justify-content: center; color: var(--fg); }
  .nav-ic-btn { width: 36px; height: 36px; border-radius: 999px; display: inline-flex; align-items: center; justify-content: center; color: var(--fg); }
  .nav-search-inline { flex: 1; display: flex; align-items: center; gap: 8px; background: var(--surface); border: 1.5px solid var(--ring); border-radius: 999px; height: 38px; padding: 0 12px; font-size: 13px; min-width: 0; }

  /* Bottom Dock */
  .dock-grid { display: grid; grid-template-columns: repeat(auto-fill, minmax(310px, 1fr)); gap: 14px; }
  .dock-card { background: var(--bg); border: 1px solid var(--border); border-radius: 12px; overflow: hidden; }
  .dock-caption { padding: 8px 14px; font-family: 'JetBrains Mono', monospace; font-size: 10.5px; font-weight: 600; color: var(--muted-fg); border-bottom: 1px solid var(--border-soft); text-transform: uppercase; }
  .dock-row { padding: 12px 14px; display: flex; gap: 10px; background: var(--bg); }
  .dock-row .os-btn { flex: 1; justify-content: center; height: 46px; }

  /* Buttons */
  .btn-pair { display: flex; align-items: center; gap: 8px; flex-wrap: wrap; }
  .os-btn { height: 42px; padding: 0 16px; border-radius: 999px; display: inline-flex; align-items: center; gap: 8px; font-size: 13px; font-weight: 600; white-space: nowrap; border: 1px solid transparent; }
  .os-icon-btn { width: 42px; height: 42px; border-radius: 999px; display: inline-flex; align-items: center; justify-content: center; border: 1px solid transparent; flex-shrink: 0; }
  .os-btn-primary { background: var(--primary); color: var(--primary-fg); }
  .os-btn-outline { background: var(--surface); color: var(--fg); border-color: var(--border); }
  .os-btn-destructive { background: var(--surface); color: var(--destructive); border-color: var(--destructive); }
  .os-btn-primary.state-pressed, .os-icon-btn.os-btn-primary.state-pressed { filter: brightness(0.82); transform: scale(0.98); }
  .os-btn-outline.state-pressed, .os-icon-btn.os-btn-outline.state-pressed { background: var(--secondary); }
  .os-btn-destructive.state-pressed { background: var(--destructive-tint); }
  .state-focused { box-shadow: 0 0 0 3px var(--focus-wash), 0 0 0 1.5px var(--ring); }
  .state-loading { opacity: 0.88; }
  .state-disabled { opacity: 0.42; background: var(--secondary) !important; color: var(--muted-fg) !important; border-color: var(--border) !important; }
  .state-disabled .sq-coral, .state-disabled .dot-coral { background: var(--muted-fg); }

  .dot-coral { width: 8px; height: 8px; border-radius: 50%; background: var(--live-peak); flex-shrink: 0; }
  .sq-coral { width: 9px; height: 9px; border-radius: 2px; background: var(--live-peak); flex-shrink: 0; }
  .spinner { width: 14px; height: 14px; border-radius: 50%; border: 2px solid currentColor; border-top-color: transparent; display: inline-block; animation: spin 0.9s linear infinite; }
  @keyframes spin { to { transform: rotate(360deg); } }

  .ban-strip { margin-top: 16px; padding: 11px 14px; border-radius: 10px; background: var(--live-tint); border: 1px solid var(--live-border); display: flex; align-items: center; justify-content: space-between; gap: 14px; flex-wrap: wrap; font-size: 12.5px; color: var(--live); }
  .btn-banned { height: 36px; padding: 0 14px; border-radius: 999px; background: var(--live); color: #FFFFFF; font-weight: 600; font-size: 12.5px; display: inline-flex; align-items: center; gap: 8px; text-decoration: line-through; opacity: 0.7; }

  /* Inputs */
  .input-stack { display: flex; flex-direction: column; gap: 4px; min-width: 260px; }
  .os-search, .os-field { min-height: 46px; background: var(--surface); border: 1px solid var(--border); padding: 8px 14px; display: flex; align-items: center; gap: 10px; font-size: 13.5px; }
  .os-search { border-radius: 999px; }
  .os-field { border-radius: 10px; }
  .input-lead { color: var(--muted-fg); display: inline-flex; }
  .input-val { flex: 1; display: inline-flex; align-items: center; }
  .input-val.is-ph { color: var(--muted-fg); }
  .caret { display: inline-block; width: 1.5px; height: 16px; background: var(--ring); margin-left: 1px; }
  .input-focused { border: 1.5px solid var(--ring); box-shadow: 0 0 0 3px var(--focus-wash); }
  .input-disabled { background: var(--secondary); opacity: 0.6; }
  .input-success { border: 1.5px solid var(--success); }
  .input-error { border: 1.5px solid var(--destructive); }
  .status-ic { display: inline-flex; }
  .status-ic.success { color: var(--success); }
  .status-ic.error { color: var(--destructive); }
  .status-ic.muted { color: var(--muted-fg); }
  .input-helper { font-size: 11.5px; color: var(--muted-fg); padding-left: 6px; }
  .helper-success { color: var(--success); }
  .helper-error { color: var(--destructive); }

  /* Chips & Badges */
  .pill-row { display: flex; flex-wrap: wrap; gap: 10px; align-items: center; }
  .filter-chip { height: 36px; padding: 0 14px; border-radius: 999px; border: 1px solid var(--border); background: var(--surface); color: var(--fg); font-size: 13px; font-weight: 600; display: inline-flex; align-items: center; gap: 6px; }
  .filter-chip.selected { background: var(--primary); color: var(--primary-fg); border-color: var(--primary); }
  .filter-chip.disabled { background: var(--secondary); color: var(--muted-fg); opacity: 0.55; }
  .filter-chip.omitted { border-style: dashed; color: var(--muted-fg); text-decoration: line-through; opacity: 0.6; }
  .mono-badge { display: inline-flex; align-items: center; gap: 6px; padding: 4px 8px; border-radius: 5px; font-family: 'JetBrains Mono', monospace; font-size: 11px; font-weight: 600; letter-spacing: 0.7px; text-transform: uppercase; }
  .badge-passive { background: var(--focus-wash); border: 1px solid var(--focus-border); color: var(--focus-ink); }
  .badge-live { background: var(--live-tint); border: 1px solid var(--live-border); color: var(--live); }
  .badge-neutral { background: var(--bg); border: 1px solid var(--border); color: var(--muted-fg); }
  .model-pill { display: inline-flex; align-items: center; gap: 6px; padding: 5px 11px; border-radius: 999px; background: var(--focus-wash); border: 1px solid var(--focus-border); color: var(--focus-ink); font-family: 'JetBrains Mono', monospace; font-size: 11px; font-weight: 600; }
  .trash-chip { display: inline-flex; align-items: center; gap: 6px; padding: 6px 11px; border-radius: 999px; background: var(--surface); border: 1px solid var(--border); font-size: 12.5px; font-weight: 600; }

  /* Cards */
  .card-states { display: grid; grid-template-columns: repeat(auto-fill, minmax(250px, 1fr)); gap: 14px; }
  .ed-card { background: var(--surface); border: 1px solid var(--border); border-radius: 10px; padding: 16px; }
  .ed-card.pressed { background: var(--secondary); }
  .ed-card.selected { background: var(--focus-wash); border-color: var(--ring); }
  .ed-card.edit-focus { border: 1.5px solid var(--ring); }
  .ed-card.dashed { border-style: dashed; text-align: center; padding: 22px 16px; }
  .card-meta-line { display: flex; align-items: center; justify-content: space-between; font-family: 'JetBrains Mono', monospace; font-size: 10.5px; font-weight: 600; letter-spacing: 0.6px; color: var(--muted-fg); margin-bottom: 6px; }
  .card-h { font-size: 15.5px; font-weight: 600; margin-bottom: 4px; }
  .card-p { font-size: 13.5px; color: var(--muted-fg); line-height: 1.45; }

  .live-banner { background: var(--surface); border: 1px solid var(--border); border-radius: 10px; padding: 13px 15px; display: flex; align-items: center; justify-content: space-between; gap: 12px; }
  .eq-bars { display: flex; align-items: center; gap: 3px; height: 22px; }
  .eq-bar { width: 3px; border-radius: 2px; background: var(--live-peak); animation: eqPulse 1.1s ease-in-out infinite alternate; }
  .eq-bar:nth-child(2) { animation-delay: 0.15s; }
  .eq-bar:nth-child(3) { animation-delay: 0.3s; }
  .eq-bar:nth-child(4) { animation-delay: 0.45s; }
  .eq-bar:nth-child(5) { animation-delay: 0.2s; }
  @keyframes eqPulse { from { transform: scaleY(0.45); } to { transform: scaleY(1); } }

  /* Progress & Feedback */
  .prog-list { display: flex; flex-direction: column; gap: 12px; }
  .prog-row { display: grid; grid-template-columns: 44px 1fr; gap: 12px; align-items: center; }
  .prog-track { height: 7px; border-radius: 999px; background: var(--secondary); overflow: hidden; }
  .prog-fill { height: 100%; border-radius: 999px; background: var(--ring); }
  .snackbar { background: var(--capsule-bg); color: var(--capsule-ink); border-radius: 10px; padding: 12px 16px; display: flex; align-items: center; justify-content: space-between; gap: 12px; font-size: 13.5px; }
  .snackbar-act { font-weight: 700; color: var(--focus-ink); }
  html[data-theme="light"] .snackbar-act { color: #93C5FD; }
  .dialog-mock { background: var(--surface); border: 1px solid var(--border); border-radius: 14px; padding: 18px 20px; }
  .dialog-actions { display: flex; justify-content: flex-end; gap: 8px; margin-top: 14px; }

  /* Responsive Mobile & Tablet */
  @media (max-width: 960px) {
    body { flex-direction: column; }
    .sidebar { display: none; }
    .mobile-bar { display: block; width: 100%; max-width: 100vw; }
    .main { padding: 18px 14px 48px; gap: 26px; width: 100%; max-width: 100vw; }
    .hero h1 { font-size: 23px; }
    .board { padding: 15px; border-radius: 14px; }
    .two-col, .slot-diagram, .touch-strip, .nav-ex-row { grid-template-columns: 1fr; }
    .radii-grid { grid-template-columns: repeat(2, 1fr); }
    .space-row { grid-template-columns: 100px 44px 1fr; }
    .space-row .desc-cell { grid-column: 1 / -1; }
    .dock-grid { grid-template-columns: 1fr; }
    .info-card { padding: 14px; min-width: 0; }
  }

  @media print {
    .sidebar, .mobile-bar { display: none !important; }
    .main { max-width: 100%; padding: 14px; gap: 22px; }
    .ds-section { break-inside: avoid; }
    .icon-cat, .icon-tile, .color-group, .swatch-card, .nav-ex-row, .dock-card, .info-card, tr { break-inside: avoid; }
  }
</style>
</head>
<body>
  <!-- Mobile Sticky Header -->
  <header class="mobile-bar">
    <div class="mobile-bar-top">
      <div style="display:flex;align-items:center;gap:10px;">
        ${brandMarkSvg(28)}
        <div>
          <div class="sidebar-title">Openstyle</div>
          <div class="sidebar-ver">DESIGN SYSTEM · v${esc(tokens.meta.version)}</div>
        </div>
      </div>
      <div class="theme-switch" role="group" aria-label="Theme mode">
        <button class="theme-btn active" data-theme-btn="light" onclick="setTheme('light')">LIGHT</button>
        <button class="theme-btn" data-theme-btn="dark" onclick="setTheme('dark')">DARK</button>
      </div>
    </div>
    <nav class="mobile-pills" aria-label="Sections">
      <a class="mobile-pill" href="#about">Fonts &amp; Icons</a>
      <a class="mobile-pill" href="#typography">Typography</a>
      <a class="mobile-pill" href="#colors">Colors</a>
      <a class="mobile-pill" href="#spacing">Spacing</a>
      <a class="mobile-pill" href="#icons">Icons</a>
      <a class="mobile-pill" href="#navbar-top">Navbar: Top</a>
      <a class="mobile-pill" href="#navbar-bottom">Navbar: Bottom</a>
      <a class="mobile-pill" href="#button">Button</a>
      <a class="mobile-pill" href="#input">Input</a>
      <a class="mobile-pill" href="#badge-chip">Badge &amp; Chip</a>
      <a class="mobile-pill" href="#card">Cards</a>
      <a class="mobile-pill" href="#progress">Progress</a>
      ${consumers.map((app) => `<a class="mobile-pill" href="#app-${app.id}">${esc(app.app)}</a>`).join("\n      ")}
    </nav>
  </header>

  <!-- Desktop Sidebar -->
  <aside class="sidebar">
    <div class="sidebar-brand">
      ${brandMarkSvg(32)}
      <div>
        <div class="sidebar-title">Openstyle</div>
        <div class="sidebar-ver">DESIGN SYSTEM · v${esc(tokens.meta.version)}</div>
      </div>
    </div>

    <div class="theme-switch" role="group" aria-label="Theme mode">
      <button class="theme-btn active" data-theme-btn="light" onclick="setTheme('light')">LIGHT</button>
      <button class="theme-btn" data-theme-btn="dark" onclick="setTheme('dark')">DARK</button>
    </div>

    <div>
      <div class="nav-group-label">Foundations</div>
      <ul class="nav-list">
        <li><a href="#about">About Fonts &amp; Icons</a></li>
        <li><a href="#typography">Typography <span class="nav-tag">${Object.keys(tokens.typography.scale).length}</span></a></li>
        <li><a href="#colors">Colors <span class="nav-tag">${colorCount}</span></a></li>
        <li><a href="#spacing">Spacing &amp; Radii</a></li>
        <li><a href="#icons">Icons <span class="nav-tag">${iconsTotal}</span></a></li>
      </ul>
    </div>

    <div>
      <div class="nav-group-label">Navigation (Mobile)</div>
      <ul class="nav-list">
        <li><a href="#navbar-top">Navbar: Top <span class="nav-tag">5</span></a></li>
        <li><a href="#navbar-bottom">Navbar: Bottom <span class="nav-tag">5</span></a></li>
      </ul>
    </div>

    <div>
      <div class="nav-group-label">Components (Mobile)</div>
      <ul class="nav-list">
        <li><a href="#button">Button <span class="nav-tag">5×4</span></a></li>
        <li><a href="#input">Input &amp; Search <span class="nav-tag">6×2</span></a></li>
        <li><a href="#badge-chip">Badge &amp; Chip</a></li>
        <li><a href="#card">Card &amp; Surfaces</a></li>
        <li><a href="#progress">Progress &amp; Feedback</a></li>
      </ul>
    </div>

    <div>
      <div class="nav-group-label">Contracts by App</div>
      <ul class="nav-list">
        ${consumers.map((app) => `<li><a href="#app-${app.id}">${esc(app.app)}</a></li>`).join("\n        ")}
      </ul>
    </div>

    <div class="sidebar-foot">
      Machine Contracts:<br/>
      <a href="./data/tokens.json">tokens.json (DTCG)</a>
      ${consumers.map((app) => `<br/><a href="./data/components.${app.id}.json">components.${app.id}.json</a><br/><a href="./data/icons.${app.id}.json">icons.${app.id}.json</a>`).join("")}
    </div>
  </aside>

  <main class="main">
    <header class="hero">
      <div>
        <h1>Openstyle — Design System &amp; Living UI Kit</h1>
        <p>${esc(tokens.meta.philosophy)}</p>
      </div>
      <div class="hero-pills">
        <span class="count-pill">W3C DTCG ${esc(tokens.meta.dtcgVersion)}</span>
        <span class="count-pill neutral">SHARED FOUNDATIONS</span>
        <span class="count-pill neutral">DESKTOP · MOBILE · TURNSTYLE</span>
      </div>
    </header>

    <section class="ds-section" id="about">
      <div class="section-banner">
        <h2>About Fonts &amp; Icons</h2>
        <span class="count-pill">FOUNDATIONS</span>
      </div>
      <div class="board">
        <div class="two-col">
          <div class="info-card">
            <div class="sub-head">
              <div><h3>Bundled Variable Fonts</h3><p class="sub-note">Shared across Desktop &amp; Mobile — zero external font CDNs</p></div>
              <span class="count-pill">3 FAMILIES</span>
            </div>
            <div class="font-specimen-row">
              <span class="font-aa" style="font-family:'Space Grotesk';">Aa</span>
              <div><strong>Space Grotesk</strong><div class="desc-cell">Display &amp; titles (Medium 500, tight tracking)</div></div>
            </div>
            <div class="font-specimen-row">
              <span class="font-aa" style="font-family:'Urbanist';">Aa</span>
              <div><strong>Urbanist</strong><div class="desc-cell">Transcript prose (16.5sp), cards, controls &amp; italic interim drafts</div></div>
            </div>
            <div class="font-specimen-row">
              <span class="font-aa" style="font-family:'JetBrains Mono';font-size:32px;">04:52</span>
              <div><strong>JetBrains Mono</strong><div class="desc-cell">Tabular timers, timestamps, eyebrows &amp; metadata strings</div></div>
            </div>
          </div>
          <div class="info-card">
            <div class="sub-head">
              <div><h3>Iconography Standard</h3><p class="sub-note">${esc(icons.meta.pack)}</p></div>
              <span class="count-pill">${iconsTotal} CURATED</span>
            </div>
            <p class="desc-cell" style="margin-bottom:12px;">Icons are standardized on Material Outlined (with filled Rounded Star for Favorites) across 4 fixed sizes:</p>
            <div class="space-list">
              <div class="space-row" style="grid-template-columns:64px 1fr;"><span class="mono-cell"><strong>14 dp</strong></span><span class="desc-cell">Inline badges &amp; model selector tune icon</span></div>
              <div class="space-row" style="grid-template-columns:64px 1fr;"><span class="mono-cell"><strong>16–18 dp</strong></span><span class="desc-cell">Buttons, search input, card metadata</span></div>
              <div class="space-row" style="grid-template-columns:64px 1fr;"><span class="mono-cell"><strong>20–22 dp</strong></span><span class="desc-cell">TopNavBar actions &amp; generous Back arrow</span></div>
              <div class="space-row" style="grid-template-columns:64px 1fr;"><span class="mono-cell"><strong>24 dp</strong></span><span class="desc-cell">Sticky audio player primary play/pause</span></div>
            </div>
          </div>
        </div>
      </div>
    </section>

    <section class="ds-section" id="typography">
      <div class="section-banner">
        <h2>Typography</h2>
        <span class="count-pill">${Object.keys(tokens.typography.scale).length} STYLES · DYNAMIC TYPE 2.0×</span>
      </div>
      <div class="board">
        <p class="board-lead">Every text style defines explicit proportional <code>sp</code> line-height. All interactive containers use <code>heightIn(min = ...)</code> so text scales cleanly up to <code>font_scale = 2.0</code>.</p>
        <div class="table-scroll">
          <table class="spec-table">
            <thead>
              <tr><th>Token</th><th>Sample</th><th>Family</th><th>Weight</th><th>Size / Line</th><th>Tracking</th><th>Usage</th></tr>
            </thead>
            <tbody>${typoRows(tokens.typography.scale)}</tbody>
          </table>
        </div>
        <div class="sub-head" style="margin-top:24px;"><h3>Desktop Scale</h3><span class="count-pill neutral">${Object.keys(tokens.typography.desktop).length} STYLES · PX = PT</span></div>
        <div class="table-scroll">
          <table class="spec-table">
            <thead>
              <tr><th>Token</th><th>Sample</th><th>Family</th><th>Weight</th><th>Size / Line</th><th>Tracking</th><th>Usage</th></tr>
            </thead>
            <tbody>${typoRows(tokens.typography.desktop)}</tbody>
          </table>
        </div>
      </div>
    </section>

    <section class="ds-section" id="colors">
      <div class="section-banner">
        <h2>Colors</h2>
        <span class="count-pill">${colorCount} TOKENS · LIGHT &amp; DARK</span>
      </div>
      <div class="board">
        <p class="board-lead">Organized by strict semantic fences. Use the <strong>LIGHT / DARK</strong> toggle to preview the entire UI Kit in both themes.</p>
        ${colorGroupsHtml}
      </div>
    </section>

    <section class="ds-section" id="spacing">
      <div class="section-banner">
        <h2>Spacing, Radii &amp; Touch Targets</h2>
        <span class="count-pill">4 DP BASE GRID</span>
      </div>
      <div class="board">
        <div class="sub-head"><h3>Spacing Scale</h3><span class="count-pill neutral">WHITESPACE IS STRUCTURE</span></div>
        <div class="space-list">${spacingRowsHtml}</div>
        <div class="sub-head" style="margin-top:24px;"><h3>Corner Radii</h3><span class="count-pill neutral">5 TOKENS</span></div>
        <div class="radii-grid">${radiiHtml}</div>
        <div class="touch-strip">
          <div class="touch-card"><div><strong>Min Interactive Target</strong><div class="desc-cell">Icons, Back button, Search bar</div></div><span class="count-pill">≥ 48 dp</span></div>
          <div class="touch-card"><div><strong>Min Primary CTA Height</strong><div class="desc-cell">Bottom dock buttons</div></div><span class="count-pill">≥ 52 dp</span></div>
          <div class="touch-card"><div><strong>Level 1 TopNavBar</strong><div class="desc-cell">Uniform child navigation header</div></div><span class="count-pill">≥ 56 dp</span></div>
        </div>
      </div>
    </section>

    <section class="ds-section" id="icons">
      <div class="section-banner">
        <h2>Icons</h2>
        <span class="count-pill">${iconsTotal} ICONS · MATERIAL OUTLINED</span>
      </div>
      <div class="board">
        <p class="board-lead">${esc(icons.meta.standardizationNote)}</p>
        ${iconsHtml}
      </div>
    </section>

    <section class="ds-section" id="navbar-top">
      <div class="section-banner">
        <h2>Navbar: Top</h2>
        <span class="count-pill">3 MODULAR SLOTS · 5 REAL STATES</span>
      </div>
      <div class="board">
        <p class="board-lead">Global navigation hierarchy separating Level 0 (spacious Home header) from standardized Level 1 child bars (<code>56 dp</code> + <code>1 dp</code> bottom hairline + generous <code>48 dp</code> back affordance).</p>
        <div class="sub-head"><h3>Slot Anatomy (Level 1 OpenstyleTopNavBar)</h3><span class="count-pill neutral">CUSTOMIZABLE SLOTS</span></div>
        <div class="slot-diagram">
          <div class="slot-box"><div class="slot-title">Leading Slot</div><ul class="slot-items"><li>• 48dp circular Back (22dp arrow)</li><li>• Close × (Selection / Search)</li><li>• Never show "BIBLIOTECA" text</li></ul></div>
          <div class="slot-box"><div class="slot-title">Center / Context Slot</div><ul class="slot-items"><li>• Clean space (Detail — title hero below)</li><li>• Compact <code>● AO VIVO</code> badge (Live)</li><li>• Screen title / Selection count / Search</li></ul></div>
          <div class="slot-box"><div class="slot-title">Trailing Slot</div><ul class="slot-items"><li>• 1–3 icon actions (★, Search, ⋮)</li><li>• Model/Lang mono (<code>COHERE 2.0 · PT</code>)</li><li>• Select All icon (Selection mode)</li></ul></div>
        </div>

        <div class="sub-head"><h3>Examples — Real Screen Variations</h3><span class="count-pill neutral">5 STATES</span></div>
        <div class="nav-examples">
          <div class="nav-ex-row">
            <div class="nav-ex-meta"><strong>Level 0 · Home (Biblioteca)</strong><span>Header espaçoso em 2 andares preservado: marca + pílula de modelo + título 32sp + Lixeira condicional.</span></div>
            <div class="phone-bar l0-bar">
              <div class="l0-top">
                <div class="l0-brand">${brandMarkSvg(20)}<span>OPENSTYLE · 100% LOCAL</span></div>
                <span class="model-pill"><span style="width:6px;height:6px;border-radius:50%;background:var(--focus-ink);"></span>COHERE 2.0 ${icon("tune", 13)}</span>
              </div>
              <div class="l0-title-row">
                <span class="l0-title">Biblioteca</span>
                <span class="trash-chip">${icon("delete", 15)} Lixeira · 1</span>
              </div>
              <div class="l0-sub">Gravações ao vivo e áudios importados transcritos localmente no aparelho.</div>
            </div>
          </div>

          <div class="nav-ex-row">
            <div class="nav-ex-meta"><strong>Level 1 · Detail (Default)</strong><span>56dp + hairline 1dp. Botão Voltar claro 48dp sem rótulo "BIBLIOTECA"; ações ★, Buscar e ⋮ à direita.</span></div>
            <div class="phone-bar">
              <div class="l1-bar">
                <div class="l1-left"><span class="back-circle">${icon("arrow_back", 20)}</span></div>
                <div class="l1-right">
                  <span class="nav-ic-btn" style="color:var(--star);">${icon("star_filled", 20)}</span>
                  <span class="nav-ic-btn">${icon("search", 20)}</span>
                  <span class="nav-ic-btn">${icon("more_vert", 20)}</span>
                </div>
              </div>
            </div>
          </div>

          <div class="nav-ex-row">
            <div class="nav-ex-meta"><strong>Level 1 · Live Recording</strong><span>Mesma barra 56dp + badge coral discreto ● AO VIVO e contexto de modelo/idioma à direita.</span></div>
            <div class="phone-bar">
              <div class="l1-bar">
                <div class="l1-left">
                  <span class="back-circle">${icon("arrow_back", 20)}</span>
                  <span class="mono-badge badge-live"><span class="dot-coral"></span>AO VIVO</span>
                </div>
                <div class="l1-right"><span class="mono-cell" style="color:var(--muted-fg);">COHERE 2.0 · PT</span></div>
              </div>
            </div>
          </div>

          <div class="nav-ex-row">
            <div class="nav-ex-meta"><strong>Mode · Multi-Select</strong><span>Fundo azul suave (focus.wash), × para sair, contador em azul e ação Selecionar tudo.</span></div>
            <div class="phone-bar">
              <div class="l1-bar selection">
                <div class="l1-left">
                  <span class="nav-ic-btn">${icon("close", 20)}</span>
                  <span class="mono-cell" style="color:var(--focus-ink);font-weight:700;">2 SELECIONADOS</span>
                </div>
                <div class="l1-right"><span class="nav-ic-btn">${icon("select_all", 20)}</span></div>
              </div>
            </div>
          </div>

          <div class="nav-ex-row">
            <div class="nav-ex-meta"><strong>Mode · In-Transcript Search</strong><span>Campo inline ativo com foco azul, contador de ocorrências e setas anterior/próximo.</span></div>
            <div class="phone-bar">
              <div class="l1-bar" style="gap:8px;">
                <div class="nav-search-inline">
                  <span style="color:var(--muted-fg);display:inline-flex;">${icon("search", 16)}</span>
                  <span style="flex:1;overflow:hidden;text-overflow:ellipsis;white-space:nowrap;">design system</span>
                  <span class="mono-cell" style="color:var(--focus-ink);">2/7</span>
                </div>
                <span class="nav-ic-btn" style="width:30px;">${icon("chevron_up", 18)}</span>
                <span class="nav-ic-btn" style="width:30px;">${icon("chevron_down", 18)}</span>
                <span class="nav-ic-btn" style="width:30px;">${icon("close", 18)}</span>
              </div>
            </div>
          </div>
        </div>
      </div>
    </section>

    <section class="ds-section" id="navbar-bottom">
      <div class="section-banner">
        <h2>Navbar: Bottom (Action Dock)</h2>
        <span class="count-pill">MIN 52 DP · 5 COMPOSITIONS</span>
      </div>
      <div class="board">
        <p class="board-lead">Pinned bottom dock separated by a <code>1 dp</code> top hairline. Live actions always use dark-ink <code>PRIMARY</code> with a subtle Coral signal icon — never full-width red.</p>
        <div class="dock-grid">
          <div class="dock-card"><div class="dock-caption">Library · Idle</div><div class="dock-row"><span class="os-btn os-btn-primary">${icon("mic", 17)} Gravar ao vivo</span><span class="os-btn os-btn-outline">${icon("audio_file", 17)} Importar</span></div></div>
          <div class="dock-card"><div class="dock-caption">Library · Recording in Background</div><div class="dock-row"><span class="os-btn os-btn-primary"><span class="dot-coral"></span> 04:52 · Voltar</span><span class="os-btn os-btn-outline">${icon("audio_file", 17)} Importar</span></div></div>
          <div class="dock-card"><div class="dock-caption">Live Recording · Active</div><div class="dock-row"><span class="os-btn os-btn-outline">${icon("pause", 17)} Pausar</span><span class="os-btn os-btn-primary"><span class="sq-coral"></span> Finalizar</span></div></div>
          <div class="dock-card"><div class="dock-caption">Transcript Detail (Player Stays on Top)</div><div class="dock-row"><span class="os-btn os-btn-primary">${icon("content_copy", 16)} Copiar</span><span class="os-btn os-btn-outline">${icon("share", 16)} Compartilhar</span></div></div>
          <div class="dock-card"><div class="dock-caption">Library · Multi-Select Mode</div><div class="dock-row"><span class="os-btn os-btn-destructive">${icon("delete", 17)} Excluir</span><span class="os-btn os-btn-outline">${icon("share", 17)} Compartilhar</span></div></div>
        </div>
      </div>
    </section>

    <section class="ds-section" id="button">
      <div class="section-banner">
        <h2>Button</h2>
        <span class="count-pill">4 STYLES · 5 STATES</span>
      </div>
      <div class="board">
        <p class="board-lead">Pill geometry (<code>999 dp</code>). Every button defines explicit <strong>Default, Pressed, Focused, Loading, and Disabled</strong> states.</p>
        <div class="table-scroll">
          <table class="spec-table">
            <thead>
              <tr><th>State</th><th>Primary (Dark Ink)</th><th>Primary + Live Signal (Coral)</th><th>Outline (Neutral)</th><th>Destructive Outline</th></tr>
            </thead>
            <tbody>${buttonMatrixRows}</tbody>
          </table>
        </div>
        <div class="ban-strip">
          <div><strong>Explicit Anti-Pattern:</strong> Full-width solid coral/red buttons read as critical errors. Deprecated from all primary CTAs.</div>
          <span class="btn-banned">Finalizar (BANIDO)</span>
        </div>
      </div>
    </section>

    <section class="ds-section" id="input">
      <div class="section-banner">
        <h2>Input &amp; Search</h2>
        <span class="count-pill">2 VARIANTS · 6 STATES</span>
      </div>
      <div class="board">
        <p class="board-lead">Minimum height <code>48 dp</code> preserved across all search and text fields. Validation states always combine border color, icon, and helper copy.</p>
        <div class="table-scroll">
          <table class="spec-table">
            <thead>
              <tr><th>State</th><th>Search Pill (radius 999 dp · min 48 dp)</th><th>Text Field / Inline Edit (radius 10 dp)</th></tr>
            </thead>
            <tbody>${inputMatrixRows}</tbody>
          </table>
        </div>
      </div>
    </section>

    <section class="ds-section" id="badge-chip">
      <div class="section-banner">
        <h2>Badge &amp; Chip</h2>
        <span class="count-pill">FILTERS &amp; MONO SIGNALS</span>
      </div>
      <div class="board">
        <div class="two-col">
          <div class="info-card">
            <div class="sub-head"><h3>Filter Chips (Library)</h3><span class="count-pill neutral">4 CLEAN FILTERS</span></div>
            <div class="pill-row">
              <span class="filter-chip selected">Todos (5)</span>
              <span class="filter-chip">Ao vivo</span>
              <span class="filter-chip">Importados</span>
              <span class="filter-chip"><span style="color:var(--star);display:inline-flex;">${icon("star_filled", 14)}</span> Favoritos</span>
              <span class="filter-chip disabled">Desabilitado</span>
              <span class="filter-chip omitted">#tags (ocultas até Pastas)</span>
            </div>
          </div>
          <div class="info-card">
            <div class="sub-head"><h3>Mono Badges &amp; Utility Pills</h3><span class="count-pill neutral">RADIUS 5 DP / 999 DP</span></div>
            <div class="pill-row">
              <span class="mono-badge badge-live"><span class="dot-coral"></span>AO VIVO</span>
              <span class="mono-badge badge-passive">EDITANDO · 00:15</span>
              <span class="mono-badge badge-passive">EDITADO</span>
              <span class="mono-badge badge-neutral">ÁUDIO PAUSADO</span>
              <span class="model-pill"><span style="width:6px;height:6px;border-radius:50%;background:var(--focus-ink);"></span>COHERE 2.0 ${icon("tune", 13)}</span>
              <span class="trash-chip">${icon("delete", 14)} Lixeira · 2</span>
            </div>
          </div>
        </div>
      </div>
    </section>

    <section class="ds-section" id="card">
      <div class="section-banner">
        <h2>Card &amp; Surfaces</h2>
        <span class="count-pill">5 STATES · INDEX VS OPEN FLOW</span>
      </div>
      <div class="board">
        <p class="board-lead">Cards belong on collection/index screens (<strong>Biblioteca</strong>, <strong>Modelos</strong>) with <code>10 dp</code> radius, <code>16 dp</code> padding, and <code>12 dp</code> spacing. Transcript Detail and Live Recording stay unboxed on canvas.</p>
        <div class="card-states">
          <div class="ed-card">
            <div class="card-meta-line"><span>DEFAULT · AO VIVO · 07:21</span><span style="color:var(--star);">${icon("star_filled", 15)}</span></div>
            <div class="card-h">Revisão Design System</div>
            <div class="card-p">Resumo limpo em 2 linhas, sem badges cinzas repetidos e sem #tags soltas...</div>
          </div>
          <div class="ed-card pressed">
            <div class="card-meta-line"><span>PRESSED · ARQUIVO · 54:00</span><span>${icon("star_outline", 15)}</span></div>
            <div class="card-h">Voz 261209 · Arquitetura</div>
            <div class="card-p">Estado de toque suave usando superfície secondary sem elevar sombra.</div>
          </div>
          <div class="ed-card selected">
            <div class="card-meta-line"><span style="color:var(--focus-ink);">SELECTED · MULTI-SELECT</span><span style="color:var(--focus-ink);">${icon("check", 16)}</span></div>
            <div class="card-h">Feedback Beta · Áudio</div>
            <div class="card-p">Wash azul suave + borda 1dp focus.ring indicando seleção ativa.</div>
          </div>
          <div class="ed-card edit-focus">
            <div class="card-meta-line"><span class="mono-badge badge-passive">EDITANDO · 00:15</span><span>FOCO ÚNICO</span></div>
            <div class="card-p" style="color:var(--fg);">Trecho elevado com borda 1.5dp azul enquanto demais trechos esmaecem (α 0.40) e o wash de playback recua a zero.</div>
          </div>
          <div class="ed-card dashed">
            <div class="mono-cell" style="color:var(--focus-ink);margin-bottom:6px;">EMPTY · DASHED STATE</div>
            <div class="card-h">Nenhuma gravação ainda</div>
            <div class="card-p">Toque em Gravar ao vivo ou Importar para começar.</div>
          </div>
        </div>

        <div class="sub-head" style="margin-top:20px;"><h3>Live Background Recording Banner (Calm White Surface)</h3><span class="count-pill neutral">ZERO RED BORDER</span></div>
        <div class="live-banner" style="max-width:480px;">
          <div style="display:flex;align-items:center;gap:12px;">
            <div class="eq-bars" aria-hidden="true">
              <span class="eq-bar" style="height:8px;"></span>
              <span class="eq-bar" style="height:18px;"></span>
              <span class="eq-bar" style="height:12px;"></span>
              <span class="eq-bar" style="height:21px;"></span>
              <span class="eq-bar" style="height:10px;"></span>
            </div>
            <div>
              <div style="font-size:14.5px;font-weight:600;">Gravando em 2º plano</div>
              <div class="mono-cell" style="color:var(--muted-fg);">04:52 · Transcrevendo ao vivo</div>
            </div>
          </div>
          <span class="os-btn os-btn-outline" style="height:34px;padding:0 12px;font-size:12.5px;">Abrir ${icon("arrow_forward", 14)}</span>
        </div>
      </div>
    </section>

    <section class="ds-section" id="progress">
      <div class="section-banner">
        <h2>Progress &amp; Feedback</h2>
        <span class="count-pill">DETERMINISTIC + LIVE MOTION</span>
      </div>
      <div class="board">
        <div class="two-col">
          <div class="info-card">
            <div class="sub-head"><h3>Linear Progress Bar</h3><span class="count-pill neutral">BLUE FENCE</span></div>
            <div class="prog-list">
              <div class="prog-row"><span class="mono-cell">0%</span><div class="prog-track"><div class="prog-fill" style="width:0%"></div></div></div>
              <div class="prog-row"><span class="mono-cell">25%</span><div class="prog-track"><div class="prog-fill" style="width:25%"></div></div></div>
              <div class="prog-row"><span class="mono-cell">65%</span><div class="prog-track"><div class="prog-fill" style="width:65%"></div></div></div>
              <div class="prog-row"><span class="mono-cell">100%</span><div class="prog-track"><div class="prog-fill" style="width:100%;background:var(--success);"></div></div></div>
            </div>
            <div class="sub-head" style="margin-top:18px;"><h3>Snackbar (Undo Action)</h3></div>
            <div class="snackbar">
              <span>1 gravação movida para a Lixeira.</span>
              <span class="snackbar-act">Desfazer</span>
            </div>
          </div>
          <div class="info-card">
            <div class="sub-head"><h3>Destructive Confirmation Dialog</h3><span class="count-pill neutral">EXPLICIT SAFETY</span></div>
            <div class="dialog-mock">
              <div class="card-h">Excluir permanentemente?</div>
              <div class="card-p">Esta ação remove o áudio e a transcrição do aparelho e não pode ser desfeita.</div>
              <div class="dialog-actions">
                <span class="os-btn os-btn-outline" style="height:38px;">Cancelar</span>
                <span class="os-btn os-btn-destructive" style="height:38px;">Excluir</span>
              </div>
            </div>
          </div>
        </div>
      </div>
    </section>
    ${contractsHtml}
  </main>

  <script>
    function setTheme(mode) {
      document.documentElement.setAttribute('data-theme', mode);
      document.querySelectorAll('[data-theme-btn]').forEach((el) => {
        el.classList.toggle('active', el.getAttribute('data-theme-btn') === mode);
      });
    }
    const params = new URLSearchParams(window.location.search);
    if (params.get('theme') === 'dark') setTheme('dark');
  </script>
</body>
</html>
`;

fs.rmSync(distDir, { recursive: true, force: true });
fs.mkdirSync(path.join(distDir, "fonts"), { recursive: true });
fs.mkdirSync(path.join(distDir, "data"), { recursive: true });
fs.mkdirSync(path.join(distDir, "targets/web"), { recursive: true });

fs.writeFileSync(path.join(distDir, "index.html"), html, "utf8");
for (const f of fs.readdirSync(path.join(repoRoot, "fonts"))) {
  fs.copyFileSync(path.join(repoRoot, "fonts", f), path.join(distDir, "fonts", f));
}
fs.copyFileSync(path.join(repoRoot, "tokens/tokens.json"), path.join(distDir, "data/tokens.json"));
for (const app of consumers) {
  fs.copyFileSync(path.join(repoRoot, app.contract.components), path.join(distDir, `data/components.${app.id}.json`));
  fs.copyFileSync(path.join(repoRoot, app.contract.icons), path.join(distDir, `data/icons.${app.id}.json`));
}

// Emit platform target: CSS Custom Properties for Openstyle Desktop / Web
const cssLinesLight = [];
const cssLinesDark = [];
for (const [group, entries] of Object.entries(tokens.color)) {
  for (const [name, tok] of Object.entries(entries)) {
    const kebab = name.replace(/[A-Z]/g, (m) => `-${m.toLowerCase()}`);
    const varName = `--os-${group}-${kebab}`;
    cssLinesLight.push(`  ${varName}: ${tok.$value};`);
    cssLinesDark.push(`  ${varName}: ${tok.$extensions?.openstyle?.dark || tok.$value};`);
    if (tok.$extensions?.openstyle?.tintLight) {
      cssLinesLight.push(`  ${varName}-tint: ${tok.$extensions.openstyle.tintLight};`);
      cssLinesDark.push(`  ${varName}-tint: ${tok.$extensions.openstyle.tintDark || tok.$extensions.openstyle.tintLight};`);
    }
  }
}
for (const [name, tok] of Object.entries(tokens.radius || {})) {
  cssLinesLight.push(`  --os-radius-${name}: ${String(tok.$value).replace("dp", "px")};`);
}
for (const [name, tok] of Object.entries(tokens.spacing || {})) {
  const kebab = name.replace(/[A-Z]/g, (m) => `-${m.toLowerCase()}`);
  cssLinesLight.push(`  --os-space-${kebab}: ${String(tok.$value).replace("dp", "px")};`);
}
const cssShadow = (v) => `${parseFloat(v.offsetX)} ${v.offsetY} ${v.blur} ${v.color}`;
cssLinesLight.push(`  --os-shadow-card: ${cssShadow(tokens.shadow.floating.$value)};`);
cssLinesDark.push(`  --os-shadow-card: ${cssShadow(tokens.shadow.floating.$extensions.openstyle.dark)};`);
const tokensCss = `/* Auto-generated from tokens/tokens.json (Openstyle Design System v${tokens.meta.version}) */\n:root {\n${cssLinesLight.join("\n")}\n}\n\n.dark {\n${cssLinesDark.join("\n")}\n}\n`;
fs.writeFileSync(path.join(distDir, "targets/web/tokens.css"), tokensCss, "utf8");
writeSwift();

console.log(`Built ${path.join(distDir, "index.html")} (${Buffer.byteLength(html, "utf8")} bytes) + fonts + data + targets/web/tokens.css + swift/`);
