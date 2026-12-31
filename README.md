# Openstyle Design System

The one canonical design system of **Openstyle Desktop**, **Openstyle Mobile** and **Turnstyle**.

**Live UI Kit:** https://maheidem.github.io/openstyle-design-system/

## What is where

| Path | Content |
|---|---|
| `DESIGN.md` | The rules: philosophy, color fences, anti-patterns, what each app may change |
| `tokens/tokens.json` | Color (light and dark), type, spacing, radius, shadow, motion. W3C DTCG `2025.10` |
| `components/<app>.json` | Components of each app, with states and constraints |
| `icons/<app>.json` | Approved icons of each app |
| `consumers/<app>.json` | Where the app is, which of its colors is which token, and the rules that its code must pass |
| `Package.swift`, `swift/` | Swift package `OpenstyleDesignSystem` for macOS 15: tokens, fonts, icons and components |
| `fonts/` | Space Grotesk, Urbanist, JetBrains Mono |
| `docs/STATUS.md` | Adoption of each app, known deviations, open decisions |
| `AGENTS.md` | How to change the system and how to review an app |

`dist/`, `swift/Sources/OpenstyleDesignSystem/Generated/` and the fonts in `swift/` are generated. Only `dist/` is not committed. The apps keep a copy of the tokens (`design-system.tokens.json`); that copy is never the source.

## Commands

Node 22 or later. There are no dependencies to install.

```bash
npm run validate          # tokens, contrast, contracts and bindings of this repo
npm test                  # tests of the checker
npm run check             # the code of the apps against the system
npm run check desktop -- --path ../openstyle-ds-adoption   # one app at another path
npm run build             # dist/ and the generated part of swift/
swift build && swift test # the Swift package
OS_GALLERY=<folder> swift test --filter gallery   # pictures of all components, light and dark
```

`check` reads the app folders next to this one and never writes to them. It fails on a new deviation. It lists the known ones.

## Use the Swift package

```swift
.package(url: "https://github.com/Maheidem/openstyle-design-system", revision: "<commit>")
```

`Package.swift` is in the root because SwiftPM reads only a root manifest from a git URL. A screen uses the `OS` components, `.osText(...)`, `OSColor`, `OSSpace` and `OSRadius`. `npm run check desktop-macos` finds everything else.

A pull request runs `validate`, the tests, the build and the Swift tests on macOS 15. A push to `main` also runs `validate` and the tests, then publishes the UI Kit.

## License

MIT
