# Adoption and open decisions

Checked on 2026-12-31 with `npm run check`. Run it again for the current state.

| App | State | Known deviations |
|---|---|---|
| Openstyle Mobile | Adopted | 0 |
| Turnstyle | Adopted for color. It has no check in its own repo | 1: the progress bar is coral |
| Openstyle Desktop, `main` (3.3.0) | **Not adopted** | 5 colors and 79 lines of code. Its `DESIGN.md` still describes the old cream and olive theme |
| Openstyle Desktop, `feat/design-system-v1` | Adopted, not merged | 21 raw hex colors. Its token copy does not have the speaker colors: run `pnpm ds:sync` |

## The folder that looked like a second system

`openstyle-design-system-v1` was never a design system. It was a git worktree of the desktop app (`Maheidem/openstyle`), on the branch `feat/design-system-v1`, that applies this system to the app. On 2026-12-31 it was renamed to `openstyle-ds-adoption`.

- The branch is on top of `feat/web-review-harness` (PR #497, open).
- Its last commit, `fc2797cb`, is only on this Mac. It has no PR.
- It is 4 commits behind `main`. The merge has one conflict, in `CLAUDE.md`.

## Open decisions

1. **Folder colors.** Mobile uses the speaker colors and the blue of the focus ring. The desktop branch adds five new colors (slate, sage, ochre, plum, sand) that are not tokens. Released desktop uses eight Tailwind colors, with red. Proposal: make the five desktop colors tokens and use them in both apps, because a blue folder dot breaks the Blue Fence.
2. **Coral in Turnstyle.** Its spec permits coral for "a model that works", so its progress bar is coral. The system says that progress is blue. Proposal: keep coral in the mark, and make the bar blue.
3. **Turnstyle values without a token.** Raised surface in dark (`#24272D`), the on and off dots, and card radius 12 where the system has 10. Proposal: add a raised-surface token, use the feedback green for the dot, and use radius 10.
4. **One checker.** Mobile and the desktop branch have their own check scripts with the same rules as `consumers/`. Proposal: after the desktop branch merges, make both call one copy of `scripts/check.mjs`.

At the next change of `tokens/tokens.json`, also add `macos-swiftui` to `meta.platforms`.
