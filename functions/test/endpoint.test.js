const assert = require("node:assert/strict");
const { createRequire } = require("node:module");
const { after, before, beforeEach, describe, it } = require("node:test");

// The same Express that firebase-functions runs the handler with.
const express = createRequire(require.resolve("firebase-functions"))("express");

const APP_ORIGIN = "https://ngoding-lok.web.app";
const HINT = { hintTitle: "Think", hintMessage: "Which way is the flag?" };

/** Documents of the fake Firestore, by path. */
const docs = new Map();
let firestoreDown = false;
/** Answers the fake model gives, in order, and the calls it received. */
let answers = [];
let modelCalls = [];

/** Replaces a dependency before lib/index.js loads it. */
function fake(name, exports) {
  const id = require.resolve(name);
  require.cache[id] = { id, filename: id, loaded: true, exports };
}

fake("firebase-admin/app", { initializeApp() {} });
fake("firebase-admin/auth", {
  getAuth: () => ({
    async verifyIdToken(token) {
      if (!token.startsWith("valid-")) throw new Error("bad token");
      return { uid: token.slice("valid-".length) };
    },
  }),
});
fake("firebase-admin/firestore", {
  FieldValue: { serverTimestamp: () => "now" },
  getFirestore: () => ({
    collection: (collection) => ({ doc: (id) => `${collection}/${id}` }),
    async runTransaction(body) {
      if (firestoreDown) throw new Error("firestore is down");
      return body({
        get: async (path) => ({ get: (field) => docs.get(path)?.[field] }),
        set: (path, data) => docs.set(path, data),
      });
    },
  }),
});
fake("@google/genai", {
  ...require("@google/genai"),
  GoogleGenAI: class {
    models = {
      generateContent: async (call) => {
        modelCalls.push(call);
        const answer = answers.shift();
        if (answer instanceof Error) throw answer;
        return { text: JSON.stringify(answer) };
      },
    };
  },
});
fake("firebase-functions", {
  ...require("firebase-functions"),
  logger: { error() {}, warn() {} },
});

process.env.GEMINI_API_KEY = "test-key";
const { generateSocraticHint } = require("../lib/index");

describe("generateSocraticHint", () => {
  let server;
  let url;

  before(async () => {
    const app = express();
    app.use(express.json());
    app.use((req, res) => generateSocraticHint(req, res));
    await new Promise((ready) => {
      server = app.listen(0, "127.0.0.1", ready);
    });
    url = `http://127.0.0.1:${server.address().port}/`;
  });
  after(() => server.close());
  beforeEach(() => {
    docs.clear();
    firestoreDown = false;
    answers = [];
    modelCalls = [];
  });

  const ask = (body, { token = "valid-amira", method = "POST" } = {}) =>
    fetch(url, {
      method,
      headers: {
        "Content-Type": "application/json",
        Origin: APP_ORIGIN,
        ...(token ? { Authorization: `Bearer ${token}` } : {}),
      },
      ...(method === "POST" ? { body: JSON.stringify(body) } : {}),
    });

  it("returns a hint and its level", async () => {
    answers = [HINT];
    const response = await ask({ moduleId: "m1", previousHints: ["Look up"] });
    assert.equal(response.status, 200);
    assert.deepEqual(await response.json(), { ...HINT, hintLevel: 2 });
    assert.equal(modelCalls[0].model, "gemini-3.5-flash-lite");
    assert.match(modelCalls[0].contents, /hint 2 of 3/);
  });

  it("answers browsers from the app's own origins only", async () => {
    const preflight = (origin) =>
      fetch(url, {
        method: "OPTIONS",
        headers: { Origin: origin, "Access-Control-Request-Method": "POST" },
      });
    const own = await preflight(APP_ORIGIN);
    assert.equal(own.headers.get("access-control-allow-origin"), APP_ORIGIN);
    for (const origin of [
      "https://evil.example",
      "https://ngoding-lok.web.app.evil.example",
      "http://localhost:5000",
    ]) {
      const other = await preflight(origin);
      assert.equal(other.headers.get("access-control-allow-origin"), null);
    }
  });

  it("refuses other methods, missing tokens and bad tokens", async () => {
    assert.equal((await ask({}, { method: "GET" })).status, 405);
    assert.equal((await ask({ moduleId: "m1" }, { token: "" })).status, 401);
    assert.equal((await ask({ moduleId: "m1" }, { token: "x" })).status, 401);
    assert.equal(modelCalls.length, 0);
  });

  it("refuses an unknown module without using up the quota", async () => {
    assert.equal((await ask({ moduleId: "nope" })).status, 400);
    assert.equal(docs.size, 0);
  });

  it("stops at 20 hints an hour for each learner", async () => {
    for (let i = 0; i < 20; i++) {
      answers = [HINT];
      assert.equal((await ask({ moduleId: "m1" })).status, 200);
    }
    const refused = await ask({ moduleId: "m1" });
    assert.equal(refused.status, 429);
    assert.ok(Number(refused.headers.get("retry-after")) > 3500);
    assert.equal(modelCalls.length, 20);

    answers = [HINT];
    const other = await ask({ moduleId: "m1" }, { token: "valid-badrul" });
    assert.equal(other.status, 200);
  });

  it("does not call the model when the quota cannot be checked", async () => {
    firestoreDown = true;
    assert.equal((await ask({ moduleId: "m1" })).status, 503);
    assert.equal(modelCalls.length, 0);
  });

  it("asks again when a hint gives the code away", async () => {
    answers = [{ hintTitle: "Fix", hintMessage: "Add move.down()." }, HINT];
    const response = await ask({ moduleId: "m1" });
    assert.equal((await response.json()).hintMessage, HINT.hintMessage);
    assert.equal(modelCalls.length, 2);
  });

  it("fails rather than show a second leak, or a model error", async () => {
    const leak = { hintTitle: "Fix", hintMessage: "Add move.down()." };
    answers = [leak, leak];
    assert.equal((await ask({ moduleId: "m1" })).status, 502);
    answers = [new Error("model is down")];
    assert.equal((await ask({ moduleId: "m1" })).status, 502);
  });
});
