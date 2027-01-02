---
name: Openstyle Design System
version: 1.5.9
liveUrl: https://maheidem.github.io/openstyle-design-system/
tokens: tokens/tokens.json
components:
  mobile: components/mobile.json
  desktop: components/desktop.json
  desktop-macos: components/desktop-macos.json
  turnstyle: components/turnstyle.json
icons:
  mobile: icons/mobile.json
  desktop: icons/desktop.json
  desktop-macos: icons/desktop-macos.json
  turnstyle: icons/turnstyle.json
platforms:
  - android-compose
  - electron-web
  - macos-swiftui
  - html-uikit
---

# DESIGN.md — Openstyle Design System

> Cross-agent design contract for the **Openstyle** product family (Openstyle Desktop, Openstyle Mobile and Turnstyle).
> Compatible with Antigravity/Gemini, Claude Code, Pi, and Codex.

## 1. Philosophy ("Editorial Calm, Zero Panic")

1. **90% neutral paper and ink**: Light canvas `#F6F7F9` + white surface `#FFFFFF` + dark ink `#1D2129` (Dark: `#17181B` / `#1F2126` / `#E8E9EB`). Color is a semantic signal, never wallpaper.
2. **Whitespace is structure**: Generous margins (`20 dp`), spacious Level 0 headers, `≥ 48 dp` search bars and touch targets, and `≥ 52 dp` primary dock buttons.
3. **Two intentional surface modes**:
   - **Index / Collection screens** (*Biblioteca*, *Modelos*) use **Cards** (`10 dp` radius, `1 dp` border, `16 dp` padding, `12 dp` gap).
   - **Document / Stream screens** (*Detalhe da Transcrição*, *Gravação ao Vivo*) use **open editorial flow** directly on canvas with shared `16.5 sp` Urbanist prose.
4. **Single Focus Rule**: Never display two competing Blue Focus highlights at once (e.g., entering inline edit mode recedes playback wash to `0` and dims non-edited rows to `0.40`).

## 2. Strict Semantic Color Fences

- **Coral Fence (`color.live.*` — `#C5352C` / `#E4574D` · Dark `#F07B72`)**: **Exclusively** for live recording signals — brand peak, pulsing `●` dot, 5-bar equalizer, live waveform tip, `■` stop square inside dark-ink primary buttons, and compact `● AO VIVO` badge. A meeting whose microphone went away stays coral while the sound of the computer is still recorded, with a warning beside it. A pause is not coral.
- **Blue Fence (`color.focus.*` — `#2563EB` / `#1D4ED8` / `#E8F1FC` · Dark `#5B8DEF` / `#8FB4F5`)**: **Exclusively** for active playback highlight, scrubber/waveform focus, inline edit focus ring (`1.5 dp`), active model status pill, and multi-select highlight.
- **Feedback (`color.feedback.*`)**: `success` (`#15803D`), `warning` (`#B45309`), `destructive` (`#DC2626` — strictly delete/error outline or confirmation dialogs), `starAccent` (`#D97706` — favorited `★` icon only).

## 3. Explicit Anti-Patterns (Never Ship)

1. Full-width solid red/coral CTA buttons (`Finalizar`, `Voltar à gravação`) or red-bordered card boxes.
2. Stripping Cards from collection/index views into cramped flat lists or shrinking search bars below `48 dp`.
3. Tiny unanchored `←` back icons or `"BIBLIOTECA"` labels next to the back arrow that read like recording titles.
4. Competing blue focus highlights during inline segment editing.
5. Static/dead background recording indicators with no live motion or ticking timer.
6. Rendering `#tag` UI chips or card pills before a proper Folders/Collections model exists. Openstyle Desktop native has folders, so it may show tags: see section 4.
7. Hardcoding raw hex colors or un-tokenized `TextStyle`s in screen code outside theme files.

## 4. What Each App May Change

The tokens, the fences and the anti-patterns apply to all apps. Mobile sizes (`dp`, `48 dp` targets, dock, top bar) apply only to Openstyle Mobile.

| | Openstyle Desktop (Electron) | Openstyle Desktop native | Openstyle Mobile | Turnstyle |
|---|---|---|---|---|
| Titles | Space Grotesk | Space Grotesk | Space Grotesk | Space Grotesk |
| Other text | Urbanist, JetBrains Mono | Urbanist, JetBrains Mono | Urbanist, JetBrains Mono | System font of macOS |
| Type scale | `typography.desktop` | `typography.desktop` | `typography.scale` | Its own |
| Icons | Lucide | SF Symbols, closed catalogue, 5 custom vectors | Material Outlined | SF Symbols |
| Mark | 5-bar waveform, coral peak | 5-bar waveform, coral peak | 5-bar waveform, coral peak | Speech bubble, coral leaf |
| Coral means | Live recording | Live recording | Live recording | The model, in the mark |
| Components | React | Swift package of this repo, never a raw control | Compose | Its own `Kit.swift` |
| Known deviations permitted | Yes, they only go down | None | Yes, they only go down | Yes, they only go down |

Exceptions of Openstyle Desktop native, approved by `openstyle-designsystem-keeper`:

- **AppKit text views.** `NSTableView`, `NSTextView` and their relatives are permitted only in `app/Sources/HotPath/`, for a long transcript that scrolls or an editor. SwiftUI is too slow there. They still take each color, font and space from the package, and all other rules of the check apply in that folder.
- **Menu bar.** `NSMenu`, `NSMenuItem` and `NSStatusItem` are permitted only in `app/Sources/App/`, because macOS draws the menu bar. A menu in a screen is `OSMenuButton`. The image of the status item is `OSMark.menuBarImage(_:)`: a template in the ink of the menu bar, and coral only while a dictation or a meeting is recorded.
- **Measurements of one component.** The size of a switch, the gap of the bars and similar numbers are not tokens. They are in `geometry` in `components/desktop-macos.json`, each with its use. The check fails when the layout code of the package has another number.
- **Drawings.** The custom vectors: the points of the mark and of its menu bar image, the five bars of the equalizer, the arc of the spinner, and the check of the Voice Pill.
- **Tags.** A meeting can show its tags, because this app has folders (section 3, rule 6). Only `OSTagLine` and `OSTagEditor` show them: the name without `#`, neutral, in the head of the meeting and not in the rows of a list.
- **File panels.** The open and save panels are those of macOS, through `OSFilePanel`.

The native app replaces the Electron app. Until then both contracts are valid. At the change, `desktop-macos` becomes the desktop contract and the Electron files leave in the same commit.

A difference that is not in this table or in a contract is a deviation. The open ones are in [`docs/STATUS.md`](docs/STATUS.md).
