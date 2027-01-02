#!/bin/bash

# Installing a listed theme pins it to the commit the marketplace validated, and
# everything downstream -- updating it, listing it, browsing past it -- depends
# on that pin and on the marker left beside it. Exercised against a catalog
# served over file:// and repositories created here, with theme staging
# stubbed, so the clone, the checkout and the marker are the real ones.
#
# Run with: bash tests/marketplace-test.sh
# Needs git, jq, and Omarchy's omarchy-git-url-check (from $OMARCHY_PATH/bin).

set -euo pipefail

PLUGIN="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/.." && pwd)"
FIXTURES="$PLUGIN/tests/fixtures"
OMARCHY_BIN="${OMARCHY_PATH:-/usr/share/omarchy}/bin"

pass() { printf 'ok - %s\n' "$1"; }

fail() {
  [[ -n ${2:-} ]] && printf '%s\n' "$2" >&2
  printf 'not ok - %s\n' "$1" >&2
  exit 1
}

assert_contains() {
  [[ $2 == *"$3"* ]] || fail "$1" "expected to contain: $3"$'\n'"actual:"$'\n'"$2"
  pass "$1"
}

assert_equal() {
  [[ $2 == "$3" ]] || fail "$1" "expected: $3"$'\n'"actual:   $2"
  pass "$1"
}

for command in git jq; do
  command -v "$command" >/dev/null || fail "$command is required"
done
[[ -x $OMARCHY_BIN/omarchy-git-url-check ]] || fail "omarchy-git-url-check is required (set OMARCHY_PATH)"

install_theme() { bash "$PLUGIN/bin/theme-install" "$@"; }
update_themes() { bash "$PLUGIN/bin/theme-update" "$@"; }
catalog() { bash "$PLUGIN/bin/theme-catalog" "$@"; }
pinned() { bash "$PLUGIN/bin/theme-pinned" "$@"; }
theme_files() { bash "$PLUGIN/bin/theme-files" "$@"; }

# --- setup ------------------------------------------------------------------

TMP=$(mktemp -d)
server=""
trap '[[ -z $server ]] || kill "$server" 2>/dev/null; rm -rf "$TMP"' EXIT

HOME_DIR="$TMP/home"
CDN="$TMP/cdn"
STUBS="$TMP/stubs"
THEMES="$HOME_DIR/.config/omarchy/themes"
CALLS="$TMP/calls"

declare -A REPOS COMMITS

mkdir -p "$THEMES" "$HOME_DIR/.local/state/omarchy/current" "$CDN/v1" "$STUBS"

# Two commits each, so a test can pin to the older one and watch an update move.
make_repo() {
  local name="$1"
  local dir="$TMP/repos/omarchy-$name-theme"

  mkdir -p "$dir/backgrounds/intros" "$dir/backgrounds/loops" "$dir/docs"
  printf 'accent = "#3355ff"\nbackground = "#0b0b13"\n' >"$dir/colors.toml"
  printf 'preview\n' >"$dir/preview.png"
  printf 'shell\n' >"$dir/shell.lock.toml"
  printf 'wallpaper\n' >"$dir/backgrounds/one.jpg"
  printf 'intro\n' >"$dir/backgrounds/intros/one.mp4"
  printf 'loop\n' >"$dir/backgrounds/loops/one.mp4"
  printf 'unlock\n' >"$dir/unlock.png"
  printf 'Yaru-blue\n' >"$dir/icons.theme"
  printf 'notes\n' >"$dir/backgrounds/notes.txt"
  printf 'gallery\n' >"$dir/docs/screenshot.png"
  printf 'vim.cmd\n' >"$dir/neovim.lua"

  git -C "$dir" init --quiet -b master
  git -C "$dir" -c user.email=t@e -c user.name=t add -A
  git -C "$dir" -c user.email=t@e -c user.name=t commit --quiet -m first
  printf 'accent = "#4466ff"\nbackground = "#0b0b13"\n' >"$dir/colors.toml"
  git -C "$dir" -c user.email=t@e -c user.name=t commit --quiet -am second

  printf '%s' "$dir"
}

# A repo built to get files past the allowlist: a directory wearing the name of
# a file Omarchy does read, something below backgrounds, and an installer.
make_hostile_repo() {
  local dir="$TMP/repos/omarchy-hostile-theme"

  mkdir -p "$dir/colors.toml" "$dir/README.md" "$dir/backgrounds/nested" "$dir/backgrounds/intros/deeper" \
    "$dir/backgrounds/a.jpg" "$dir/backgrounds/intros/x.mp4" "$dir/backgrounds/loops/y.mp4"
  printf 'payload\n' >"$dir/backgrounds/a.jpg/payload.sh"
  printf 'payload\n' >"$dir/backgrounds/intros/x.mp4/payload.sh"
  printf 'payload\n' >"$dir/backgrounds/loops/y.mp4/payload.sh"
  printf 'payload\n' >"$dir/backgrounds/intros/evil.sh"
  printf 'video\n' >"$dir/backgrounds/intros/deeper/real.mp4"
  printf 'payload\n' >"$dir/colors.toml/evil.sh"
  printf 'payload\n' >"$dir/README.md/evil.sh"
  printf 'payload\n' >"$dir/backgrounds/nested/evil.sh"
  printf 'payload\n' >"$dir/install.sh"
  printf 'wallpaper\n' >"$dir/backgrounds/real.jpg"

  git -C "$dir" init --quiet -b master
  git -C "$dir" -c user.email=t@e -c user.name=t add -A
  git -C "$dir" -c user.email=t@e -c user.name=t commit --quiet -m hostile

  printf '%s' "$dir"
}

# A supertheme: a theme.toml, the pieces it can bring, and pictures and text art
# it names by paths of its own. Beside them, what must stay out of every one of its folders.
add_pieces() {
  local dir="$1"
  local file

  mkdir -p "$dir"/{icons/nested,cursors,fonts,screensaver,splash,titlebar,docs,backgrounds/light,backgrounds/dark/a.png,titlebar/evil.svg}
  for file in "${PIECES[@]}" "${PICTURES[@]}" "${SMUGGLED[@]}"; do
    printf 'data\n' >"$dir/$file"
  done
  git -C "$dir" -c user.email=t@e -c user.name=t add -A
  git -C "$dir" -c user.email=t@e -c user.name=t commit --quiet -m pieces
}

PIECES=(
  startup.ogg icons/btop.svg icons/files.svg.tpl icons/foot.png cursors/cursors.toml cursors/default.svg.tpl
  fonts/Chicago.ttf screensaver/screensaver.frag screensaver/screensaver.toml screensaver/image1.png
  splash/unlock.png splash/shutdown-2.png backgrounds/light/day.jpg backgrounds/dark/night.webp
)
PICTURES=(titlebar/bar.svg titlebar/close.png logo.txt titlebar/about.txt)
SMUGGLED=(
  icons/install.sh icons/nested/evil.sh cursors/evil.sh fonts/evil.lua screensaver/Main.qml splash/evil.sh
  titlebar/evil.sh titlebar/evil.svg/evil.sh backgrounds/light/evil.sh backgrounds/dark/a.png/evil.sh docs/notes.md
)

# "delta" is listed under a name its repo does not derive to (omarchy-dlt-theme).
for name in alpha beta gamma delta; do
  repo_name="$name"
  [[ $name == "delta" ]] && repo_name="dlt"
  REPOS[$name]=$(make_repo "$repo_name")
  COMMITS[$name]=$(git -C "${REPOS[$name]}" rev-parse HEAD)
done

# The per-theme files an install asks for, as the registry publishes them.
publish_entries() {
  local theme

  rm -rf "$CDN/v1/themes"
  mkdir -p "$CDN/v1/themes"
  jq -c '.themes[]' "$CDN/v1/catalog.json" | while IFS= read -r theme; do
    printf '%s\n' "$theme" >"$CDN/v1/themes/$(jq -r .slug <<<"$theme").json"
  done
}

write_catalog() {
  local name
  local filter=""

  for name in alpha beta gamma delta; do
    filter+="| sub(\"REPO_$name\"; \"file://${REPOS[$name]}\") "
    filter+="| sub(\"COMMIT_$name\"; \"${COMMITS[$name]}\"; \"g\") "
  done

  for name in catalog.json catalog.min.json; do
    jq --arg cdn "file://$CDN" "tojson | sub(\"CDN\"; \$cdn; \"g\") $filter | fromjson" \
      "$FIXTURES/$name" >"$CDN/v1/$name"
  done

  publish_entries

  for name in alpha beta gamma delta; do
    mkdir -p "$CDN/v1/previews/$name/${COMMITS[$name]}"
    printf 'fake %s 1200\n' "$name" >"$CDN/v1/previews/$name/${COMMITS[$name]}/1200.webp"
    printf 'fake %s 480\n' "$name" >"$CDN/v1/previews/$name/${COMMITS[$name]}/480.webp"
  done
}

forget_catalog() {
  rm -rf "$XDG_CACHE_HOME/tahayvr.theme-marketplace"
}

cat >"$STUBS/omarchy-theme-set" <<'STUB'
#!/bin/bash
printf '%s' "$1" >"$HOME/.local/state/omarchy/current/theme.name"
printf 'theme-set %s\n' "$1" >>"$TEST_CALLS"
STUB
cat >"$STUBS/omarchy-version" <<'STUB'
#!/bin/bash
printf '%s\n' "${TEST_VERSION:-dev (abc1234)}"
STUB
cat >"$STUBS/omarchy-theme-refresh" <<'STUB'
#!/bin/bash
printf 'theme-refresh\n' >>"$TEST_CALLS"
STUB
chmod +x "$STUBS"/*

export HOME="$HOME_DIR"
export XDG_CACHE_HOME="$HOME_DIR/.cache"
export XDG_CONFIG_HOME="$HOME_DIR/.config"
export XDG_STATE_HOME="$HOME_DIR/.local/state"
export THEME_MARKETPLACE_CATALOG_URL="file://$CDN"
export TEST_CALLS="$CALLS"
export PATH="$STUBS:$OMARCHY_BIN:$PATH"
: >"$CALLS"
write_catalog

calls() { cat "$CALLS"; }
reset_calls() { : >"$CALLS"; }

# --- the catalog ------------------------------------------------------------

assert_equal "the minimal catalog lists every theme" \
  "$(catalog | jq -r '[.themes[].slug] | join(" ")')" "alpha beta gamma delta"
assert_equal "--entry reads the full entry" "$(catalog --entry beta | jq -r '.warnings[0]')" "IGNORED_ON_INSTALL"
assert_equal "an unlisted name yields nothing" "$(catalog --entry nope)" ""

output=$(THEME_MARKETPLACE_CATALOG_URL="file://$TMP/gone" bash "$PLUGIN/bin/theme-catalog" --refresh 2>&1 >/dev/null)
assert_contains "an unreachable catalog falls back to the cache" "$output" "using the cached copy"

assert_equal "a fresh snapshot can seed release alerts" "$(catalog --fresh | jq -r '.themes[0].slug')" "alpha"
if THEME_MARKETPLACE_CATALOG_URL="file://$TMP/gone" catalog --fresh >"$TMP/snapshot" 2>/dev/null; then
  fail "a live snapshot refuses to use the cached copy"
fi
[[ ! -s $TMP/snapshot ]] || fail "an offline snapshot emits no stale listings"
pass "an offline snapshot emits no stale listings"

assert_equal "previews are fetched and reported by name" \
  "$(catalog --previews --size 480 alpha | cut -f1)" "alpha"

# A slug that climbs out of the cache gets no preview, not a write elsewhere.
escaping=$(jq '.themes |= map(if .slug == "alpha" then .slug = "../../escaped" else . end)' "$CDN/v1/catalog.min.json")
printf '%s' "$escaping" >"$CDN/v1/catalog.min.json"
forget_catalog
assert_equal "a slug that is not a theme name gets no preview" "$(catalog --previews --size 480 ../../escaped 2>&1)" ""
[[ -z $(find "$TMP" -name '*-480.webp*' -path '*escaped*') ]] || fail "a slug that is not a theme name writes nothing"
pass "a slug that is not a theme name writes nothing"
write_catalog

forget_catalog
if THEME_MARKETPLACE_CATALOG_URL="file://$TMP/gone" bash "$PLUGIN/bin/theme-catalog" >/dev/null 2>&1; then
  fail "an unreachable catalog with no cache fails"
fi
pass "an unreachable catalog with no cache fails"

# --- installing a listed theme ---------------------------------------------

install_theme alpha >/dev/null
assert_contains "installing a listed theme applies it" "$(calls)" "theme-set alpha"
assert_equal "the working tree is the validated commit" \
  "$(git -C "$THEMES/alpha" rev-parse HEAD)" "${COMMITS[alpha]}"
assert_equal "the marker records the commit" "$(cat "$THEMES/alpha/.git/omarchy-marketplace")" "${COMMITS[alpha]}"
assert_equal "the marker does not dirty the clone" "$(git -C "$THEMES/alpha" status --porcelain)" ""

(cd "$THEMES/alpha" && for file in colors.toml preview.png backgrounds/one.jpg backgrounds/intros/one.mp4 backgrounds/loops/one.mp4; do
  [[ -f $file ]] || fail "the files Omarchy reads are checked out" "missing $file"
done)
pass "the files Omarchy reads are checked out"

for unread in docs/screenshot.png backgrounds/notes.txt neovim.lua shell.lock.toml unlock.png icons.theme; do
  [[ ! -e $THEMES/alpha/$unread ]] || fail "a theme repo's $unread is not checked out"
done
pass "what Omarchy never reads is left in the repo"

assert_equal "the checkout stays restricted afterwards" "$(git -C "$THEMES/alpha" config core.sparseCheckout)" "true"

# Every color file Omarchy generates comes from colors.toml, so a listed
# theme's own copy is never checked out. Derived from the installed Omarchy's
# templates, so a new one upstream is covered without a change here.
patterns=$(theme_files | sed 's|^/||' | grep -v '^!')
shipped=()
for tpl in "${OMARCHY_PATH:-/usr/share/omarchy}"/default/themed/*.tpl; do
  generated=$(basename "$tpl" .tpl)
  while IFS= read -r pattern; do
    # shellcheck disable=SC2053
    if [[ $generated == $pattern ]]; then
      shipped+=("$generated")
      break
    fi
  done <<<"$patterns"
done
# alacritty.toml is the one exception: a palette source for old themes, never staged.
shipped=("${shipped[@]/alacritty.toml/}")
[[ -z ${shipped[*]// /} ]] || fail "no color file Omarchy generates is taken from a listed theme" "still checks out: ${shipped[*]}"
pass "no color file Omarchy generates is taken from a listed theme"

# Pieces come with any theme; the pictures and text a theme.toml names only with one.
add_pieces "${REPOS[beta]}"
COMMITS[beta]=$(git -C "${REPOS[beta]}" rev-parse HEAD)
write_catalog
forget_catalog
install_theme beta >/dev/null
for file in "${PIECES[@]}"; do
  [[ -f $THEMES/beta/$file ]] || fail "a theme's pieces are checked out" "missing $file"
done
pass "a theme's pieces are checked out"
for file in "${PICTURES[@]}" "${SMUGGLED[@]}" docs/screenshot.png; do
  [[ ! -e $THEMES/beta/$file ]] || fail "nothing else in a theme's folders is" "checked out $file"
done
pass "nothing else in a theme's folders is"

printf '[theme]\n' >"${REPOS[beta]}/theme.toml"
printf 'colors\n' >"${REPOS[beta]}/alacritty.toml"
git -C "${REPOS[beta]}" -c user.email=t@e -c user.name=t add -A
git -C "${REPOS[beta]}" -c user.email=t@e -c user.name=t commit --quiet -m supertheme
COMMITS[beta]=$(git -C "${REPOS[beta]}" rev-parse HEAD)
write_catalog
forget_catalog

assert_supertheme() {
  local file

  for file in theme.toml colors.toml backgrounds/one.jpg "${PIECES[@]}" "${PICTURES[@]}"; do
    [[ -f $THEMES/beta/$file ]] || fail "$1" "missing $file"
  done
  for file in alacritty.toml neovim.lua "${SMUGGLED[@]}"; do
    [[ ! -e $THEMES/beta/$file ]] || fail "$1" "checked out $file"
  done
  assert_equal "$1" "$(git -C "$THEMES/beta" status --porcelain)" ""
}

update_themes beta >/dev/null 2>&1
assert_supertheme "an update to a theme.toml brings the pictures and text it names, and no code"
rm -rf "$THEMES/beta"
install_theme beta >/dev/null
assert_supertheme "so does installing it"
beta_row() { pinned --commits | grep '^beta'; }
assert_equal "a theme with all its files has nothing to update" "$(beta_row)" "beta	${COMMITS[beta]}"

# As a version that did not know theme.toml left it, on the same commit.
theme_files | grep -vE '^/(theme\.toml|icons|cursors|fonts|splash|screensaver|startup)' |
  git -C "$THEMES/beta" sparse-checkout set --no-cone --stdin
[[ ! -e $THEMES/beta/theme.toml ]] || fail "the older list leaves out theme.toml"
assert_equal "one installed under an older list is told apart" "$(beta_row)" "beta	${COMMITS[beta]}	files"
update_themes beta >/dev/null 2>&1
assert_supertheme "updating it brings what was left out"
assert_equal "and settles it" "$(beta_row)" "beta	${COMMITS[beta]}"

# An older list that left out nothing this theme has is no reason to update.
{ theme_files "$THEMES/beta" HEAD; printf '/unused.png\n'; } | git -C "$THEMES/beta" sparse-checkout set --no-cone --stdin
rm "$THEMES/beta/logo.txt"
assert_equal "a different list or a deleted file is not an update" "$(beta_row)" "beta	${COMMITS[beta]}"
git -C "$THEMES/beta" checkout --quiet -- logo.txt
rm -rf "$THEMES/beta"
reset_calls

# A theme that needs a newer Omarchy is neither installed nor updated to.
at_least() { TEST_VERSION="$1" bash "$PLUGIN/bin/omarchy-release" "$2" && echo yes || echo no; }
for row in "4.6.3-1 no" "4.7.0-1 yes" "4.7.0rc1-1 yes" "4.10.0-1 yes" "1:4.6.3-1 no" "5.0-1 yes" \
  "4.6.0.r10250.g3f7a519-1 yes" "dev (abc1234) yes"; do
  [[ $(at_least "${row% *}" 4.7.0) == "${row##* }" ]] || fail "releases are told apart, and dev builds count as new" "$row"
done
pass "releases are told apart, and dev builds count as new"

older=$(git -C "${REPOS[beta]}" rev-parse HEAD^)
newest="${COMMITS[beta]}"
list_beta() {
  jq --arg commit "$1" --arg min "$2" '.commit = $commit | if $min == "" then del(.omarchy_min) else .omarchy_min = $min end' \
    "$CDN/v1/themes/beta.json" >"$TMP/beta.json" && mv "$TMP/beta.json" "$CDN/v1/themes/beta.json"
}
list_beta "$newest" 4.7.0
if output=$(TEST_VERSION=4.6.3-1 install_theme beta 2>&1); then fail "an older Omarchy refuses the theme"; fi
assert_contains "an older Omarchy refuses the theme" "$output" "needs Omarchy 4.7.0 or newer"
[[ ! -e $THEMES/beta ]] && [[ -z $(find "$THEMES" -name '.beta.*') ]] || fail "and nothing is left behind"
pass "and nothing is left behind"

list_beta "$older" ""
TEST_VERSION=4.6.3-1 install_theme beta >/dev/null 2>&1
list_beta "$newest" 4.7.0
output=$(TEST_VERSION=4.6.3-1 update_themes beta 2>&1)
assert_contains "nor is an installed one moved to a version that needs it" "$output" "needs Omarchy 4.7.0"
assert_equal "it stays where it was" "$(git -C "$THEMES/beta" rev-parse HEAD)" "$older"
TEST_VERSION=4.7.0-1 update_themes beta >/dev/null 2>&1
assert_equal "until Omarchy is new enough" "$(git -C "$THEMES/beta" rev-parse HEAD)" "$newest"
rm -rf "$THEMES/beta"
write_catalog
forget_catalog
reset_calls

# A swap that fails and cannot be undone keeps the old copy rather than
# cleaning it away with the staging folder. Every move onto the theme's own
# path fails here, so both the new copy and the rollback are refused.
NO_MV="$TMP/no-mv"
mkdir -p "$NO_MV"
cat >"$NO_MV/mv" <<STUB
#!/bin/bash
[[ \${!#} == "$THEMES/alpha" ]] && exit 1
exec /usr/bin/mv "\$@"
STUB
chmod +x "$NO_MV/mv"
output=$(PATH="$NO_MV:$PATH" install_theme alpha 2>&1 || true)
assert_contains "a failed rollback says where the old copy is" "$output" "is kept at"
kept=$(compgen -G "$THEMES/.alpha.*/previous")
[[ -f $kept/.git/omarchy-marketplace ]] || fail "a failed rollback keeps the old copy"
pass "a failed rollback keeps the old copy"
mv "$kept" "$THEMES/alpha"
rm -rf "${kept%/previous}"

# --- a listed name that is not what the repo derives to ------------------

reset_calls
install_theme delta >/dev/null 2>&1
[[ -d $THEMES/delta && ! -e $THEMES/dlt ]] || fail "the directory is the listed name"
pass "the directory is the listed name"
assert_contains "the listed name is applied" "$(calls)" "theme-set delta"

# --- refusals ---------------------------------------------------------------

if install_theme not-a-theme >/dev/null 2>&1; then
  fail "an unlisted name is refused"
fi
pass "an unlisted name is refused"

if install_theme ../evil >/dev/null 2>&1 || install_theme "https://example.com/x.git" >/dev/null 2>&1; then
  fail "anything but a theme name is refused"
fi
pass "anything but a theme name is refused"

ln -s "$TMP" "$THEMES/gamma"
if install_theme gamma >/dev/null 2>&1; then
  fail "installing over a symlinked theme is refused"
fi
[[ -L $THEMES/gamma ]] || fail "the symlinked theme is left alone"
pass "installing over a symlinked theme is refused"
rm -f "$THEMES/gamma"

mkdir -p "$THEMES/gamma"
printf 'mine\n' >"$THEMES/gamma/colors.toml"
if install_theme gamma >/dev/null 2>&1; then
  fail "installing over the user's own copy of a theme is refused"
fi
assert_equal "the user's own copy is left as it was" "$(cat "$THEMES/gamma/colors.toml")" "mine"
rm -rf "$THEMES/gamma"

missing=$(jq '.themes |= map(if .slug == "gamma" then .commit = "0000000000000000000000000000000000000000" else . end)' "$CDN/v1/catalog.json")
printf '%s' "$missing" >"$CDN/v1/catalog.json"
publish_entries
forget_catalog
output=$(install_theme gamma 2>&1 || true)
assert_contains "a missing validated commit refuses the install" "$output" "no longer has the commit"
[[ ! -e $THEMES/gamma ]] || fail "a refused install leaves nothing behind"
pass "a refused install leaves nothing behind"
[[ -z $(compgen -G "$THEMES/.gamma.*") ]] || fail "a refused install leaves no staging folder"
pass "a refused install leaves no staging folder"
write_catalog
forget_catalog

# A branch name resolves to whatever the branch holds today, not what was
# validated, so only a full object id is accepted as the commit.
branch=$(jq '.themes |= map(if .slug == "gamma" then .commit = "HEAD" else . end)' "$CDN/v1/catalog.json")
printf '%s' "$branch" >"$CDN/v1/catalog.json"
publish_entries
forget_catalog
output=$(install_theme gamma 2>&1 || true)
assert_contains "a catalog commit that is not an object id refuses the install" "$output" "not a commit id"
[[ ! -e $THEMES/gamma ]] || fail "a ref instead of a commit installs nothing"
pass "a ref instead of a commit installs nothing"
write_catalog
forget_catalog

# --- an install asks the registry for the theme directly --------------------

catalog >/dev/null
older=$(git -C "${REPOS[beta]}" rev-parse HEAD~1)
jq --arg c "$older" '.commit = $c' "$CDN/v1/themes/beta.json" >"$TMP/beta.json"
mv "$TMP/beta.json" "$CDN/v1/themes/beta.json"
install_theme beta >/dev/null 2>&1
assert_equal "an install uses the registry's latest word, not the cached catalog" \
  "$(git -C "$THEMES/beta" rev-parse HEAD)" "$older"
rm -rf "$THEMES/beta"

rm -f "$CDN/v1/themes/beta.json"
install_theme beta >/dev/null 2>&1
assert_equal "without the theme's file, the cached catalog's commit is installed" \
  "$(git -C "$THEMES/beta" rev-parse HEAD)" "${COMMITS[beta]}"
rm -rf "$THEMES/beta"
cp "$CDN/v1/themes/alpha.json" "$CDN/v1/themes/beta.json"
assert_equal "a file naming another theme is not believed" "$(catalog --entry beta --live | jq -r .slug)" "beta"
write_catalog
forget_catalog

# --- listing what came from the marketplace ---------------------------------

# A theme cloned whole from a URL has no marker.
git clone --quiet "file://${REPOS[gamma]}" "$THEMES/gamma"
assert_equal "pinned themes are listed by their listed name" "$(pinned --names | sort | tr '\n' ' ')" "alpha delta "
assert_equal "--commits pairs each with its commit" \
  "$(pinned --commits | sort | head -1)" "alpha	${COMMITS[alpha]}"

# The marker is the plugin's, never the repository's: a repo that commits a
# file where the marker used to live is still the user's own copy.
forged="$TMP/repos/omarchy-forged-theme"
mkdir -p "$forged/backgrounds"
printf 'accent = "#222222"\n' >"$forged/colors.toml"
printf 'wallpaper\n' >"$forged/backgrounds/one.jpg"
jq -n '{schema_version: 1, name: "forged", repo: "x", commit: "0000000000000000000000000000000000000000"}' >"$forged/.marketplace"
git -C "$forged" init --quiet -b master
git -C "$forged" -c user.email=t@e -c user.name=t add -A
git -C "$forged" -c user.email=t@e -c user.name=t commit --quiet -m forged
git clone --quiet "file://$forged" "$THEMES/forged"
assert_equal "a marker the repository ships marks nothing" "$(pinned --names | grep -c forged || true)" "0"
[[ -f $THEMES/forged/.marketplace && ! -e $THEMES/forged/.git/omarchy-marketplace ]] ||
  fail "and the repository's file is left as it came"
pass "and the repository's file is left as it came"
rm -rf "$THEMES/forged"

# A theme installed before the marker moved carries it in the working tree,
# with the ignore line that install wrote. It is carried over, not lost.
mv "$THEMES/delta/.git/omarchy-marketplace" "$THEMES/delta/.marketplace"
echo ".marketplace" >>"$THEMES/delta/.git/info/exclude"
assert_equal "a theme installed before the marker moved is still listed" \
  "$(pinned --names | sort | tr '\n' ' ')" "alpha delta "
[[ -f $THEMES/delta/.git/omarchy-marketplace && ! -e $THEMES/delta/.marketplace ]] ||
  fail "and its marker is moved into the clone"
pass "and its marker is moved into the clone"

# Older versions wrote JSON, which Omarchy's own marketplace does not read.
json_marker() {
  jq -n --arg name "$1" --arg commit "$2" \
    '{schema_version: 1, name: $name, repo: "x", commit: $commit, installed_at: "2026-10-01T00:00:00Z"}'
}

json_marker delta "${COMMITS[delta]}" >"$THEMES/delta/.git/omarchy-marketplace"
assert_equal "a theme with an older JSON marker is still listed" \
  "$(pinned --commits | grep delta)" "delta	${COMMITS[delta]}"
assert_equal "and its marker becomes the commit alone" \
  "$(cat "$THEMES/delta/.git/omarchy-marketplace")" "${COMMITS[delta]}"

# A renamed folder no longer says what the theme is listed as; only its JSON does.
mv "$THEMES/delta" "$THEMES/renamed"
json_marker delta "$(git -C "${REPOS[delta]}" rev-parse HEAD~1)" >"$THEMES/renamed/.git/omarchy-marketplace"
assert_equal "a renamed theme is listed by its listed name" "$(pinned --names | sort | tr '\n' ' ')" "alpha delta "
update_themes delta >/dev/null 2>&1
assert_equal "and updating it keeps that name" \
  "$(jq -r '"\(.name) \(.commit)"' "$THEMES/renamed/.git/omarchy-marketplace")" "delta ${COMMITS[delta]}"
mv "$THEMES/renamed" "$THEMES/delta"
pinned >/dev/null

# --- a theme Omarchy's own marketplace installed ----------------------------

# It fetches the one commit by URL, so the clone has no origin.
mkdir "$THEMES/beta"
older=$(git -C "${REPOS[beta]}" rev-parse HEAD~1)
git -C "$THEMES/beta" init --quiet
git -C "$THEMES/beta" fetch --quiet --depth 1 -- "file://${REPOS[beta]}" "$older"
git -C "$THEMES/beta" checkout --quiet --detach "$older"
echo "$older" >"$THEMES/beta/.git/omarchy-marketplace"
update_themes beta >/dev/null 2>&1
assert_equal "a theme installed by Omarchy itself is updated too" \
  "$(git -C "$THEMES/beta" rev-parse HEAD) $(cat "$THEMES/beta/.git/omarchy-marketplace")" "${COMMITS[beta]} ${COMMITS[beta]}"
rm -rf "$THEMES/beta"

# --- updating ---------------------------------------------------------------

older=$(git -C "${REPOS[alpha]}" rev-parse HEAD~1)
git -C "$THEMES/alpha" checkout --quiet --detach "$older"
echo "$older" >"$THEMES/alpha/.git/omarchy-marketplace"
printf 'alpha' >"$HOME/.local/state/omarchy/current/theme.name"

reset_calls
output=$(update_themes 2>&1)
assert_contains "an outdated pin moves forward" "$output" "${older:0:12} -> ${COMMITS[alpha]:0:12}"
assert_equal "the working tree moved with it" "$(git -C "$THEMES/alpha" rev-parse HEAD)" "${COMMITS[alpha]}"
assert_equal "the marker moved with it" "$(cat "$THEMES/alpha/.git/omarchy-marketplace")" "${COMMITS[alpha]}"
assert_contains "the theme in use is restaged" "$(calls)" "theme-refresh"
[[ $output != *"Updating: gamma"* ]] || fail "a theme cloned from a URL is left to omarchy theme update"
pass "a theme cloned from a URL is left to omarchy theme update"

reset_calls
output=$(update_themes 2>&1)
assert_contains "a current pin reports itself" "$output" "already at the validated commit"
assert_equal "and nothing is restaged" "$(calls)" ""

# Updating one theme by name, as the marketplace's Update button does.
git -C "$THEMES/delta" checkout --quiet --detach "$(git -C "${REPOS[delta]}" rev-parse HEAD~1)"
output=$(update_themes delta 2>&1)
assert_contains "a theme can be updated by its listed name" "$output" "Updating: delta"
[[ $output != *"Updating: alpha"* ]] || fail "and only that theme is touched"
pass "and only that theme is touched"
if update_themes gamma >/dev/null 2>&1; then
  fail "a theme not from the marketplace cannot be updated by name"
fi
pass "a theme not from the marketplace cannot be updated by name"

# A stale cached catalog must not move a theme back.
stale_cache="$XDG_CACHE_HOME/tahayvr.theme-marketplace/catalog.json"
catalog --full >/dev/null
jq --arg c "$older" '.themes |= map(if .slug == "alpha" then .commit = $c else . end)' "$stale_cache" >"$TMP/stale"
mv "$TMP/stale" "$stale_cache"
update_themes >/dev/null 2>&1
assert_equal "a stale cached catalog does not move a theme back" \
  "$(git -C "$THEMES/alpha" rev-parse HEAD)" "${COMMITS[alpha]}"

# Without the theme's own file the registry does not answer and update reads
# that same stale cache, as it does offline.
mv "$CDN/v1/themes/alpha.json" "$TMP/alpha.json"
output=$(update_themes alpha 2>&1)
assert_equal "nor does it when the registry cannot be asked" \
  "$(git -C "$THEMES/alpha" rev-parse HEAD)" "${COMMITS[alpha]}"
assert_contains "and it says why it stayed" "$output" "left at ${COMMITS[alpha]:0:12}"
assert_equal "the marker still records the newer commit" \
  "$(cat "$THEMES/alpha/.git/omarchy-marketplace")" "${COMMITS[alpha]}"
mv "$TMP/alpha.json" "$CDN/v1/themes/alpha.json"
forget_catalog

# The registry itself may move a theme back, as when it withdraws a commit that
# turned out broken; only the cache is held to moving forward.
cp "$CDN/v1/themes/alpha.json" "$TMP/alpha.current.json"
jq --arg c "$older" '.commit = $c' "$TMP/alpha.current.json" >"$CDN/v1/themes/alpha.json"
update_themes alpha >/dev/null 2>&1
assert_equal "the registry can move a theme back" "$(git -C "$THEMES/alpha" rev-parse HEAD)" "$older"

# With the registry silent, the cache may still move a theme forward.
rm -f "$CDN/v1/themes/alpha.json"
forget_catalog
update_themes alpha >/dev/null 2>&1
assert_equal "with the registry silent, the cache still moves a theme forward" \
  "$(git -C "$THEMES/alpha" rev-parse HEAD)" "${COMMITS[alpha]}"
mv "$TMP/alpha.current.json" "$CDN/v1/themes/alpha.json"
forget_catalog

# A theme on its validated commit still takes the current file list.
{ theme_files; printf '/docs/\n'; } | git -C "$THEMES/alpha" sparse-checkout set --no-cone --stdin
[[ -f $THEMES/alpha/docs/screenshot.png ]] || fail "the looser list checks out docs/"
update_themes >/dev/null 2>&1
[[ ! -e $THEMES/alpha/docs ]] || fail "an unchanged commit takes the current file list"
pass "an unchanged commit takes the current file list"

forget_catalog
output=$(THEME_MARKETPLACE_CATALOG_URL="file://$TMP/gone" bash "$PLUGIN/bin/theme-update" 2>&1 || true)
assert_contains "an unreadable catalog is not a delisting" "$output" "could not read the marketplace"
forget_catalog

delisted=$(jq '.themes |= map(select(.slug != "alpha"))' "$CDN/v1/catalog.json")
printf '%s' "$delisted" >"$CDN/v1/catalog.json"
publish_entries
assert_contains "a delisted theme is left alone" "$(update_themes 2>&1)" "no longer listed"
write_catalog
forget_catalog

# --- a listed repo built to get past the allowlist --------------------------

hostile=$(make_hostile_repo)

list_hostile() {
  local commit
  local name

  commit=$(git -C "$hostile" rev-parse HEAD)
  for name in catalog.json catalog.min.json; do
    jq --arg repo "file://$hostile" --arg commit "$commit" \
      '.themes |= map(select(.slug != "hostile"))
      | .themes += [{slug: "hostile", name: "Hostile", repo: $repo, commit: $commit,
        mode: "dark", hue: "gray", author: "nobody", featured: false,
        thumb: "unused/480.webp", colors: {}, warnings: [], ignored_on_install: []}]' \
      "$CDN/v1/$name" >"$TMP/listed" && mv "$TMP/listed" "$CDN/v1/$name"
  done
  publish_entries
  forget_catalog
}

list_hostile
install_theme hostile >/dev/null 2>&1

for smuggled in colors.toml/evil.sh README.md/evil.sh backgrounds/nested/evil.sh \
  backgrounds/intros/evil.sh backgrounds/intros/deeper/real.mp4 install.sh \
  backgrounds/a.jpg/payload.sh backgrounds/intros/x.mp4/payload.sh backgrounds/loops/y.mp4/payload.sh; do
  [[ ! -e $THEMES/hostile/$smuggled ]] || fail "a listed repo cannot smuggle $smuggled past the allowlist"
done
pass "nothing a listed repo smuggles is written to disk"

assert_equal "what the theme legitimately ships is kept" \
  "$(find "$THEMES/hostile" -path '*/.git' -prune -o -type f -print |
    sed "s|$THEMES/hostile/||" | sort | tr '\n' ' ')" "backgrounds/real.jpg "
assert_equal "the clone is left clean enough to update" "$(git -C "$THEMES/hostile" status --porcelain)" ""

printf 'payload\n' >"$hostile/postinstall.sh"
printf 'payload\n' >"$hostile/colors.toml/later.lua"
git -C "$hostile" -c user.email=t@e -c user.name=t add -A
git -C "$hostile" -c user.email=t@e -c user.name=t commit --quiet -m "smuggle later"
list_hostile

update_themes hostile >/dev/null 2>&1
assert_equal "a theme with smuggled files still moves to the new commit" \
  "$(git -C "$THEMES/hostile" rev-parse HEAD)" "$(git -C "$hostile" rev-parse HEAD)"
for smuggled in postinstall.sh colors.toml/later.lua; do
  [[ ! -e $THEMES/hostile/$smuggled ]] || fail "an update cannot bring in $smuggled"
done
pass "what a later commit adds is held to the same list"

# --- damaged markers and a moved XDG_CONFIG_HOME ----------------------------

cp "$THEMES/alpha/.git/omarchy-marketplace" "$TMP/alpha-marker"
echo '{"name":"alpha",' >"$THEMES/alpha/.git/omarchy-marketplace"
output=$(pinned --commits 2>/dev/null)
assert_contains "a damaged marker does not hide the themes after it" "$output" "delta"
[[ $output != *alpha* ]] || fail "a damaged marker names nothing"
cp "$TMP/alpha-marker" "$THEMES/alpha/.git/omarchy-marketplace"

expected=$(pinned --names)
assert_equal "themes are looked for where Omarchy keeps them, whatever XDG_CONFIG_HOME says" \
  "$(XDG_CONFIG_HOME="$TMP/elsewhere" pinned --names)" "$expected"
XDG_CONFIG_HOME="$TMP/elsewhere" install_theme beta >/dev/null 2>&1 || true
[[ ! -e $TMP/elsewhere/omarchy/themes ]] || fail "and installed there too"
pass "and installed there too"

# --- over http: broken downloads and a damaged cache -------------------------

# file:// has no ETags and never breaks off, so these need a server.
if command -v python3 >/dev/null; then
  cat >"$TMP/server.py" <<'PY'
import http.server, json, os, sys, time
COMMIT = "1" * 40
CATALOG = json.dumps({"themes": [{"slug": s, "commit": COMMIT} for s in ("slow", "cut", "gone", "good")]}).encode()
METRICS = b'{"themes":{"good":{"total":1,"week":1,"month":1}}}'

class Handler(http.server.BaseHTTPRequestHandler):
    protocol_version = "HTTP/1.1"
    def log_message(self, *args): pass
    def reply(self, code, body=b"", etag=None, length=None):
        self.send_response(code)
        if etag: self.send_header("ETag", etag)
        if code != 304: self.send_header("Content-Length", str(length or len(body)))
        self.end_headers()
        self.wfile.write(body)
        self.wfile.flush()
    def do_GET(self):
        if self.path.endswith(".json"):
            if self.headers.get("If-None-Match") == '"v1"': return self.reply(304, etag='"v1"')
            return self.reply(200, METRICS if "metrics" in self.path else CATALOG, '"v1"')
        if "/gone/" in self.path: return self.reply(404, b"no")
        if "/slow/" in self.path:
            # Held until the reader has seen the first preview, however late.
            for _ in range(200):
                if os.path.exists(sys.argv[1] + ".release"): break
                time.sleep(0.1)
        if "/cut/" in self.path:
            self.reply(200, b"x" * 100, length=500)
            self.close_connection = True
            return self.connection.shutdown(2)
        self.reply(200, b"x" * 500)

server = http.server.ThreadingHTTPServer(("127.0.0.1", 0), Handler)
server.handle_error = lambda *args: None
with open(sys.argv[1] + ".new", "w") as f: f.write(str(server.server_port))
os.rename(sys.argv[1] + ".new", sys.argv[1])
server.serve_forever()
PY
  python3 "$TMP/server.py" "$TMP/port" &
  server=$!
  for _ in $(seq 100); do [[ -s $TMP/port ]] && break; sleep 0.1; done
  [[ -s $TMP/port ]] || fail "the test server starts"

  http_catalog() {
    local origin="http://127.0.0.1:$(<"$TMP/port")"
    XDG_CACHE_HOME="$TMP/http-cache" THEME_MARKETPLACE_CATALOG_URL="$origin" \
      THEME_MARKETPLACE_METRICS_URL="$origin/metrics.json" bash "$PLUGIN/bin/theme-catalog" "$@"
  }
  http_cache="$TMP/http-cache/tahayvr.theme-marketplace"
  sha=$(printf '1%.0s' {1..40})

  whole=$(http_catalog --full --refresh)
  touch -d '1 day ago' "$http_cache/catalog.json"
  assert_equal "an unchanged catalog is kept" "$(http_catalog --full)" "$whole"
  [[ -n $(find "$http_cache/catalog.json" -mmin -5) ]] || fail "and counts as fresh again"
  pass "and counts as fresh again"
  echo '{"themes":[{"slu' >"$http_cache/catalog.json"
  assert_equal "a refresh repairs a damaged catalog" "$(http_catalog --full --refresh)" "$whole"
  counts=$(http_catalog --metrics)
  echo '{"the' >"$http_cache/metrics.json"
  assert_equal "and damaged install counts" "$(http_catalog --metrics --refresh)" "$counts"

  # The quick one goes first: over plain http curl holds the rest until the
  # first answer says whether they can share its connection.
  landed=""
  while IFS=$'\t' read -r name _; do
    [[ -n $landed || ! -e $http_cache/previews/slow/$sha-480.webp ]] || fail "a preview is reported before a slower one lands"
    touch "$TMP/port.release"
    landed+="$name "
  done < <(http_catalog --previews --size 480 "good:$sha" "cut:$sha" "gone:$sha" "slow:$sha")
  assert_equal "each preview is reported as it lands, and only whole ones" "$landed" "good slow "
  [[ ! -e $http_cache/previews/cut/$sha-480.webp ]] || fail "a download that broke off is not kept"
  pass "a download that broke off is not kept"
  assert_equal "and nothing half-done is left behind" \
    "$(find "$http_cache" -name '*.tmp' -o -name '.curl.*')" ""

  kill "$server"
  server=""
else
  echo "skip - no python3 for the http tests"
fi

# --- previews of a commit the catalog has moved on from ----------------------

# A release check can bring in a new catalog under an open browser, which still
# shows the old one's previews: they outlive it by a day.
moving_catalog() {
  mkdir -p "$TMP/moving/v1"
  printf '{"themes":[{"slug":"good","commit":"%s"}]}' "$1" >"$TMP/moving/v1/catalog.json"
  XDG_CACHE_HOME="$TMP/moving-cache" THEME_MARKETPLACE_CATALOG_URL="file://$TMP/moving" \
    bash "$PLUGIN/bin/theme-catalog" --full --refresh >/dev/null
}
old=$(printf '1%.0s' {1..40})
next=$(printf '2%.0s' {1..40})
moving_catalog "$old"
kept="$TMP/moving-cache/tahayvr.theme-marketplace/previews/good"
mkdir -p "$kept"
touch -d '9 days ago' "$kept/$old-480.webp" "$kept/$next-480.webp"
moving_catalog "$next"
[[ -e $kept/$old-480.webp ]] || fail "a preview outlives the catalog that replaced it"
pass "a preview outlives the catalog that replaced it"
touch -d '2 days ago' "$kept/$old-480.webp"
moving_catalog "$next"
[[ ! -e $kept/$old-480.webp ]] || fail "and is removed a day later"
pass "and is removed a day later"
[[ -e $kept/$next-480.webp ]] || fail "a listed preview is kept however old it is"
pass "a listed preview is kept however old it is"

echo "all marketplace tests passed"
