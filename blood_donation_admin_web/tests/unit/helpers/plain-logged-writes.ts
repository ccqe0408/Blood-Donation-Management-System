import { setDoc, updateDoc, type DocumentData, type DocumentReference } from "firebase/firestore";

/**
 * For data tests that check what a function saves: saveLogged / stageLogged
 * become the plain write they wrap, so the test sees the change itself. The
 * log entry that goes with it is tested in audit-log.test.ts.
 */
export function withPlainLoggedWrites<T extends object>(actual: T): T {
  type W = { set: (r: unknown, d: unknown) => void; update: (r: unknown, d: unknown) => void };
  return {
    ...actual,
    saveLogged: async (ref: DocumentReference, fields: DocumentData, _log: unknown, mode = "update") =>
      mode === "set" ? setDoc(ref, fields) : updateDoc(ref, fields),
    stageLogged: (w: W, ref: DocumentReference, fields: DocumentData, _log: unknown, mode = "update") =>
      mode === "set" ? w.set(ref, fields) : w.update(ref, fields),
  };
}
