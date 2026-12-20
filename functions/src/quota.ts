import { FieldValue, Firestore } from "firebase-admin/firestore";

export const HINTS_PER_HOUR = 20;
const HOUR_MS = 60 * 60 * 1000;

export interface QuotaDecision {
  allowed: boolean;
  /** Times of the hints that still count, in milliseconds, oldest first. */
  hits: number[];
  /** Seconds until the next hint is possible. Zero when allowed. */
  retryAfterSeconds: number;
}

/** Sliding window: each hint counts for exactly one hour. */
export function decideQuota(hits: number[], now: number): QuotaDecision {
  const recent = hits.filter((at) => at > now - HOUR_MS && at <= now);
  if (recent.length < HINTS_PER_HOUR) {
    return { allowed: true, hits: [...recent, now], retryAfterSeconds: 0 };
  }
  const freesUpAt = recent[recent.length - HINTS_PER_HOUR] + HOUR_MS;
  return {
    allowed: false,
    hits: recent,
    retryAfterSeconds: Math.max(1, Math.ceil((freesUpAt - now) / 1000)),
  };
}

/**
 * Counts one hint against the learner's hourly quota. The transaction keeps
 * parallel requests from slipping past the limit. `hintUsage` has no client
 * access in firestore.rules, so learners cannot reset their own count.
 */
export async function takeHintFromQuota(
  db: Firestore,
  uid: string,
  now = Date.now(),
): Promise<QuotaDecision> {
  const ref = db.collection("hintUsage").doc(uid);
  return db.runTransaction(async (transaction) => {
    const stored = (await transaction.get(ref)).get("hits");
    const hits = Array.isArray(stored)
      ? stored.filter((at): at is number => typeof at === "number")
      : [];
    const decision = decideQuota(hits, now);
    if (decision.allowed) {
      transaction.set(ref, {
        hits: decision.hits,
        updatedAt: FieldValue.serverTimestamp(),
      });
    }
    return decision;
  });
}
