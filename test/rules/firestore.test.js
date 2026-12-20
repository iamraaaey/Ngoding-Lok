// Checks firestore.rules against the Firestore emulator: npm test
const { readFileSync } = require("node:fs");
const { after, before, beforeEach, describe, it } = require("node:test");
const {
  assertFails,
  assertSucceeds,
  initializeTestEnvironment,
} = require("@firebase/rules-unit-testing");
const {
  arrayUnion,
  collection,
  deleteDoc,
  doc,
  getDoc,
  getDocs,
  increment,
  limit,
  query,
  serverTimestamp,
  setDoc,
  updateDoc,
  writeBatch,
} = require("firebase/firestore");

const AMIRA = "amira0000000000000000000000a";
const BADRUL = "badrul000000000000000000000b";
const AMIRA_CODE = "NGAMIRA000";
const BADRUL_CODE = "NGBADRUL00";

const DAY_MS = 24 * 60 * 60 * 1000;
/** The local calendar day, as the app stores it. */
const day = (offset = 0) => {
  const date = new Date(Date.now() + offset * DAY_MS);
  const part = (value) => String(value).padStart(2, "0");
  return [
    date.getFullYear(),
    part(date.getMonth() + 1),
    part(date.getDate()),
  ].join("-");
};

const newProfile = (changes = {}) => ({
  email: "learner@example.com",
  name: "Learner",
  photoUrl: null,
  xp: 0,
  completedModuleIds: [],
  streak: 1,
  bestStreak: 1,
  lastActivityDate: null,
  moduleScores: {},
  modulePerformance: {},
  moduleActivity: {},
  streakFreezes: 0,
  cyberRoomProgress: {},
  badges: [],
  achievementIds: [],
  referralCode: null,
  referredBy: null,
  referralRewardClaimed: false,
  friendIds: [],
  updatedAt: serverTimestamp(),
  ...changes,
});

describe("firestore.rules", () => {
  let env;

  before(async () => {
    env = await initializeTestEnvironment({
      projectId: "demo-ngoding-lok",
      firestore: { rules: readFileSync("firestore.rules", "utf8") },
    });
  });
  after(() => env?.cleanup());
  beforeEach(() => env.clearFirestore());

  const as = (uid) => env.authenticatedContext(uid).firestore();
  const visitor = () => env.unauthenticatedContext().firestore();
  const seed = (docs) =>
    env.withSecurityRulesDisabled(async (context) => {
      for (const [path, data] of Object.entries(docs)) {
        await setDoc(doc(context.firestore(), path), data);
      }
    });

  describe("users", () => {
    const amira = `users/${AMIRA}`;

    it("can be read by their owner only, and never listed", async () => {
      await seed({ [amira]: newProfile() });
      await assertSucceeds(getDoc(doc(as(AMIRA), amira)));
      await assertFails(getDoc(doc(as(BADRUL), amira)));
      await assertFails(getDoc(doc(visitor(), amira)));
      await assertFails(getDocs(query(collection(as(AMIRA), "users"), limit(1))));
    });

    it("start from zero", async () => {
      const mine = doc(as(AMIRA), amira);
      for (const headStart of [
        { xp: 10 },
        { completedModuleIds: ["m1"] },
        { moduleScores: { m1: 100 } },
        { streak: 30 },
        { streakFreezes: 1 },
        { friendIds: [BADRUL] },
        { referralRewardClaimed: true },
        { role: "admin" },
      ]) {
        await assertFails(setDoc(mine, newProfile(headStart)));
      }
      await assertFails(setDoc(doc(as(BADRUL), amira), newProfile()));
      await assertSucceeds(setDoc(mine, newProfile()));
      await assertFails(deleteDoc(mine));
    });

    it("let the owner edit the fields that earn nothing", async () => {
      await seed({ [amira]: newProfile({ xp: 120 }) });
      const mine = doc(as(AMIRA), amira);
      await assertSucceeds(
        updateDoc(mine, {
          name: "Amira",
          badges: arrayUnion("First Flag"),
          "moduleActivity.m1": { sessions: 1 },
          updatedAt: serverTimestamp(),
        }),
      );
      await assertFails(updateDoc(doc(as(BADRUL), amira), { name: "Hacked" }));
    });

    it("keep progress out of reach of direct edits", async () => {
      await seed({ [amira]: newProfile({ xp: 120 }) });
      const mine = doc(as(AMIRA), amira);
      for (const edit of [
        { xp: 9999 },
        { completedModuleIds: ["m13"] },
        { moduleScores: { m13: 700 } },
        { streak: 99, bestStreak: 99 },
        { streakFreezes: 5 },
        { friendIds: [BADRUL] },
        { referralRewardClaimed: true },
        { name: "Amira", xp: 9999 },
      ]) {
        await assertFails(updateDoc(mine, edit));
      }
    });

    describe("completing a module", () => {
      const clear = (id, score, changes = {}) => ({
        xp: increment(score),
        completedModuleIds: arrayUnion(id),
        [`moduleScores.${id}`]: score,
        [`modulePerformance.${id}`]: { score, attempts: 1 },
        [`moduleActivity.${id}`]: { sessions: 1, failedRuns: 2 },
        lastModuleId: id,
        achievementIds: arrayUnion("first_steps"),
        updatedAt: serverTimestamp(),
        ...changes,
      });

      it("adds its score to the XP", async () => {
        await seed({ [amira]: newProfile() });
        const mine = doc(as(AMIRA), amira);
        await assertSucceeds(updateDoc(mine, clear("m1", 100)));
        await assertSucceeds(updateDoc(mine, clear("cyber-warmup", 350)));
      });

      it("refuses scores and XP that do not add up", async () => {
        await seed({ [amira]: newProfile() });
        const mine = doc(as(AMIRA), amira);
        await assertFails(updateDoc(mine, clear("m1", 101)));
        await assertFails(updateDoc(mine, clear("m1", 9)));
        await assertFails(updateDoc(mine, clear("m1", 50.5)));
        await assertFails(updateDoc(mine, clear("no-such-module", 50)));
        await assertFails(updateDoc(mine, clear("m1", 100, { xp: 700 })));
        await assertFails(
          updateDoc(mine, clear("m1", 100, { streakFreezes: 1 })),
        );
      });

      it("takes one module at a time", async () => {
        await seed({ [amira]: newProfile() });
        const mine = doc(as(AMIRA), amira);
        await assertFails(
          updateDoc(
            mine,
            clear("m1", 100, { completedModuleIds: ["m1", "m13"] }),
          ),
        );
        await assertFails(
          updateDoc(
            mine,
            clear("m1", 100, { "moduleScores.m13": 700, xp: 800 }),
          ),
        );
      });

      it("pays only the improvement on a replay", async () => {
        await seed({
          [amira]: newProfile({
            xp: 60,
            completedModuleIds: ["m1"],
            moduleScores: { m1: 60 },
            modulePerformance: { m1: { score: 60, attempts: 1 } },
          }),
        });
        const mine = doc(as(AMIRA), amira);
        await assertFails(updateDoc(mine, clear("m1", 90)));
        await assertFails(updateDoc(mine, clear("m1", 40, { xp: 60 })));
        await assertSucceeds(updateDoc(mine, clear("m1", 90, { xp: 90 })));
        // A worse run keeps the best score and only counts the attempt.
        await assertSucceeds(updateDoc(mine, clear("m1", 90, { xp: 90 })));
      });
    });

    describe("the streak", () => {
      const active = (streak, changes = {}) => ({
        streak,
        bestStreak: streak,
        lastActivityDate: day(),
        streakFreezes: 0,
        achievementIds: arrayUnion("first_steps"),
        updatedAt: serverTimestamp(),
        ...changes,
      });
      const start = (changes) =>
        seed({ [amira]: newProfile({ streak: 4, bestStreak: 4, ...changes }) });

      it("grows by one after a day in a row", async () => {
        await start({ lastActivityDate: day(-1) });
        const mine = doc(as(AMIRA), amira);
        await assertFails(updateDoc(mine, active(6)));
        await assertFails(updateDoc(mine, active(5, { bestStreak: 50 })));
        await assertSucceeds(updateDoc(mine, active(5)));
        // Once a day.
        await assertFails(updateDoc(mine, active(6)));
      });

      it("starts over after a missed day, and keeps the record", async () => {
        await start({ lastActivityDate: day(-2) });
        const mine = doc(as(AMIRA), amira);
        await assertFails(updateDoc(mine, active(5)));
        await assertSucceeds(updateDoc(mine, active(1, { bestStreak: 4 })));
      });

      it("survives one missed day for one freeze", async () => {
        await start({ lastActivityDate: day(-2), streakFreezes: 2 });
        const mine = doc(as(AMIRA), amira);
        await assertFails(updateDoc(mine, active(5, { streakFreezes: 2 })));
        await assertFails(updateDoc(mine, active(5, { streakFreezes: 0 })));
        await assertSucceeds(updateDoc(mine, active(5, { streakFreezes: 1 })));
      });

      it("starts on the first day", async () => {
        await start({ streak: 1, bestStreak: 1 });
        const mine = doc(as(AMIRA), amira);
        await assertFails(updateDoc(mine, active(2)));
        await assertSucceeds(updateDoc(mine, active(1)));
      });

      it("only counts today", async () => {
        await start({ lastActivityDate: day(-9) });
        const mine = doc(as(AMIRA), amira);
        for (const lastActivityDate of [day(-4), day(3), "soon"]) {
          await assertFails(
            updateDoc(mine, active(1, { bestStreak: 4, lastActivityDate })),
          );
        }
      });
    });

    it("keep working for accounts from older app versions", async () => {
      const legacy = { email: "amira@example.com", xp: 40, streak: 2 };
      await seed({ [amira]: { ...legacy, completedModuleIds: ["m1"] } });
      const mine = doc(as(AMIRA), amira);
      await assertSucceeds(
        updateDoc(mine, {
          streak: 1,
          bestStreak: 2,
          lastActivityDate: day(),
          streakFreezes: 0,
          achievementIds: ["first_steps"],
          updatedAt: serverTimestamp(),
        }),
      );
      await assertSucceeds(
        updateDoc(mine, {
          xp: 190,
          completedModuleIds: ["m1", "m4"],
          "moduleScores.m4": 150,
          "modulePerformance.m4": { score: 150, attempts: 1 },
          lastModuleId: "m4",
          updatedAt: serverTimestamp(),
        }),
      );
    });

    it("sell a streak freeze for 200 XP", async () => {
      await seed({ [amira]: newProfile({ xp: 350 }) });
      const mine = doc(as(AMIRA), amira);
      await assertFails(updateDoc(mine, { xp: 250, streakFreezes: 1 }));
      await assertFails(updateDoc(mine, { xp: 150, streakFreezes: 2 }));
      await assertSucceeds(updateDoc(mine, { xp: 150, streakFreezes: 1 }));
      await assertFails(updateDoc(mine, { xp: -50, streakFreezes: 2 }));
    });
  });

  describe("referrals", () => {
    /** What the app commits when Badrul uses Amira's code. */
    const redeem = (db, { code = AMIRA_CODE, referrer = AMIRA } = {}) => {
      const batch = writeBatch(db);
      batch.update(doc(db, `users/${BADRUL}`), {
        xp: increment(50),
        friendIds: arrayUnion(referrer),
        referredBy: referrer,
        referralRewardClaimed: true,
        updatedAt: serverTimestamp(),
      });
      batch.update(doc(db, `users/${referrer}`), {
        xp: increment(50),
        friendIds: arrayUnion(BADRUL),
        updatedAt: serverTimestamp(),
      });
      batch.set(doc(db, `referralRedemptions/${BADRUL}`), {
        inviteeUid: BADRUL,
        referrerUid: referrer,
        code,
        rewardXp: 50,
        createdAt: serverTimestamp(),
      });
      return batch.commit();
    };

    beforeEach(() =>
      seed({
        [`users/${AMIRA}`]: newProfile({ xp: 100 }),
        [`users/${BADRUL}`]: newProfile(),
        [`referralCodes/${AMIRA_CODE}`]: { ownerUid: AMIRA },
      })
    );

    it("reward both learners once", async () => {
      await assertSucceeds(redeem(as(BADRUL)));
      await assertFails(redeem(as(BADRUL)));
    });

    it("cannot be repeated for the referrer alone", async () => {
      await assertSucceeds(redeem(as(BADRUL)));
      await assertFails(
        updateDoc(doc(as(BADRUL), `users/${AMIRA}`), {
          xp: increment(50),
          friendIds: arrayUnion(BADRUL),
        }),
      );
    });

    it("need a redemption that matches the code's owner", async () => {
      await assertFails(
        updateDoc(doc(as(BADRUL), `users/${AMIRA}`), {
          xp: increment(50),
          friendIds: arrayUnion(BADRUL),
        }),
      );
      await assertFails(
        updateDoc(doc(as(BADRUL), `users/${BADRUL}`), {
          xp: increment(50),
          friendIds: arrayUnion(AMIRA),
          referredBy: AMIRA,
          referralRewardClaimed: true,
        }),
      );
      await assertFails(redeem(as(BADRUL), { code: "NGNOBODY00" }));
      await seed({
        [`referralCodes/${BADRUL_CODE}`]: { ownerUid: BADRUL },
      });
      await assertFails(
        redeem(as(BADRUL), { code: BADRUL_CODE, referrer: BADRUL }),
      );
    });

    it("can restore a lost link without paying twice", async () => {
      await assertSucceeds(redeem(as(BADRUL)));
      await env.withSecurityRulesDisabled((context) =>
        updateDoc(doc(context.firestore(), `users/${BADRUL}`), {
          friendIds: [],
        })
      );
      const mine = doc(as(BADRUL), `users/${BADRUL}`);
      const link = {
        friendIds: arrayUnion(AMIRA),
        referredBy: AMIRA,
        referralRewardClaimed: true,
      };
      await assertFails(updateDoc(mine, { ...link, xp: increment(50) }));
      await assertSucceeds(updateDoc(mine, link));
    });

    it("use a code that follows from the owner's UID", async () => {
      const code = { ownerUid: BADRUL, updatedAt: serverTimestamp() };
      const mine = doc(as(BADRUL), `referralCodes/${BADRUL_CODE}`);
      await assertFails(
        setDoc(mine, { ...code, ownerEmail: "badrul@example.com" }),
      );
      await assertSucceeds(setDoc(mine, code));
      await assertSucceeds(getDoc(doc(as(AMIRA), mine.path)));
      // Taking over somebody else's code, or a free one.
      await assertFails(
        setDoc(doc(as(BADRUL), `referralCodes/${AMIRA_CODE}`), code),
      );
      await assertFails(setDoc(doc(as(BADRUL), "referralCodes/NGCOOL"), code));
    });
  });

  describe("publicProfiles", () => {
    const shown = (changes = {}) => ({
      displayName: "Amira",
      photoUrl: "https://lh3.googleusercontent.com/a/photo",
      xp: 100,
      streak: 3,
      completedCount: 1,
      updatedAt: serverTimestamp(),
      ...changes,
    });
    beforeEach(() =>
      seed({
        [`users/${AMIRA}`]: newProfile({
          xp: 100,
          streak: 3,
          completedModuleIds: ["m1"],
        }),
      })
    );

    it("have to match the private profile", async () => {
      const mine = doc(as(AMIRA), `publicProfiles/${AMIRA}`);
      for (const lie of [
        { xp: 101 },
        { streak: 30 },
        { completedCount: 27 },
        { displayName: "" },
        { displayName: "x".repeat(81) },
        { photoUrl: "javascript:alert(1)" },
        { email: "amira@example.com" },
      ]) {
        await assertFails(setDoc(mine, shown(lie)));
      }
      await assertSucceeds(setDoc(mine, shown()));
      await assertSucceeds(setDoc(mine, shown({ photoUrl: null })));
      await assertFails(
        setDoc(doc(as(BADRUL), `publicProfiles/${AMIRA}`), shown()),
      );
    });

    it("are for signed-in learners, at most 50 at a time", async () => {
      await seed({ [`publicProfiles/${AMIRA}`]: shown() });
      const all = collection(as(BADRUL), "publicProfiles");
      await assertSucceeds(getDoc(doc(as(BADRUL), `publicProfiles/${AMIRA}`)));
      await assertSucceeds(getDocs(query(all, limit(50))));
      await assertFails(getDocs(query(all, limit(51))));
      await assertFails(getDocs(all));
      await assertFails(getDoc(doc(visitor(), `publicProfiles/${AMIRA}`)));
    });
  });

  describe("certificates", () => {
    const path = `certificates/${AMIRA}_m1`;
    const certificate = (changes = {}) => ({
      uid: AMIRA,
      moduleId: "m1",
      learnerName: "Amira",
      score: 80,
      issuedAt: serverTimestamp(),
      verifiedBy: "Ngoding Lok",
      ...changes,
    });
    beforeEach(() =>
      seed({
        [`users/${AMIRA}`]: newProfile({
          completedModuleIds: ["m1"],
          moduleScores: { m1: 80 },
        }),
      })
    );

    it("need a cleared module and its real score", async () => {
      const mine = doc(as(AMIRA), path);
      for (const forgery of [
        { score: 100 },
        { issuedAt: new Date("2024-01-01") },
        { learnerName: "" },
        { uid: BADRUL },
        { moduleTitle: "PhD in Computer Science" },
        { verifiedBy: "UNIMAS" },
      ]) {
        await assertFails(setDoc(mine, certificate(forgery)));
      }
      await assertFails(
        setDoc(
          doc(as(AMIRA), `certificates/${AMIRA}_m13`),
          certificate({ moduleId: "m13", score: 700 }),
        ),
      );
      await assertFails(
        setDoc(doc(as(AMIRA), "certificates/any-id"), certificate()),
      );
      await assertSucceeds(setDoc(mine, certificate()));
    });

    it("never change once they are issued", async () => {
      await seed({ [path]: certificate() });
      const mine = doc(as(AMIRA), path);
      await assertFails(updateDoc(mine, { score: 100 }));
      await assertFails(updateDoc(mine, { learnerName: "Somebody Else" }));
      await assertFails(updateDoc(mine, { issuedAt: new Date(0) }));
      await assertFails(deleteDoc(mine));
    });

    it("can be verified by anyone with the link, but not listed", async () => {
      await seed({ [path]: certificate() });
      await assertSucceeds(getDoc(doc(visitor(), path)));
      await assertFails(
        getDocs(query(collection(visitor(), "certificates"), limit(1))),
      );
    });
  });

  describe("code golf", () => {
    const id = `m1_${AMIRA}`;
    const SOURCE = "move.right()\nmove.down()"; // 24 bytes
    const submit = (db, entry = {}, source = SOURCE) => {
      const batch = writeBatch(db);
      batch.set(doc(db, `codeGolfSources/${id}`), {
        uid: AMIRA,
        moduleId: "m1",
        source,
        updatedAt: serverTimestamp(),
      });
      batch.set(doc(db, `codeGolfEntries/${id}`), {
        uid: AMIRA,
        track: "python",
        moduleId: "m1",
        moduleTitle: "Module 1: Sequential Steps",
        bytes: Buffer.byteLength(source),
        executionMs: 12000,
        completionScore: 90,
        accuracy: 0.9,
        playerName: "Amira",
        avatar: "\u{1F680}",
        completedAt: serverTimestamp(),
        updatedAt: serverTimestamp(),
        ...entry,
      });
      return batch.commit();
    };
    beforeEach(() =>
      seed({
        [`users/${AMIRA}`]: newProfile({ completedModuleIds: ["m1"] }),
        [`users/${BADRUL}`]: newProfile(),
      })
    );

    it("takes entries that match their source and level", async () => {
      await assertFails(submit(as(AMIRA), { bytes: 1 }));
      await assertFails(submit(as(AMIRA), { track: "java" }));
      await assertFails(submit(as(AMIRA), { completionScore: 101 }));
      await assertFails(submit(as(AMIRA), { source: SOURCE }));
      await assertFails(submit(as(BADRUL)));
      await assertSucceeds(submit(as(AMIRA)));
    });

    it("only replaces an entry with one that is not longer", async () => {
      await assertSucceeds(submit(as(AMIRA)));
      await assertFails(submit(as(AMIRA), {}, `${SOURCE}\n# done`));
      await assertSucceeds(submit(as(AMIRA), {}, "move.right()"));
      // The source cannot drift away from the entry it belongs to.
      await assertFails(
        updateDoc(doc(as(AMIRA), `codeGolfSources/${id}`), { source: "x" }),
      );
    });

    it("needs the level to be cleared first", async () => {
      await seed({ [`users/${AMIRA}`]: newProfile() });
      await assertFails(submit(as(AMIRA)));
    });

    it("shows standings to all, solutions to those who cleared", async () => {
      await assertSucceeds(submit(as(AMIRA)));
      await assertSucceeds(getDocs(collection(visitor(), "codeGolfEntries")));
      const source = `codeGolfSources/${id}`;
      await assertFails(getDoc(doc(visitor(), source)));
      await assertFails(getDoc(doc(as(BADRUL), source)));
      await seed({
        [`users/${BADRUL}`]: newProfile({ completedModuleIds: ["m1"] }),
      });
      await assertSucceeds(getDoc(doc(as(BADRUL), source)));
    });
  });

  it("keeps the hint quota away from learners", async () => {
    await seed({ [`hintUsage/${AMIRA}`]: { hits: [1] } });
    const mine = doc(as(AMIRA), `hintUsage/${AMIRA}`);
    await assertFails(getDoc(mine));
    await assertFails(setDoc(mine, { hits: [] }));
    await assertFails(deleteDoc(mine));
  });
});
