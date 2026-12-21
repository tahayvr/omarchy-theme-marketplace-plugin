// The local library stores catalog slugs and case-insensitive GitHub logins.
// No titles, URLs or other display text from the registry go into the file.
function slug(value) {
  return typeof value === "string" && /^[a-z0-9_][a-z0-9._+-]{0,127}$/.test(value)
    && value.indexOf("..") < 0 ? value : ""
}

function login(value) {
  return typeof value === "string" && /^[a-zA-Z0-9][a-zA-Z0-9-]{0,38}$/.test(value)
    ? value.toLowerCase() : ""
}

function clean(values, validate) {
  if (!Array.isArray(values)) return []
  var set = Object.create(null)
  for (var i = 0; i < Math.min(values.length, 10000); i++) {
    var key = validate(values[i])
    if (key) set[key] = true
  }
  return Object.keys(set)
}

function read(text) {
  var data = {}
  try { data = JSON.parse(text) || {} } catch (e) {}
  return {
    favorites: clean(data.favorites, slug),
    following: clean(data.following, login),
    alerts: data.alerts === true,
    seen: clean(data.seen, slug)
  }
}

function toggle(list, key) {
  if (!key) return list
  if (list.indexOf(key) !== -1) return list.filter(function(item) { return item !== key })
  return list.concat([key])
}

// Mark entries once when the catalog or the library changes, not per keystroke.
function mark(themes, library) {
  var favorites = Object.create(null)
  var following = Object.create(null)
  library.favorites.forEach(function(name) { favorites[name] = true })
  library.following.forEach(function(artist) { following[artist] = true })
  themes.forEach(function(theme) {
    theme.favorite = favorites[theme.name] === true
    theme.followed = following[login(theme.artist)] === true
  })
}

if (typeof module !== "undefined") module.exports = { slug, login, read, toggle, mark }
