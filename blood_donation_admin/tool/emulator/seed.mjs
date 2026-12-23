// Made-up data for the local emulators (see main.dart). Wipes what they hold.
const PROJECT = 'demo-bd-admin';
const DB = `http://127.0.0.1:8180/v1/projects/${PROJECT}/databases/(default)/documents`;
const AUTH = 'http://127.0.0.1:9199';
const PASSWORD = 'local-test-only';
const owner = { 'Content-Type': 'application/json', Authorization: 'Bearer owner' };

const val = (v) => v === null ? { nullValue: null }
  : typeof v === 'boolean' ? { booleanValue: v }
  : typeof v === 'number' ? (Number.isInteger(v) ? { integerValue: String(v) } : { doubleValue: v })
  : v instanceof Date ? { timestampValue: v.toISOString() }
  : Array.isArray(v) ? { arrayValue: { values: v.map(val) } }
  : typeof v === 'object' ? { mapValue: { fields: fields(v) } }
  : { stringValue: v };
const fields = (o) => Object.fromEntries(Object.entries(o).map(([k, v]) => [k, val(v)]));
async function call(url, method, body) {
  const r = await fetch(url, { method, headers: owner, body: body && JSON.stringify(body) });
  if (!r.ok) throw new Error(`${method} ${url}: ${r.status} ${await r.text()}`);
  return r.json();
}
const put = (path, data) => call(`${DB}/${path}`, 'PATCH', { fields: fields(data) });

const day = 86400000, hour = 3600000, now = Date.now();
const at = (ms) => new Date(now + ms);
const today = new Date(); today.setHours(0, 0, 0, 0);
const todayAt = (h) => new Date(today.getTime() + h * hour);

await fetch(`http://127.0.0.1:8180/emulator/v1/projects/${PROJECT}/databases/(default)/documents`, { method: 'DELETE' });
await fetch(`${AUTH}/emulator/v1/projects/${PROJECT}/accounts`, { method: 'DELETE', headers: owner });

const admins = { admin1: ['Siti Aminah', 'admin'], staff1: ['Ahmad Faiz', 'staff'], super1: ['Lim Mei Ling', 'super_admin'] };
for (const [id, [fullName, role]] of Object.entries(admins)) {
  const email = `${id}@example.com`;
  await call(`${AUTH}/identitytoolkit.googleapis.com/v1/projects/${PROJECT}/accounts`, 'POST', { localId: id, email, password: PASSWORD, emailVerified: true });
  await put(`admins/${id}`, { fullName, email, role, active: true, createdAt: at(-90 * day) });
}

const donor = (id, fullName, ic, bloodNo, bloodType, extra = {}) => put(`users/${id}`, {
  fullName, idType: 'ic', icPassport: ic, bloodNo, bloodType, mobile: '0123456789', contactAddress: 'Jalan 1', postcode: '50000', race: 'Other',
  dateOfBirth: new Date(Date.UTC(1900 + Number(ic.slice(0, 2)), 0, 1)), createdAt: at(-60 * day), accountStatus: 'active', weightKg: 60, ...extra,
});
await donor('d1', 'Nurul Aina', '950312105678', 'BD-A00001', 'O+', { bloodTypeConfirmed: true, weightKg: 58 });
await donor('d2', 'Tan Wei Jie', '900101145677', 'BD-A00002', 'O-');
await donor('d3', 'Kumar Raj', '880505085555', 'BD-A00003', 'A+');
await donor('d4', 'Switched Off', '850101015551', 'BD-A00004', 'B+', { accountStatus: 'deactivated', deactivationReason: 'Two accounts for one person' });
await donor('d5', 'Goh Li Na', '920202025552', 'BD-A00005', 'O-');
await donor('d6', 'Farah Idris', '930303035554', 'BD-A00006', '');

const event = (id, name, startTime, endTime, extra = {}) => put(`events/${id}`, {
  name, organizer: 'Pusat Darah Negara', description: '', locationName: 'Community Hall', address: 'Jalan Ampang, Kuala Lumpur', state: 'Kuala Lumpur',
  location: null, startTime, endTime, status: 'upcoming', maxCapacity: 50, currentBookings: 0, createdBy: 'admin1', createdAt: at(-10 * day), ...extra,
});
await event('today1', 'Mega Blood Drive', todayAt(0), todayAt(23.9), { currentBookings: 2 });
await event('today2', 'Campus Drive', todayAt(0), todayAt(23.5), { createdAt: at(-9 * day), state: 'Selangor', locationName: 'University Hall' });
await event('past1', 'Yesterday Drive', todayAt(-15), todayAt(-8), { createdAt: at(-9.2 * day) });
await event('off', 'Called Off Drive', at(12 * day), at(12 * day + hour), { createdAt: at(-7 * day), status: 'cancelled' });
await event('future', 'New Year Drive', at(10 * day), at(10 * day + 6 * hour), { createdAt: at(-8 * day) });
await event('void', 'Entered by mistake', at(5 * day), at(5 * day + hour), { createdAt: at(-9.5 * day), status: 'cancelled', voided: true, voidReason: 'Test' });
await put('bookings/d2_today2', { userId: 'd2', eventId: 'today2', status: 'booked', bookedAt: at(-day) });
for (const u of ['d1', 'd3']) await put(`bookings/${u}_today1`, { userId: u, eventId: 'today1', status: 'booked', bookedAt: at(-day) });

await put('emergencyAppeals/ap1', {
  bloodType: 'O-', compatibleBloodTypes: ['O-'], hospital: 'Hospital Kuala Lumpur', hospitalAddress: 'Jalan Pahang', unitsNeeded: 2, unitsCollected: 1,
  urgency: 'critical', type: 'emergency', status: 'active', expiredAt: at(5 * day), createdAt: at(-day), createdBy: 'admin1', pledgeCount: 2,
});
await put('emergencyAppeals/ap2', {
  bloodType: 'A+', compatibleBloodTypes: ['A+', 'O+'], hospital: 'Hospital Ampang', hospitalAddress: 'Ampang', unitsNeeded: 10, unitsCollected: 0,
  urgency: 'high', type: 'low_inventory', status: 'active', expiredAt: at(2 * day), createdAt: at(-2 * day), createdBy: 'admin1', pledgeCount: 0,
});
await put('emergencyAppeals/ap3', {
  bloodType: 'O+', compatibleBloodTypes: ['O+', 'O-'], hospital: 'HOSPITAL  Kuala Lumpur', hospitalAddress: 'Jalan Pahang', unitsNeeded: 5, unitsCollected: 0,
  urgency: 'normal', type: 'low_inventory', status: 'active', expiredAt: at(6 * day), createdAt: at(-3 * day), createdBy: 'admin1', pledgeCount: 0,
});
await put('emergencyAppeals/ap4', {
  bloodType: 'B+', compatibleBloodTypes: ['B+'], hospital: 'Hospital Ampang', hospitalAddress: 'Ampang', unitsNeeded: 1, unitsCollected: 1,
  urgency: 'high', type: 'emergency', status: 'active', expiredAt: at(2 * day), createdAt: at(-4 * day), createdBy: 'admin1', pledgeCount: 0,
});
await put('deferrals/other', {
  userId: 'd5', reason: 'unwell', notes: null, deferredUntil: at(3 * day), eventId: 'today1', recordedBy: 'super1', createdAt: at(-hour), status: 'active',
});
for (const [u, fullName] of [['d2', 'Tan Wei Jie'], ['d5', 'Goh Li Na']]) {
  await put(`emergencyAppeals/ap1/pledges/${u}`, { userId: u, fullName, bloodType: 'O-', plannedDate: at(day), pledgedAt: at(-hour) });
}

for (let i = 0; i < 40; i++) {
  await put(`donationRecords/old${i}`, {
    userId: i % 2 ? 'd1' : 'd3', eventId: 'past', eventName: `Drive ${i + 1}`, location: 'Hall', bloodType: i % 2 ? 'O+' : 'A+', volumeMl: 450,
    donationType: 'whole_blood', donationDate: at(-(200 + i * 100) * day), nextEligibleDate: at(-(110 + i * 100) * day),
    recordedBy: i % 2 ? 'staff1' : 'admin1', createdAt: at(-(200 + i * 100) * day), status: 'active', notes: null,
  });
}
await put('donationReports/old1', {
  userId: 'd1', recordId: 'old1', message: 'The volume should be 350 ml.', status: 'submitted', submittedAt: at(-day), dueAt: at(2 * day),
  log: [{ kind: 'submitted', text: 'The volume should be 350 ml.', at: at(-day) }],
});
console.log(`Ready. Sign in as ${Object.keys(admins).map((a) => `${a}@example.com`).join(', ')}; the password is PASSWORD in this file.`);
