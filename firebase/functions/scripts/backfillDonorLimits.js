// Fills the two registers added in December 2026 for accounts made before
// them (docs/shared-contract.md):
//   donorLimits/{identityId}  what still keeps a person from giving blood, kept
//                             by IC or passport so deleting the account does
//                             not clear it
//   bloodNumbers/{bloodNo}    which account holds each blood number
// It only adds, or makes a stored limit stricter: nothing is removed or eased,
// so it can be run again at any time (also after seedDemo.js --write). Blood
// numbers held by two accounts are listed for a person to sort out.
//
// Usage (from firebase/functions, with serviceAccount.json in place):
//   node scripts/backfillDonorLimits.js           preview only: what would be written
//   node scripts/backfillDonorLimits.js --write   write it
//   node scripts/backfillDonorLimits.js --check   test the calculation, no database
// With FIRESTORE_EMULATOR_HOST set it works on the donor app's local emulator
// instead (blood_donation_user/tool/emulator).

const assert = require("assert");
const path = require("path");
const fs = require("fs");

const PROJECT_ID = "blood-donation2-2ecb7";
const DAY = 24 * 60 * 60 * 1000;

/** As UserModel.identityId in the donor app and identityId in the rules. */
const identityId = (u) =>
  u.idType === "passport" ? `passport_${u.passportCountry || ""}_${u.icPassport.toUpperCase()}` : `ic_${u.icPassport}`;

// Times stay the stored Timestamp, never a Date: a Date drops the microseconds,
// and the console and the admin app ease a limit only when its time is exactly
// the record's own.
const nanos = (v) =>
  !v ? 0n
    : v instanceof Date ? BigInt(v.getTime()) * 1000000n
      : BigInt(v.seconds) * 1000000000n + BigInt(v.nanoseconds);
const later = (a, b) => (!a || nanos(b) > nanos(a) ? b || null : a);
const addDays = (v, days) =>
  v instanceof Date ? new Date(v.getTime() + days * DAY) : new v.constructor(v.seconds + days * 86400, v.nanoseconds);

/** The limit one account's own records set; null when nothing holds them. */
function limitOf(user, donations, deferrals, now) {
  let earliestDate = null;
  for (const d of donations) {
    if (d.status === "cancelled") continue;
    const next = d.nextEligibleDate
      || (d.donationDate && addDays(d.donationDate, d.donationType === "component" ? 14 : 90));
    earliestDate = later(earliestDate, next);
  }
  let permanent = false;
  for (const d of deferrals) {
    if (d.status !== "active") continue;
    if (d.deferredUntil) earliestDate = later(earliestDate, d.deferredUntil);
    else permanent = true;
  }
  if (earliestDate && nanos(earliestDate) <= nanos(now)) earliestDate = null;
  const deactivated = user.accountStatus === "deactivated";
  return earliestDate || permanent || deactivated ? { earliestDate, permanent, deactivated } : null;
}

/** The stricter of both, field by field. */
const stricter = (a, b) => ({
  earliestDate: later(a && a.earliestDate, b.earliestDate) || null,
  permanent: !!(a && a.permanent) || b.permanent,
  deactivated: !!(a && a.deactivated) || b.deactivated,
});

const same = (a, b) =>
  !!a && nanos(a.earliestDate) === nanos(b.earliestDate) && !!a.permanent === b.permanent && !!a.deactivated === b.deactivated;

/** Everything to write. Each input is a list of {id, ...data}. */
function plan({ users, donations, deferrals, limits, numbers }, now) {
  const by = (list) => {
    const map = new Map();
    for (const x of list) map.set(x.userId, [...(map.get(x.userId) || []), x]);
    return map;
  };
  const donationsOf = by(donations);
  const deferralsOf = by(deferrals);
  const stored = new Map(limits.map((l) => [l.id, l]));
  const wanted = new Map();
  for (const u of users) {
    if (!u.icPassport) continue;
    const own = limitOf(u, donationsOf.get(u.id) || [], deferralsOf.get(u.id) || [], now);
    if (own) wanted.set(identityId(u), stricter(wanted.get(identityId(u)), own));
  }
  const setLimits = [];
  for (const [id, own] of wanted) {
    const next = stricter(stored.get(id), own);
    if (!same(stored.get(id), next)) setLimits.push({ id, ...next });
  }

  const holder = new Map(numbers.map((n) => [n.id, n.userId]));
  const setNumbers = [];
  const duplicates = [];
  // The older account keeps a number two accounts hold.
  const oldestFirst = [...users].sort((a, b) => Number(nanos(a.createdAt) - nanos(b.createdAt)));
  for (const u of oldestFirst) {
    if (!u.bloodNo) continue;
    const held = holder.get(u.bloodNo);
    if (held === undefined) {
      holder.set(u.bloodNo, u.id);
      setNumbers.push({ id: u.bloodNo, userId: u.id });
    } else if (held !== u.id) {
      duplicates.push({ bloodNo: u.bloodNo, keptBy: held, alsoOn: u.id });
    }
  }
  const known = new Set(users.map((u) => u.id));
  return {
    setLimits, setNumbers, duplicates,
    noIdentity: users.filter((u) => !u.icPassport).length,
    noNumber: users.filter((u) => !u.bloodNo).length,
    // Records of accounts already deleted: whose IC they were is not known any more.
    orphans: new Set([...donations, ...deferrals].map((x) => x.userId).filter((id) => !known.has(id))).size,
  };
}

function check() {
  const now = new Date("2026-12-20T00:00:00Z");
  const at = (s) => new Date(s + "T00:00:00Z");
  const data = {
    users: [
      { id: "a", idType: "ic", icPassport: "900101015555", bloodNo: "BD-000001", createdAt: at("2026-02-01") },
      { id: "b", idType: "passport", passportCountry: "ID", icPassport: "x123", bloodNo: "BD-000001", createdAt: at("2026-01-01"), accountStatus: "deactivated" },
      { id: "c", idType: "ic", icPassport: "1", bloodNo: "BD-000002", createdAt: at("2026-03-01") },
      { id: "d", idType: "ic", icPassport: "2", bloodNo: "BD-000003", createdAt: at("2026-03-01") },
    ],
    donations: [
      { userId: "a", donationDate: at("2026-12-01"), status: "completed" },
      { userId: "a", donationDate: at("2026-12-10"), status: "cancelled" },
      { userId: "c", donationDate: at("2026-01-01"), status: "completed" },
      { userId: "gone", donationDate: at("2026-12-01") },
    ],
    deferrals: [
      { userId: "a", status: "active", deferredUntil: at("2027-01-01") },
      { userId: "d", status: "active", deferredUntil: null },
      { userId: "c", status: "cancelled", deferredUntil: null },
    ],
    limits: [{ id: "ic_2", earliestDate: at("2027-06-01"), permanent: false, deactivated: false }],
    numbers: [{ id: "BD-000002", userId: "c" }],
  };
  const p = plan(data, now);
  assert.deepStrictEqual(p.setLimits, [
    { id: "ic_900101015555", earliestDate: at("2027-03-01"), permanent: false, deactivated: false },
    { id: "passport_ID_X123", earliestDate: null, permanent: false, deactivated: true },
    { id: "ic_2", earliestDate: at("2027-06-01"), permanent: true, deactivated: false },
  ]);
  assert.deepStrictEqual(p.duplicates, [{ bloodNo: "BD-000001", keptBy: "b", alsoOn: "a" }]);
  assert.deepStrictEqual(p.setNumbers, [{ id: "BD-000001", userId: "b" }, { id: "BD-000003", userId: "d" }]);
  assert.strictEqual(p.orphans, 1);
  // Run again on what it wrote, it has nothing left to do.
  const again = plan({ ...data, limits: p.setLimits, numbers: [...data.numbers, ...p.setNumbers] }, now);
  assert.deepStrictEqual([again.setLimits, again.setNumbers], [[], []]);
  // The stored time comes back as it is, to the microsecond.
  const { Timestamp } = require("firebase-admin/firestore");
  const micro = new Timestamp(1800000000, 123456000);
  const timed = (donation) => plan({ users: [data.users[0]], donations: [{ userId: "a", ...donation }], deferrals: [], limits: [], numbers: [] }, now)
    .setLimits[0].earliestDate;
  assert.strictEqual(timed({ nextEligibleDate: micro }), micro);
  assert.ok(timed({ donationDate: micro }).isEqual(new Timestamp(1800000000 + 90 * 86400, 123456000)));
  assert.ok(timed({ donationDate: micro, donationType: "component" }).isEqual(new Timestamp(1800000000 + 14 * 86400, 123456000)));
  console.log("Calculation OK.");
}

async function main() {
  const write = process.argv.includes("--write");
  const admin = require("firebase-admin");
  const saPath = path.join(__dirname, "..", "serviceAccount.json");
  const emulator = process.env.FIRESTORE_EMULATOR_HOST;
  admin.initializeApp(
    emulator ? { projectId: process.env.GCLOUD_PROJECT || "demo-bd-user" }
      : fs.existsSync(saPath) ? { credential: admin.credential.cert(require(saPath)), projectId: PROJECT_ID }
        : { projectId: PROJECT_ID });
  const db = admin.firestore();
  const read = async (name) => (await db.collection(name).get()).docs.map((d) => ({ ...d.data(), id: d.id }));
  const [users, donations, deferrals, limits, numbers] =
    await Promise.all(["users", "donationRecords", "deferrals", "donorLimits", "bloodNumbers"].map(read));
  const p = plan({ users, donations, deferrals, limits, numbers }, new Date());

  console.log(`${emulator ? "Emulator" : PROJECT_ID}: ${users.length} donors, ${donations.length} donation records, ${deferrals.length} deferrals`);
  console.log(`donorLimits to write: ${p.setLimits.length} (${p.setLimits.filter((l) => l.earliestDate).length} with a date, `
    + `${p.setLimits.filter((l) => l.permanent).length} permanent, ${p.setLimits.filter((l) => l.deactivated).length} deactivated); already there: ${limits.length}`);
  console.log(`bloodNumbers to add: ${p.setNumbers.length}; already there: ${numbers.length}`);
  console.log(`Donors without an IC or passport: ${p.noIdentity}; without a blood number: ${p.noNumber}; deleted accounts with records left: ${p.orphans}`);
  if (p.duplicates.length === 0) console.log("No blood number is held by two accounts.");
  for (const d of p.duplicates) console.log(`DUPLICATE ${d.bloodNo}: kept by account ${d.keptBy}, also on account ${d.alsoOn}`);

  if (!write) return console.log("\nPreview only. Add --write to write it.");
  const stamp = admin.firestore.FieldValue.serverTimestamp();
  const writer = db.bulkWriter();
  for (const { id, earliestDate, permanent, deactivated } of p.setLimits) {
    writer.set(db.collection("donorLimits").doc(id), { earliestDate, permanent, deactivated, updatedAt: stamp, updatedBy: "script" });
  }
  const failed = [];
  for (const { id, userId } of p.setNumbers) {
    // create, not set: a donor may have registered it a moment ago.
    writer.create(db.collection("bloodNumbers").doc(id), { userId, createdAt: stamp }).catch(() => failed.push(id));
  }
  await writer.close();
  console.log(`\nWritten: ${p.setLimits.length} limits, ${p.setNumbers.length - failed.length} blood numbers.`);
  if (failed.length) console.log(`Not written (registered meanwhile): ${failed.join(", ")}`);
}

if (process.argv.includes("--check")) check();
else main().catch((e) => { console.error("Failed:", e.message); process.exit(1); });
