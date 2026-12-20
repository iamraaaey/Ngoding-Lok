import { GoogleGenAI, Schema, Type } from "@google/genai";
import { initializeApp } from "firebase-admin/app";
import { getAuth } from "firebase-admin/auth";
import { getFirestore } from "firebase-admin/firestore";
import { logger } from "firebase-functions";
import { defineSecret } from "firebase-functions/params";
import { onRequest } from "firebase-functions/v2/https";
import {
  BadRequest,
  buildPrompt,
  Hint,
  HintRequest,
  leaksSolution,
  parseHint,
  parseHintRequest,
  SYSTEM_PROMPT,
} from "./hints";
import { takeHintFromQuota } from "./quota";

initializeApp();

const geminiApiKey = defineSecret("GEMINI_API_KEY");

/** Override in functions/.env when Google retires this model. */
const HINT_MODEL = process.env.HINT_MODEL || "gemini-3.5-flash-lite";

/** Browsers may call the function from the hosted app only. */
const ALLOWED_ORIGINS = [
  "https://ngoding-lok.web.app",
  "https://ngoding-lok.firebaseapp.com",
];

const HINT_SCHEMA: Schema = {
  type: Type.OBJECT,
  properties: {
    hintTitle: { type: Type.STRING },
    hintMessage: { type: Type.STRING },
  },
  required: ["hintTitle", "hintMessage"],
};

export const generateSocraticHint = onRequest(
  {
    region: "us-central1",
    secrets: [geminiApiKey],
    cors: ALLOWED_ORIGINS,
    maxInstances: 10,
    timeoutSeconds: 30,
  },
  async (req, res) => {
    if (req.method !== "POST") {
      res.status(405).json({ error: "Method not allowed" });
      return;
    }

    const token = /^Bearer (.+)$/.exec(req.get("authorization") ?? "")?.[1];
    if (!token) {
      res.status(401).json({ error: "Firebase authentication is required" });
      return;
    }
    let uid: string;
    try {
      uid = (await getAuth().verifyIdToken(token)).uid;
    } catch {
      res.status(401).json({ error: "Invalid Firebase authentication token" });
      return;
    }

    let request: HintRequest;
    try {
      request = parseHintRequest(req.body);
    } catch (error) {
      if (!(error instanceof BadRequest)) throw error;
      res.status(error.status).json({ error: error.message });
      return;
    }

    // Without a working quota check, refuse rather than call Gemini unmetered.
    try {
      const quota = await takeHintFromQuota(getFirestore(), uid);
      if (!quota.allowed) {
        res.set("Retry-After", String(quota.retryAfterSeconds));
        res.status(429).json({
          error: "Hourly hint limit reached",
          retryAfterSeconds: quota.retryAfterSeconds,
        });
        return;
      }
    } catch (error) {
      logger.error("Hint quota check failed", error);
      res.status(503).json({ error: "Hints are unavailable right now" });
      return;
    }

    try {
      const hint = await askGemini(request);
      if (!hint) {
        res.status(502).json({ error: "Model did not return a usable hint" });
        return;
      }
      res.status(200).json({ ...hint, hintLevel: request.level });
    } catch (error) {
      logger.error("Hint generation failed", error);
      res.status(502).json({ error: "Hint generation failed" });
    }
  }
);

/** Asks for a hint, and once more if the first one gives the answer away. */
async function askGemini(request: HintRequest): Promise<Hint | null> {
  const ai = new GoogleGenAI({
    apiKey: geminiApiKey.value(),
    httpOptions: { timeout: 10_000 },
  });
  for (let attempt = 1; attempt <= 2; attempt++) {
    const response = await ai.models.generateContent({
      model: HINT_MODEL,
      contents: buildPrompt(request),
      config: {
        systemInstruction: SYSTEM_PROMPT,
        responseMimeType: "application/json",
        responseSchema: HINT_SCHEMA,
        maxOutputTokens: 1024,
      },
    });
    const hint = parseHint(response.text);
    if (hint && !leaksSolution(request, hint)) return hint;
    logger.warn("Discarded an unusable hint", {
      moduleId: request.moduleId,
      level: request.level,
      attempt,
      reason: hint ? "contains code" : "unreadable answer",
    });
  }
  return null;
}
