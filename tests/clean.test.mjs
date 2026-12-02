// node tests/clean.test.mjs
import { readFileSync } from "node:fs"
import assert from "node:assert/strict"

const src = readFileSync(new URL("../Model.js", import.meta.url), "utf8").replace(".pragma library", "")
const M = new Function(src + "; return { parseCleanState, cleanSeconds, secondsLeft }")()

assert.deepEqual(M.parseCleanState("armed 1764000000000 1764000060000\n"),
  { phase: "armed", engageAt: 1764000000000, deadline: 1764000060000 })
assert.equal(M.parseCleanState("active 1764000000000 1764000060000").phase, "active")
assert.equal(M.parseCleanState(""), null)
assert.equal(M.parseCleanState("off 1764000000000 1764000060000"), null)
assert.equal(M.parseCleanState("active 1764000060000 1764000000000"), null)
assert.equal(M.parseCleanState("active 1764000000000 1764000060000; rm -rf ~"), null)
assert.equal(M.parseCleanState("<b>active</b> 1764000000000 1764000060000"), null)

assert.equal(M.cleanSeconds(60), 60)
assert.equal(M.cleanSeconds("120"), 120)
assert.equal(M.cleanSeconds(1), 10)
assert.equal(M.cleanSeconds(99999), 600)
assert.equal(M.cleanSeconds("abc"), 60)
assert.equal(M.cleanSeconds("30s"), 60)
assert.equal(M.cleanSeconds(undefined), 60)

assert.equal(M.secondsLeft(5000, 0), 5)
assert.equal(M.secondsLeft(4001, 0), 5)
assert.equal(M.secondsLeft(0, 5000), 0)

console.log("clean tests passed")
