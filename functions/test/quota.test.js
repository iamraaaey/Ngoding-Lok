const assert = require("node:assert/strict");
const { describe, it } = require("node:test");
const { decideQuota, HINTS_PER_HOUR } = require("../lib/quota");

const MINUTE = 60 * 1000;
const NOW = 1_800_000_000_000;

describe("decideQuota", () => {
  it("allows 20 hints in an hour and refuses the next", () => {
    let hits = [];
    for (let i = 0; i < HINTS_PER_HOUR; i++) {
      const decision = decideQuota(hits, NOW + i * MINUTE);
      assert.ok(decision.allowed, `hint ${i + 1}`);
      hits = decision.hits;
    }
    const refused = decideQuota(hits, NOW + 30 * MINUTE);
    assert.equal(refused.allowed, false);
    assert.equal(refused.retryAfterSeconds, 30 * 60);
    assert.equal(refused.hits.length, HINTS_PER_HOUR);
  });

  it("frees one hint when the oldest is an hour old", () => {
    const hits = Array.from({ length: 20 }, (_, i) => NOW + i * MINUTE);
    assert.equal(decideQuota(hits, NOW + 60 * MINUTE - 1).allowed, false);
    const later = decideQuota(hits, NOW + 60 * MINUTE);
    assert.equal(later.allowed, true);
    assert.equal(later.hits.length, 20);
    assert.equal(decideQuota(later.hits, NOW + 60 * MINUTE).allowed, false);
  });

  it("forgets old hints, so the stored list stays short", () => {
    const old = Array.from({ length: 20 }, (_, i) => NOW - 2 * 60 * MINUTE + i);
    assert.deepEqual(decideQuota(old, NOW).hits, [NOW]);
  });
});
