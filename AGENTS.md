# Theme Marketplace for Omarchy — Agent Context

A third-party Omarchy shell plugin (id `tahayvr.theme-marketplace`, Apache-2.0, author Taha) that browses the theme marketplace at themes.omarchy.org and installs, switches, updates and removes themes. It is a standalone port of the first-class `omarchy.theme-browser` plugin from the omarchy `theme-marketplace` branch (`~/dev/omarchy`, unmerged), and must keep working on a stock Omarchy 4.6+ install without any of that branch's code.

## Repository and releases

- Repository: https://github.com/tahayvr/omarchy-theme-marketplace-plugin (branch `main`); the README's install command points here.
- Released: [v1.0.0](https://github.com/tahayvr/omarchy-theme-marketplace-plugin/releases/tag/v1.0.0), an annotated tag on `main` with a GitHub release. Submitted to the Omarchy plugin marketplace by the owner.
- A release: bump `version` in `manifest.json`, run `omarchy plugin validate .` and both test suites, commit, tag `vX.Y.Z` (annotated), push `main` and the tag, then `gh release create vX.Y.Z --verify-tag`. Only when the owner asks; never move a published tag without asking.

## Layout

| Path | What |
| --- | --- |
| `manifest.json` | kinds `overlay`, `bar-widget`; `keepLoaded: true` |
| `ThemeBrowser.qml` | the overlay (grid, detail pane, keys); a port of the first-class `ThemeBrowser.qml` |
| `ThemeCatalog.js` | pure filtering/sorting/parsing logic, loadable in Node |
| `BarWidget.qml` | bar icon that toggles the overlay |
| `bin/theme-catalog` | catalog + preview cache (`~/.cache/tahayvr.theme-marketplace`), `THEME_MARKETPLACE_CATALOG_URL` overrides the CDN for tests |
| `bin/theme-install` | sparse, pinned install by listed name, writes `.marketplace` |
| `bin/theme-update` | moves pinned themes to the newest validated commit |
| `bin/theme-pinned`, `bin/theme-files` | marker listing; sparse-checkout allowlist |
| `i18n/en.json` | every UI string (`Commons.Translations`) |
| `tests/` | `node tests/catalog.test.js`, `bash tests/marketplace-test.sh` |

## Rules

- The `.marketplace` marker format must stay the same as the first-class one (`schema_version`, `name`, `repo`, `commit`, `installed_at`) so themes installed by either are understood by both.
- QML runs the scripts as `bash <plugin>/bin/<script>`, so exec bits are not relied on. Omarchy's own commands come from `$OMARCHY_PATH/bin`.
- Only rely on commands in Omarchy 4.6.1 (`omarchy-theme-set`, `omarchy-theme-remove`, `omarchy-theme-refresh`, `omarchy-git-url-check`, `omarchy-launch-browser`).
- Never install, switch or update the owner's real themes in a check; the tests stub `omarchy-theme-set`.
- Install for the owner as a copy (no symlinks in plugin folders): `rsync -a --delete --exclude .git --exclude tests ./ ~/.config/omarchy/plugins/tahayvr.theme-marketplace/`, then `omarchy-shell shell summon tahayvr.theme-marketplace '{}'`.
- Commit messages: plain and descriptive, no attribution trailers. Push, tag or release only when the owner asks.
