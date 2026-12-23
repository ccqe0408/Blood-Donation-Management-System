// Made-up data for the local emulators (see main.dart). Wipes what they hold.
//   node tool/emulator/seed.mjs           start over
//   node tool/emulator/seed.mjs answer    as the blood bank, answer the report
//                                         on donation r1 (a corrected volume)
// Sign in as donor@example.com, off@example.com (deactivated) or
// half@example.com (registration never finished) or recent@example.com (gave
// blood yesterday for an appeal), password below.
import { createRequire } from 'node:module';

const PROJECT = 'demo-bd-user';
const PASSWORD = 'local-test-only1';
process.env.FIRESTORE_EMULATOR_HOST = '127.0.0.1:8181';
process.env.FIREBASE_AUTH_EMULATOR_HOST = '127.0.0.1:9198';
const require = createRequire(new URL('../../../firebase/functions/package.json', import.meta.url));
const admin = require('firebase-admin');
admin.initializeApp({ projectId: PROJECT });
const db = admin.firestore();
const { Timestamp, GeoPoint } = admin.firestore;

const day = 86400000, hour = 3600000, now = Date.now();
const at = (ms) => Timestamp.fromMillis(now + ms);

if (process.argv[2] === 'answer') {
  const ref = db.doc('donationReports/r1');
  const log = (await ref.get()).data().log;
  await ref.update({
    status: 'resolved', outcome: 'corrected', reply: 'The bag label shows 450 ml.', resolvedAt: at(0), handledBy: 'admin1', handledAt: at(0),
    log: [...log, { kind: 'resolved', outcome: 'corrected', text: 'The bag label shows 450 ml.', at: at(0) }],
  });
  console.log('Answered.');
  process.exit(0);
}

await fetch(`http://127.0.0.1:8181/emulator/v1/projects/${PROJECT}/databases/(default)/documents`, { method: 'DELETE' });
await fetch(`http://127.0.0.1:9198/emulator/v1/projects/${PROJECT}/accounts`, { method: 'DELETE', headers: { Authorization: 'Bearer owner' } });
const set = (path, data) => db.doc(path).set(data);

const donor = async (uid, email, fullName, ic, extra = {}) => {
  await admin.auth().createUser({ uid, email, password: PASSWORD, emailVerified: true });
  if (!fullName) return;
  const bloodNo = `BD-${ic.slice(-6)}`;
  await set(`users/${uid}`, {
    fullName, idType: 'ic', icPassport: ic, passportCountry: null, bloodNo, bloodType: 'O+', bloodTypeConfirmed: true, weightKg: 60,
    dateOfBirth: Timestamp.fromDate(new Date('1990-01-01')), addressLine1: 'Jalan 1', addressLine2: '', postcode: '50000', city: 'Kuala Lumpur',
    state: 'Kuala Lumpur', mobile: '+60123456789', race: '', profileCompleted: true, language: 'en', location: new GeoPoint(3.139, 101.687),
    privacyConsentVersion: '2026-12-20', createdAt: at(-400 * day), accountStatus: 'active', ...extra,
  });
  await set(`identities/ic_${ic}`, { userId: uid, createdAt: at(-400 * day) });
  await set(`bloodNumbers/${bloodNo}`, { userId: uid, createdAt: at(-400 * day) });
};
await donor('u1', 'donor@example.com', 'Nurul Aina', '900101015555');
await donor('u2', 'off@example.com', 'Tan Wei Jie', '910101015557', { accountStatus: 'deactivated', deactivationReason: 'Two accounts for one person' });
await set('donorLimits/ic_910101015557', { earliestDate: null, permanent: false, deactivated: true, updatedAt: at(0), updatedBy: 'admin1' });
await donor('u3', 'half@example.com');
await donor('u4', 'recent@example.com', 'Siti Mariam', '920202025556');

const event = (id, name, start, extra = {}) => set(`events/${id}`, {
  name, organizer: 'Pusat Darah Negara', description: 'Bring your IC.', location: new GeoPoint(3.16, 101.71), locationName: 'Community Hall',
  address: 'Jalan Ampang, Kuala Lumpur', state: 'Kuala Lumpur', startTime: at(start), endTime: at(start + 6 * hour), maxCapacity: 50,
  currentBookings: 0, status: 'upcoming', createdBy: 'admin1', createdAt: at(-10 * day), ...extra,
});
await event('e1', 'Community Donation Day', 5 * day);
await event('e2', 'Campus Donation Day', 20 * day);
await event('e3', 'Called Off Donation Day', 8 * day, { status: 'cancelled' });
await set('bookings/u1_e3', { userId: 'u1', eventId: 'e3', status: 'booked', bookedAt: at(-2 * day) });

const appeal = (id, bloodType, extra = {}) => set(`emergencyAppeals/${id}`, {
  bloodType, compatibleBloodTypes: bloodType === 'A-' ? ['A-', 'O-'] : ['O+', 'O-'], hospital: 'Hospital Kuala Lumpur', hospitalAddress: 'Jalan Pahang',
  hospitalLocation: new GeoPoint(3.171, 101.702), unitsNeeded: 6, unitsCollected: 2, pledgeCount: 0, urgency: 'critical', appealType: 'emergency',
  status: 'active', expiredAt: at(12 * day), createdAt: at(-day), createdBy: 'admin1', ...extra,
});
await appeal('a1', 'O+', { bankPhone: '03-2615 5555', hoursEn: 'Mon to Fri, 8 am to 5 pm', hoursMs: 'Isnin hingga Jumaat, 8 pagi hingga 5 petang' });
await appeal('a2', 'A-', { appealType: 'low_inventory', urgency: 'normal', createdAt: at(-2 * day) });

await set('donationRecords/r1', {
  userId: 'u1', donorName: 'Nurul Aina', eventId: 'e0', bloodType: 'O+', volumeMl: 350, donationType: 'whole_blood', donationDate: at(-200 * day),
  nextEligibleDate: at(-110 * day), location: 'Petaling Jaya', eventName: 'PJ Donation Day', notes: 'for staff', recordedBy: 'admin1',
  createdAt: at(-200 * day), status: 'active',
});
await set('donationRecords/r1/history/h1', { action: 'created', at: at(-200 * day), by: 'admin1' });
await set('donationRecords/r2', {
  userId: 'u4', donorName: 'Siti Mariam', eventId: '', appealId: 'a1', bloodType: 'O+', volumeMl: 450, donationType: 'whole_blood',
  donationDate: at(-day), nextEligibleDate: at(89 * day), location: 'Jalan Pahang', eventName: 'Hospital Kuala Lumpur', notes: '',
  weightKg: 58, haemoglobin: 13.2, bpSystolic: 128, bpDiastolic: 82, bagNo: 'K260000123', recordedBy: 'admin1', createdAt: at(-day), status: 'active',
});
await set('donorLimits/ic_920202025556', { earliestDate: at(89 * day), permanent: false, deactivated: false, updatedAt: at(0), updatedBy: 'admin1' });
await set('deferrals/x1', {
  userId: 'u4', reason: 'low_haemoglobin', notes: 'staff only', deferredUntil: at(-60 * day), createdAt: at(-90 * day), recordedBy: 'admin1', status: 'active',
});
await set('settings/contact', { phone: '03-2613 2688', email: 'bloodbank@example.com', hoursEn: 'Mon-Fri 8 am-5 pm', hoursMs: 'Isnin-Jumaat 8 pagi-5 petang' });

const notice = async (id, title, body, type, ms, extra = {}) => {
  await set(`notifications/${id}`, { title, body, titleMs: title, bodyMs: body, type, priority: 'normal', createdAt: at(ms), ...extra });
  await set(`users/u1/notifications/${id}`, { read: false, receivedAt: at(ms) });
};
await notice('n1', 'O+ needed at Hospital Selayang', 'Your blood type can help.', 'emergency', -3 * hour,
  { relatedId: 'a1', withdrawn: true, withdrawReason: 'Wrong hospital', correctionId: 'n2' });
await notice('n2', 'Correction: O+ needed', 'The hospital is Hospital Kuala Lumpur.', 'correction', -2 * hour, { correctionOf: 'n1' });
console.log('Seeded.');
process.exit(0);
