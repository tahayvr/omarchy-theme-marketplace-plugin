const assert = require('node:assert/strict')
const Library = require('../Library.js')
const Catalog = require('../ThemeCatalog.js')

const empty = Library.read('')
assert.deepEqual(Library.read('{'), empty)
const library = Library.read(JSON.stringify({
  bookmarks: ['blue', 'blue', '../bad', '<img src="bad">', null],
  following: ['ADA', 'ada', '', '<b>bad</b>', 'constructor'],
  alerts: 'true'
}))
assert.deepEqual(library.bookmarks, ['blue'])
assert.deepEqual(library.following, ['ada', 'constructor'])
assert.equal(library.alerts, false)
assert.deepEqual(Library.toggle(library.bookmarks, 'blue'), [])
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
assert.deepEqual(matches({ bookmarks: true }), ['blue'])
assert.deepEqual(matches({ following: true }), ['blue', 'red'])
assert.deepEqual(matches({ following: true, bookmarks: true, search: 'red' }), [])
Library.mark(themes, empty)
assert.deepEqual(matches({ following: true }), [])
assert.deepEqual(matches({ bookmarks: true }), [])
assert.equal(Library.damaged('{"bookmarks":["blue"],"foll'), true)
assert.equal(Library.damaged('[]'), true)
assert.equal(Library.damaged(''), false)
assert.equal(Library.damaged('{"bookmarks":[]}'), false)
console.log('ok - local library')

// The screen can show yesterday's catalog while offline. Only a successful
// live fetch can establish which releases already existed at opt-in.
const waiting = { ...library, alerts: true }
Library.startBaseline(waiting)
const offline = Library.read(JSON.stringify(waiting))
assert.deepEqual(offline.pending, library.following)
assert.equal(Library.finishBaseline(offline, offline.pending, null), null)
const live = {
  generated_at: '2025-01-31T00:00:00Z',
  themes: [{ slug: 'blue', author: 'Ada' }, { slug: 'already-out', author: 'Ada' }]
}
assert.equal(Library.releases(offline, live), null)
const optedIn = Library.finishBaseline(offline, offline.pending, live)
assert.deepEqual(optedIn.pending, [])
assert.deepEqual(Library.releases(optedIn, live).items, [])
const doc = {
  generated_at: '2025-02-01T00:00:00Z',
  themes: [
    { slug: 'blue', author: 'Ada', commit: 'changed' },
    { slug: 'already-out', author: { login: 'Ada' } },
    { slug: 'green', author: { login: 'ADA' }, name: '<img src="https://example.invalid">' },
    { slug: 'green', author: 'ada' },
    { slug: 'somebody-else', author: 'adam' },
    { slug: '<img>', author: 'ada' },
    { slug: 'bad', author: '<b>ada</b>' },
    null
  ]
}
assert.equal(Library.releases(library, doc), null)
assert.equal(Library.releases(optedIn, { ...doc, generated_at: 'bad' }), null)
assert.equal(Library.releases(optedIn, { ...doc, themes: [] }), null)
const result = Library.releases(optedIn, doc)
assert.deepEqual(result.items, [{ name: 'green', artist: 'ada' }])
assert.equal(Library.releases(optedIn, { ...doc, generated_at: '2999-01-01T00:00:00Z' }), null)
assert.equal(Library.read('{"alerts":true,"following":["<img>"]}').alerts, false)
// A failed command leaves both the build and the release available for retry.
assert.equal(Library.afterDelivery(optedIn, result, false), null)
const retry = Library.releases(Library.read(JSON.stringify(optedIn)), doc)
assert.deepEqual(retry, result)
assert.equal(Library.afterDelivery({ ...optedIn, alerts: false }, retry, true), null)
const delivered = Library.afterDelivery({ ...optedIn, bookmarks: ['red'] }, retry, true)
let restored = Library.read(JSON.stringify(delivered))
assert.deepEqual(restored.bookmarks, ['red'])
assert.equal(Library.releases(restored, doc), null)
const newer = { ...doc, generated_at: '2025-02-02T00:00:00Z' }
assert.deepEqual(Library.releases(restored, newer).items, [])
restored.following.push('adam')
Library.startBaseline(restored, 'adam')
const overlap = { ...newer, themes: [...doc.themes, { slug: 'pink', author: 'ada' }] }
assert.deepEqual(Library.releases(restored, overlap).items, [{ name: 'pink', artist: 'ada' }])
assert.equal(Library.finishBaseline(restored, ['adam'], live), null)
restored = Library.finishBaseline(restored, ['adam'], doc)
assert.deepEqual(Library.releases(restored, newer).items, [])
const batch = Library.releases(restored, { ...newer, themes: [
  { slug: 'two', author: 'adam' }, { slug: 'three', author: 'ada' }
] })
assert.equal(batch.items.length, 2)
assert.equal(Library.releases(Library.afterDelivery(restored, batch, true), doc), null)
restored.following = []
restored.alerts = false
Library.startBaseline(restored)
assert.equal(Library.releases(restored, newer), null)
assert.deepEqual(restored.seen, [])
console.log('ok - opt-in release notifications')
