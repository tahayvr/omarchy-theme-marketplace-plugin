const assert = require('node:assert/strict')
const Library = require('../Library.js')
const Catalog = require('../ThemeCatalog.js')

const empty = Library.read('')
assert.deepEqual(Library.read('{'), empty)
const library = Library.read(JSON.stringify({
  favorites: ['blue', 'blue', '../bad', '<img src="bad">', null],
  following: ['ADA', 'ada', '', '<b>bad</b>', 'constructor'],
  alerts: 'true'
}))
assert.deepEqual(library.favorites, ['blue'])
assert.deepEqual(library.following, ['ada', 'constructor'])
assert.equal(library.alerts, false)
assert.deepEqual(Library.toggle(library.favorites, 'blue'), [])
assert.deepEqual(Library.toggle([], 'blue'), ['blue'])
const themes = Catalog.parseCatalog({ themes: [
  { slug: 'blue', author: { login: 'Ada' }, stars: 2 },
  { slug: 'red', author: 'ADA' },
  { slug: 'bluebird', author: 'Adam' }
] })
Library.mark(themes, Library.read(JSON.stringify(library)))
function matches(flags) {
  return Catalog.filterThemes(themes, Catalog.filtersFromPayload(flags), []).map(t => t.name)
}
assert.deepEqual(matches({ favorites: true }), ['blue'])
assert.deepEqual(matches({ following: true }), ['blue', 'red'])
assert.deepEqual(matches({ following: true, favorites: true, search: 'red' }), [])
Library.mark(themes, empty)
assert.deepEqual(matches({ following: true }), [])
assert.deepEqual(matches({ favorites: true }), [])
console.log('ok - local library')
