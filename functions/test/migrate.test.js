const assert = require("node:assert/strict");
const { describe, it } = require("node:test");
const { planChanges, publicFields } = require("../scripts/migrate_live_data");

const plan = (documents) =>
  planChanges({
    users: new Map(),
    publicProfiles: new Map(),
    referralCodes: new Map(),
    codeGolfEntries: new Map(),
    ...documents,
  });

const amira = {
  email: "amira.secret@example.com",
  name: " Amira ",
  photoUrl: "https://example.com/amira.png",
  xp: 350,
  streak: 4,
  completedModuleIds: ["m1", "m2"],
};

describe("planChanges", () => {
  it("publishes a profile only where there is none", () => {
    const users = new Map([
      ["amira", amira],
      ["badrul", { email: "badrul@example.com" }],
    ]);
    const publicProfiles = new Map([["badrul", { displayName: "Badrul" }]]);
    const changes = plan({ users, publicProfiles });
    assert.deepEqual(
      changes.map(({ path, create }) => ({ path, create })),
      [
        {
          path: "publicProfiles/amira",
          create: {
            displayName: "Amira",
            photoUrl: "https://example.com/amira.png",
            xp: 350,
            streak: 4,
            completedCount: 2,
          },
        },
      ]
    );
  });

  it("never publishes an email address", () => {
    const { displayName } = publicFields({ email: "amira.secret@example.com" });
    assert.equal(displayName, "Coder");
  });

  it("removes everything but the owner's UID from referral codes", () => {
    const [change, ...rest] = plan({
      referralCodes: new Map([
        [
          "NGAMIRA000",
          {
            ownerUid: "amira",
            ownerName: "Amira",
            ownerEmail: "amira.secret@example.com",
            updatedAt: 1,
          },
        ],
        ["NGBADRUL00", { ownerUid: "badrul", updatedAt: 1 }],
      ]),
    });
    assert.equal(change.path, "referralCodes/NGAMIRA000");
    assert.deepEqual(change.remove, ["ownerEmail", "ownerName"]);
    assert.deepEqual(rest, []);
  });

  it("moves solutions out of the public Code Golf entries", () => {
    const entry = { uid: "amira", moduleId: "m1", playerName: "amira.secret" };
    const [change, ...rest] = plan({
      users: new Map([["amira", amira]]),
      publicProfiles: new Map([["amira", {}]]),
      codeGolfEntries: new Map([
        ["m1_amira", { ...entry, source: "move.right()" }],
        ["m4_amira", { ...entry, moduleId: "m4" }],
      ]),
    });
    assert.equal(change.path, "codeGolfEntries/m1_amira");
    assert.deepEqual(change.remove, ["source"]);
    assert.deepEqual(change.update, { playerName: "Amira" });
    assert.deepEqual(change.also, {
      path: "codeGolfSources/m1_amira",
      set: { uid: "amira", moduleId: "m1", source: "move.right()" },
    });
    assert.deepEqual(rest, []);
  });
});
