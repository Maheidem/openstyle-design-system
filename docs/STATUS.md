# Adoption and open decisions

Checked on 2026-12-31 with `npm run check`. Run it again for the current state.

| App | State | Known deviations |
|---|---|---|
| Openstyle Mobile | Adopted. It must sync the tokens after each version | 0 |
| Turnstyle | Adopted for color. It has no check in its own repo | 1: the progress bar is coral |
| Openstyle Desktop, `main` (3.3.0) | **Not adopted** | 5 colors and 79 lines of code. Its `DESIGN.md` still describes the old cream and olive theme |
| Openstyle Desktop, `feat/design-system-v1` | Adopted, not merged: draft PR #500, waits for the visual review | 21 raw hex colors |
| Openstyle Desktop native, `apps/mac` on `main` | Dictation, settings, cleanup, models, the first run, the meetings and their search are merged and approved. Folders, people and Ask (phase 3) are in review. The Swift package is at 1.5.9, with the components of all phases | 0, and none are permitted |

## The folder that looked like a second system

`openstyle-design-system-v1` was never a design system. It was a git worktree of the desktop app (`Maheidem/openstyle`), on the branch `feat/design-system-v1`, that applies this system to the app. On 2026-12-31 it was renamed to `openstyle-ds-adoption`.

## Decided on 2026-12-31

- **Folder colors.** Slate, sage, ochre, plum and sand are tokens (`color.folder`). Mobile still uses the speaker colors and the blue of the focus ring: it changes after its sync.
- **Coral in Turnstyle.** Coral stays in the mark. The progress bar becomes blue, in `app/Sources/Transcript/Parts.swift` and in its spec.
- **Raised surface.** `#24272D` is `color.neutral.surfaceRaised`.
- **Native icons.** SF Symbols in a closed catalogue, with custom vectors only for the brand or for a meaning without a symbol.

## Open decisions

1. **Turnstyle values without a token.** The on and off dots, and card radius 12 where the system has 10. Proposal: use the feedback green for the dot, and use radius 10.
2. **One checker.** Mobile and the desktop branch have their own check scripts with the same rules as `consumers/`. Proposal: after the desktop branch merges, make both call one copy of `scripts/check.mjs`.
3. **Mark of the desktop branch.** `brand-mark.tsx` in PR #500 draws other bars than the canonical mark: the center bar is lower than the two next to it. Correct it before the merge.
4. **Minimum macOS of the native app.** The package supports macOS 15. Marcos has not confirmed this minimum, or the end of Windows and Linux.
