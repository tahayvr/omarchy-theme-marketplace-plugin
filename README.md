# Theme Marketplace for Omarchy

Browse the community themes listed on [themes.omarchy.org](https://themes.omarchy.org), then install, switch to, update or remove one without leaving the desktop.

![Theme Marketplace](preview.png)

A wall of theme previews with the selected one written out beside it: its palette, artist, wallpapers, intros and loops, licence and listing date. Filter by dark or light, featured, new, installed or video wallpapers; sort by stars, newest or name; type anywhere to search by name, artist, tag, description or colour. A colour can be a name (`teal`, `violet`) or a hex code (`#ff8800`), which finds the themes with an accent near it, closest first. The curators' collections from the marketplace sit above the grid.

## Install

Needs Omarchy 4.6 or newer.

```bash
omarchy plugin add https://github.com/tahayvr/omarchy-theme-marketplace-plugin --enable
```

Enabling it puts a palette icon on the bar. Move it with `omarchy bar move tahayvr.theme-marketplace --section center`, or take it off the bar and use a keybinding instead.

## Use

Click the bar icon, or bind a key to:

```bash
omarchy-shell shell toggle tahayvr.theme-marketplace '{}'
```

For example, in `~/.config/hypr/bindings.lua` (pick a key that is free on your setup):

```lua
o.bind("SUPER + ALT + T", "Theme marketplace", "omarchy-shell shell toggle tahayvr.theme-marketplace '{}'")
```

The payload can open it pre-filtered: `{"light":true}`, `{"dark":true,"featured":true}`, `{"search":"dune"}`, `{"hue":"blue"}`, `{"search":"#ff8800"}`, `{"collection":"winter"}`, `{"onlyNew":true}`, `{"installed":true}`, `{"video":true}`, `{"favorites":true}`, `{"following":true}`, and `{"refresh":true}` to re-download the catalog first.

| Keys | Action |
| --- | --- |
| Type | Search |
| Arrow keys, Page Up/Down, Home/End | Move |
| Enter (or double-click) | Install the theme, or switch to it if it is installed |
| Ctrl+O | Open the theme's page on themes.omarchy.org |
| Ctrl+P | Update the theme to its newest validated commit (when the Update button shows) |
| Ctrl+S | Cycle the sort order |
| Tab, Shift+Tab | Step through the collections |
| Ctrl+L | Find themes coloured like the selected one |
| Alt+1 to Alt+6 | Toggle Dark, Light, Featured, New, Installed, Video |
| Alt+7, Alt+8 | Toggle Favorites, Following |
| Ctrl+D | Save or unsave the selected theme |
| Ctrl+F | Follow or unfollow its artist |
| Ctrl+N | Turn release alerts on or off |
| Ctrl+B | Show everything by the selected theme's artist |
| Ctrl+G | Jump to a random theme in the list |
| Ctrl+R | Refresh the catalog |
| Esc | Clear the search, then the filters, then close |

## Favorites and following

Hover to preview themes. Click a theme or use the arrow keys to hold your selection while you move to the detail pane. Click another theme to change the selection. Hover previews return when you reopen the marketplace.

Choose **Favorite** under a theme's artist to save it without installing it. Choose **Follow** to see everything that artist publishes. **Favorites** and **Following** above the grid work with search, collections and the other filters. Turn both on to see just your favorites from artists you follow.

**Alerts** starts off. Follow an artist, then turn it on for an Omarchy notification when a new theme appears. The plugin checks the shared catalog at shell startup and every six hours while enabled, even with the browser closed. It uses the same cached catalog as browsing. Ctrl+R checks immediately. Your favorites and follows stay on your machine. Background checks download no previews.

When you enable alerts or follow another artist with alerts on, the plugin fetches the current listing for a starting point. Offline, it waits for a successful check before announcing releases from that artist. Existing listings and updates to the same theme stay quiet. If the notification command fails, the plugin retries on the next check. Several releases in one check produce a single notification. Turn alerts off or unfollow the last artist to stop background checks.

The plugin saves theme slugs, artist logins, alert preferences and release history in `~/.local/state/omarchy/tahayvr.theme-marketplace.json`. This file survives plugin removal.

## How themes are installed

A listed theme is a stranger's repository picked off a wall of previews, so the marketplace installs it more carefully than `omarchy theme install <url>` does:

- **Only colour and art is checked out.** The clone is a sparse, blobless checkout of `colors.toml`, `alacritty.toml`, `light.mode`, the preview image, licence and readme files, and the images and videos directly in `backgrounds/` (plus `backgrounds/intros/` and `backgrounds/loops/`). Scripts, Lua, editor configs and everything else never reach the disk, or even get downloaded. The list is in [`bin/theme-files`](bin/theme-files).
- **It is pinned to the commit the marketplace validated.** The theme is checked out at that exact commit, not its branch, so nothing pushed after validation is installed. A repo that no longer has the commit is refused rather than installed at its latest.
- **It installs under the listed name**, in `~/.config/omarchy/themes/<name>`, and a `.marketplace` marker beside it records the repo and commit (ignored by git and never staged by Omarchy).
- **Your own copies are never touched.** A theme folder without the marker (one you cloned, made, or installed from a URL) or a symlink to your working copy is never installed over or removed from here; the marketplace labels it "Your copy".
- **A failed install changes nothing.** The new copy is built beside the old one and swapped in only once it is pinned and marked.
- Switching applies the theme with `omarchy-theme-set`, which still decides what may be staged out of any installed theme.

## Updating

A marketplace theme stays on its validated commit until it is moved on. When the registry has validated a newer commit, the theme's pane shows an **Update** button (Ctrl+P). It only appears for themes the marketplace installed, and only moves them to a commit the marketplace validated; your own copies never get one. To update every marketplace theme at once:

```bash
bash ~/.config/omarchy/plugins/tahayvr.theme-marketplace/bin/theme-update
```

`omarchy theme update` pulls each theme's branch, which a pinned theme deliberately is not on: it prints "You are not currently on a branch" for marketplace themes and leaves them as they are. That is expected; use the Update button or the command above for those.

## What it runs

Everything runs as you, from the plugin's `bin/` folder or Omarchy's own commands:

| Command | What for |
| --- | --- |
| `bin/theme-catalog` | Downloads and caches the catalog and previews from `https://cdn.themes.omarchy.org` (`curl`), in `~/.cache/tahayvr.theme-marketplace/`, refreshed every six hours or with Ctrl+R |
| `bin/theme-install <name>` | The install described above (`git`, `jq`, `omarchy-git-url-check`, `omarchy-theme-set`) |
| `bin/theme-update [name]` | Moves marketplace themes to their newest validated commit (`git`, `jq`, `omarchy-theme-refresh`) |
| `bin/theme-pinned` | Lists the themes installed from the marketplace |
| `omarchy-theme-set`, `omarchy-theme-remove` | Switch to and remove a theme |
| `omarchy-notification-send` | Announce new themes from followed artists when alerts are on |
| `omarchy-launch-browser` | Open a theme's page |

Fetching a theme's own catalog entry at install time (`/v1/themes/<name>.json`) is how the marketplace counts installs; the request carries nothing about your machine.

## Remove

```bash
omarchy plugin remove tahayvr.theme-marketplace
```

Themes you installed stay in `~/.config/omarchy/themes/` and keep working; remove them with `omarchy theme remove <name>`. The catalog cache is in `~/.cache/tahayvr.theme-marketplace/`.

## Development

```bash
node tests/catalog.test.js
node tests/library.test.js
bash tests/marketplace-test.sh
omarchy plugin validate .
```

`tests/marketplace-test.sh` serves a fixture catalog over `file://` and installs from git repositories it creates, with `omarchy-theme-set` stubbed, so it never touches your themes.

## Licence

Apache-2.0
