# Openstyle Design System

The one canonical design system of **Openstyle Desktop**, **Openstyle Mobile** and **Turnstyle**.

**Live UI Kit:** https://maheidem.github.io/openstyle-design-system/

## What is where

| Path | Content |
|---|---|
| `DESIGN.md` | The rules: philosophy, color fences, anti-patterns, what each app may change |
| `tokens/tokens.json` | Color (light and dark), type, spacing, radius. W3C DTCG `2025.10` |
| `components/<app>.json` | Components of each app, with states and constraints |
| `icons/<app>.json` | Approved icons of each app |
| `consumers/<app>.json` | Where the app is, which of its colors is which token, and the rules that its code must pass |
| `fonts/` | Space Grotesk, Urbanist, JetBrains Mono |
| `docs/STATUS.md` | Adoption of each app, known deviations, open decisions |
| `AGENTS.md` | How to change the system and how to review an app |

`dist/` is generated. The apps keep a copy of the tokens (`design-system.tokens.json`); that copy is never the source.

## Commands

Node 22 or later. There are no dependencies to install.

```bash
npm run validate          # tokens, contrast, contracts and bindings of this repo
npm test                  # tests of the checker
npm run check             # the code of the three apps against the system
npm run check desktop -- --path ../openstyle-ds-adoption   # one app at another path
npm run build             # dist/index.html and dist/targets/web/tokens.css
```

`check` reads the app folders next to this one and never writes to them. It fails on a new deviation. It lists the known ones.

A push to `main` runs `validate` and the tests, then publishes the UI Kit.

## License

MIT
