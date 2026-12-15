# Openstyle Design System

> Shared, tool-agnostic, agent-friendly Design System & Living UI Kit for the **Openstyle** product family (**Openstyle Desktop**, **Openstyle Mobile**, and future apps).

**Live Interactive UI Kit:** https://maheidem.github.io/openstyle-design-system/

## Structure

- `tokens/tokens.json` — Canonical design tokens in **W3C DTCG `2025.10`** format (`$value`, `$type`, `$description`), shared across platforms (Light & Dark).
- `components/mobile.json` — Component manifest & state matrices for **Openstyle Mobile** (Android Jetpack Compose). *(Desktop manifest `components/desktop.json` planned next.)*
- `icons/mobile.json` — Curated Material Outlined icon registry and standard size scale.
- `fonts/` — Bundled variable fonts (**Space Grotesk**, **Urbanist**, **JetBrains Mono**).
- `DESIGN.md` — Cross-agent design contract (Antigravity/Gemini, Claude Code, Pi, Codex).
- `scripts/build.mjs` — Zero-dependency compiler that generates `dist/index.html` and copies assets for GitHub Pages.

## Build locally

```bash
node scripts/build.mjs
open dist/index.html
```

## License

MIT
