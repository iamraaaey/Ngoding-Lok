/**
 * Brings data from older app versions to the layout that firestore.rules now
 * expects. Run it once, after deploying the new rules and the new app:
 *
 *     npm run migrate               only shows what would change
 *     npm run migrate -- --apply    changes it
 *
 * It needs credentials for the project: either `gcloud auth
 * application-default login`, or GOOGLE_APPLICATION_CREDENTIALS pointing at a
 * service account key. Running it twice is harmless.
 */
const { initializeApp } = require("firebase-admin/app");
const { FieldValue, getFirestore } = require("firebase-admin/firestore");

const PROJECT_ID = process.env.GOOGLE_CLOUD_PROJECT || "ngoding-lok";

/** Same as UserSession.publicName in the app: never part of the email. */
function publicName(user) {
  const name = user.name?.trim() || "Coder";
  return [...name].slice(0, 80).join("").trim();
}

/** Same as UserRepository.publicFieldsOf in the app. */
function publicFields(user) {
  return {
    displayName: publicName(user),
    photoUrl: user.photoUrl?.startsWith("https://") ? user.photoUrl : null,
    xp: user.xp ?? 0,
    streak: user.streak ?? 1,
    completedCount: user.completedModuleIds?.length ?? 0,
  };
}

/**
 * Lists the changes that are still needed. Takes one Map of documents by ID
 * for each collection.
 */
function planChanges({ users, publicProfiles, referralCodes, codeGolfEntries }) {
  const changes = [];

  // Friends and the leaderboard read public profiles now. The app writes its
  // own learner's, so this is for everyone who has not been back yet.
  for (const [uid, user] of users) {
    if (publicProfiles.has(uid)) continue;
    changes.push({
      why: "has no public profile",
      path: `publicProfiles/${uid}`,
      create: publicFields(user),
    });
  }

  // Codes used to show their owner's name and email address to everyone.
  for (const [code, data] of referralCodes) {
    const extra = Object.keys(data).filter(
      (field) => field !== "ownerUid" && field !== "updatedAt"
    );
    if (extra.length === 0) continue;
    changes.push({
      why: `shows ${extra.sort().join(", ")}`,
      path: `referralCodes/${code}`,
      remove: extra,
    });
  }

  // Solutions used to be part of the public entry.
  for (const [id, entry] of codeGolfEntries) {
    if (typeof entry.source !== "string") continue;
    changes.push({
      why: "shows its solution",
      path: `codeGolfEntries/${id}`,
      remove: ["source"],
      // The old name could be the first half of an email address.
      update: { playerName: publicName(users.get(entry.uid) ?? {}) },
      also: {
        path: `codeGolfSources/${id}`,
        set: {
          uid: entry.uid,
          moduleId: entry.moduleId,
          source: entry.source,
        },
      },
    });
  }
  return changes;
}

async function main() {
  const apply = process.argv.includes("--apply");
  initializeApp({ projectId: PROJECT_ID });
  const db = getFirestore();

  const documents = {};
  const readAt = new Map();
  for (const name of [
    "users",
    "publicProfiles",
    "referralCodes",
    "codeGolfEntries",
  ]) {
    const { docs } = await db.collection(name).get();
    documents[name] = new Map(docs.map((doc) => [doc.id, doc.data()]));
    for (const doc of docs) readAt.set(doc.ref.path, doc.updateTime);
  }

  const changes = planChanges(documents);
  console.log(`${PROJECT_ID}: ${changes.length} documents to change.`);
  let failed = 0;
  for (const { why, path, create, remove = [], update, also } of changes) {
    console.log(`  ${path} ${why}`);
    if (!apply) continue;

    const updatedAt = FieldValue.serverTimestamp();
    const batch = db.batch();
    if (create) {
      batch.create(db.doc(path), { ...create, updatedAt });
    } else {
      const removals = remove.map((field) => [field, FieldValue.delete()]);
      batch.update(
        db.doc(path),
        { ...Object.fromEntries(removals), ...update, updatedAt },
        // Leave it to the next run if a learner changed it in the meantime.
        { lastUpdateTime: readAt.get(path) }
      );
    }
    if (also) batch.set(db.doc(also.path), { ...also.set, updatedAt });
    try {
      await batch.commit();
    } catch (error) {
      failed++;
      console.error(`    not changed: ${error.message}`);
    }
  }

  if (!apply) {
    console.log("Nothing was changed. Add --apply to change them.");
  } else if (failed > 0) {
    console.log(`${failed} were not changed. Run this again.`);
    process.exitCode = 1;
  }
}

if (require.main === module) {
  main().catch((error) => {
    console.error(error.message);
    process.exitCode = 1;
  });
}

module.exports = { planChanges, publicFields };
