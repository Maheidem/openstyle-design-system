# Openstyle Design System: guide for agents

This repo is the source of truth for the UI of Openstyle Desktop, Openstyle Mobile and Turnstyle. Read `DESIGN.md` for the rules and `docs/STATUS.md` for the open deviations.

## Change the system

1. Change it here first, then in the app. Never the other way.
2. Edit `tokens/`, `components/<app>.json` or `icons/<app>.json`. Give each token a `$description` that says when to use it and when not.
3. Run `npm run build && npm run validate && npm test`. Look at `dist/index.html` in light and dark. Commit the files that the build changes in `swift/`.
4. For the Swift package, also run `swift test`, and look at the pictures of `OS_GALLERY=<folder> swift test --filter gallery`.
5. Run `npm run check`.
6. After a push, tell the owner of each app that must sync. Openstyle Mobile: `./scripts/sync-design-system.sh`. Openstyle Desktop, after its branch merges: `pnpm ds:sync`. Turnstyle has no copy: change `app/Sources/App/Theme.swift` by hand. Openstyle Desktop native: change the revision of the package.

A change of `tokens/tokens.json` stops the commits of Openstyle Mobile until it syncs, because its pre-commit hook compares the two files. Put token changes together. `meta.version` there is the version of the tokens: change it only with a token. The version of the package and of the git tag is in `package.json`.

## Review the UI of an app

1. Run `npm run check <app>`, with `-- --path DIR` for a worktree.
2. Compare the change with `components/<app>.json` and the fences in `DESIGN.md`. The check finds colors and banned patterns. It reads text, not Swift types: a color that comes through a function of another module can pass. It does not see layout, states or meaning.
3. Look at the real screen, light and dark.
4. Answer: approved, or a list of deviations with file, line, rule and fix.

## Deviations

- `knownDrift` and `max` in `consumers/<app>.json` hold the deviations that exist today. They only go down. When the check prints `↓`, lower the number.
- `consumers/desktop-macos.json` has no known deviations and each `max` is 0. It stays so.
- To raise one, or to add a name to `palette.local`, write the reason and get the approval of the orchestrator.

## Who decides

Set by Marcos on 2026-12-31, for work that runs through Okto Nexus.

- `style-ecosystem-orchestrator` sets scope and priority. Its approval is enough for edits, commits, push, PRs and merges.
- `openstyle-designsystem-keeper` must approve each change of UI, UX, tokens, icons or components, in all three apps, before it is done.
- `style-ecosystem-ecc-agent` resolves a deadlock, from evidence: files, lines, logs, tests.
- Only Marcos approves a release, an app install on his main Mac, a delete that cannot be undone, and a change of secrets or models on the M3.
