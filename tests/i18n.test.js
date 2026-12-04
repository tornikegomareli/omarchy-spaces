const assert = require("node:assert/strict")
const fs = require("node:fs")
const path = require("node:path")

const read = file => fs.readFileSync(path.join(__dirname, "..", file), "utf8")
const messages = new Map()
for (const file of ["Spaces.qml", "SpacesSettings.qml"]) {
  const qml = read(file)
  for (const [, lookup, key] of qml.matchAll(/strings\.(t|tn)\("([^"]+)"/g))
    messages.set(key, lookup === "tn")
  for (const [, key] of qml.matchAll(/labelKey: "([^"]+)"/g))
    messages.set(key, false)
}
assert.ok(messages.size > 0, "Spaces should use plugin translation keys")

const en = JSON.parse(read("i18n/en.json"))
const zh = JSON.parse(read("i18n/zh-CN.json"))
assert.deepEqual(Object.keys(en).sort(), [...messages.keys()].sort(), "English catalog coverage")
assert.deepEqual(Object.keys(zh).sort(), Object.keys(en).sort(), "Simplified Chinese catalog coverage")

const placeholders = text => (text.match(/%\d+/g) || []).sort()
for (const [key, plural] of messages) {
  if (plural) {
    assert.deepEqual(Object.keys(en[key]).sort(), ["one", "other"], key)
    assert.deepEqual(Object.keys(zh[key]), ["other"], key)
    assert.deepEqual(placeholders(en[key].one), placeholders(en[key].other), key)
  }
  const source = plural ? en[key].other : en[key]
  const translation = plural ? zh[key].other : zh[key]
  assert.ok(translation.trim(), `Empty translation for ${key}`)
  assert.deepEqual(placeholders(translation), placeholders(source), key)
}

console.log(`Verified ${messages.size} translation keys and their placeholders`)
