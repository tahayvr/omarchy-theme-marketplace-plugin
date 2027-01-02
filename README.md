# Theme Marketplace for Omarchy

Browse the community themes listed on [themes.omarchy.org](https://themes.omarchy.org), then install, switch to, update or remove one without leaving the desktop.

![Theme Marketplace](preview.png)

A wall of theme previews with the selected one written out beside it: its palette, artist, wallpapers, intros and loops, license and listing date. Filter by dark or light, featured, installed, video wallpapers, superthemes, your bookmarks or the artists you follow; sort by trending, most installed, stars, newest or name; type anywhere to search by name, artist, tag, description or color. A color can be a name (`teal`, `violet`) or a hex code (`#ff8800`), which finds the themes with an accent near it, closest first. The curators' collections from the marketplace sit above the grid, each in its curators' order. Click the preview in the pane to enlarge it.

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

The payload can open it pre-filtered: `{"light":true}`, `{"dark":true,"featured":true}`, `{"search":"dune"}`, `{"hue":"blue"}`, `{"search":"#ff8800"}`, `{"collection":"winter"}`, `{"onlyNew":true}`, `{"installed":true}`, `{"video":true}`, `{"super":true}`, `{"bookmarks":true}`, `{"following":true}`, and `{"refresh":true}` to re-download the catalog first.

| Keys | Action |
| --- | --- |
| Type | Search |
| Arrow keys, Page Up/Down, Home/End (or a click) | Select a theme |
| Enter (or double-click) | Install the theme, or switch to it if it is installed |
| Ctrl+O | Open the theme's page on themes.omarchy.org |
| Ctrl+P | Update the theme to its newest validated commit (when the Update button shows) |
| Ctrl+S | Cycle the sort order |
| Tab, Shift+Tab | Step through the collections |
| Ctrl+L | Find themes colored like the selected one |
| Alt+1 to Alt+8 | Toggle Dark, Light, Featured, Installed, Video, Superthemes, Bookmarks, Following |
| Ctrl+D | Bookmark the selected theme, or remove its bookmark |
| Ctrl+F | Follow or unfollow its artist |
| Ctrl+N | Turn release alerts on or off |
| Ctrl+B | Show everything by the selected theme's artist |
| Ctrl+G | Jump to a random theme in the list |
| Ctrl+R | Refresh the catalog |
| Esc | Clear the search, then the filters, then close |

## Superthemes

From Omarchy v4.7 a theme can change more of the desktop than its colors: titlebars, the bar, the lock screen, icons, cursors, fonts, a screensaver, a startup sound. The marketplace marks these with a bolt, and the bolt in the toolbar shows just them. **Changes**, in the details, lists what a theme brings. A theme that does not work on older versions says which one it needs; on an older Omarchy it cannot be installed, and a theme you already have is not updated to a version that needs a newer one. Dev and edge builds count as the newest.

## Bookmarks and following

The bookmark beside a theme's name saves it for later without installing it. **Follow**, under the star and install counts, keeps track of everything the theme's artist publishes. The bookmark and person icons in the toolbar show just those themes, and work together with the search, the collections and the other filters.

**Release alerts** are off until you turn them on, from the Following view or with Ctrl+N. While they are on, the plugin checks the catalog when the shell starts and every six hours after, even with the marketplace closed, and sends one Omarchy notification when artists you follow have published new themes; click it to see them. Themes an artist had already listed when you followed them, and updates to a theme, are not announced. When the registry cannot be reached the check is tried again within the hour. Unfollowing the last artist turns alerts off.

Your bookmarks, follows, alert setting and the releases already announced are kept in `~/.config/theme-marketplace/theme-marketplace.json`. Nothing in it is sent anywhere. If the file is ever damaged, it is kept beside it as `theme-marketplace.json.damaged` before a new one is started.

## How themes are installed

A listed theme is a stranger's repository picked off a wall of previews, so the marketplace installs it more carefully than `omarchy theme install <url>` does:

- **Only color and art is checked out.** The clone is a sparse, blobless checkout of `colors.toml`, `theme.toml`, `alacritty.toml`, `light.mode`, the preview image, license and readme files, the images and videos directly in `backgrounds/` (plus its `intros/`, `loops/`, `light/` and `dark/`), and what a supertheme brings: `icons/`, `cursors/`, `fonts/`, `screensaver/` (a shader or a movie), `splash/`, a startup sound, and with a `theme.toml` the SVG and PNG pictures and text art it draws with. Scripts, Lua, editor configs and everything else never reach the disk, or even get downloaded. The list is in [`bin/theme-files`](bin/theme-files).
- **It is pinned to the commit the marketplace validated.** The theme is checked out at that exact commit, not its branch, so nothing pushed after validation is installed. A repo that no longer has the commit is refused rather than installed at its latest.
- **It installs under the listed name**, in `~/.config/omarchy/themes/<name>`, and a marker inside its clone, `.git/omarchy-marketplace`, holds that commit (never staged by Omarchy, and nothing a theme repository can ship itself). It is the same file Omarchy's own marketplace writes. Themes installed by an older version of this plugin, whose marker held JSON, are converted when the shell starts.
- **Your own copies are never touched.** A theme folder without the marker (one you cloned, made, or installed from a URL) or a symlink to your working copy is never installed over or removed from here; the marketplace labels it "Your copy".
- **A failed install changes nothing.** The new copy is built beside the old one and swapped in only once it is pinned and marked.
- Switching applies the theme with `omarchy-theme-set`, which still decides what may be staged out of any installed theme.

## Updating

A marketplace theme stays on its validated commit until it is moved on. When the registry has validated a newer commit, the theme's pane shows an **Update** button (Ctrl+P). So does a theme installed by an older version of this plugin that left out files it now installs, such as `theme.toml`. It only appears for themes the marketplace installed, and only moves them to a commit the marketplace validated; your own copies never get one. The bell in the toolbar counts the themes with an update waiting; click it to see them, with an **Update all** button that updates every marketplace theme at once, as does:

```bash
bash ~/.config/omarchy/plugins/tahayvr.theme-marketplace/bin/theme-update
```

`omarchy theme update` pulls each theme's branch, which a pinned theme deliberately is not on: it prints "You are not currently on a branch" for marketplace themes and leaves them as they are. That is expected; use the Update buttons or the command above for those.

## What it runs

Everything runs as you, from the plugin's `bin/` folder or Omarchy's own commands:

| Command | What for |
| --- | --- |
| `bin/theme-catalog` | Downloads and caches the catalog and previews from `https://cdn.themes.omarchy.org` (`curl`), in `~/.cache/tahayvr.theme-marketplace/`, refreshed every six hours or with Ctrl+R. Also reads the public install counts behind Trending and Most installed from `https://themes.omarchy.org/api/metrics.json`, at most every five minutes |
| `bin/theme-install <name>` | The install described above (`git`, `jq`, `omarchy-git-url-check`, `omarchy-theme-set`) |
| `bin/theme-update [name]` | Moves marketplace themes to their newest validated commit (`git`, `jq`, `omarchy-theme-refresh`) |
| `bin/theme-pinned` | Lists the themes installed from the marketplace |
| `bin/omarchy-release` | Tells which Omarchy release this is, for themes that need a newer one (`omarchy-version`) |
| `omarchy-theme-set`, `omarchy-theme-remove` | Switch to and remove a theme |
| `omarchy-launch-browser` | Open a theme's page |
| `omarchy-notification-send` | Announces new themes from artists you follow, when alerts are on |

Fetching a theme's own catalog entry at install time (`/v1/themes/<name>.json`) is how the marketplace counts installs; the request carries nothing about your machine.

## Remove

```bash
omarchy plugin remove tahayvr.theme-marketplace
```

Themes you installed stay in `~/.config/omarchy/themes/` and keep working; remove them with `omarchy theme remove <name>`. The catalog cache is in `~/.cache/tahayvr.theme-marketplace/`. Your bookmarks and follows also stay, so they are there if you install the plugin again; to remove them:

```bash
rm ~/.config/theme-marketplace/theme-marketplace.json
```

## Development

```bash
node tests/catalog.test.js
node tests/library.test.js
bash tests/marketplace-test.sh
omarchy plugin validate .
```

`tests/marketplace-test.sh` serves a fixture catalog over `file://` and installs from git repositories it creates, with `omarchy-theme-set` stubbed, so it never touches your themes.

## License

Apache-2.0
