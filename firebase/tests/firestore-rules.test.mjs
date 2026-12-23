// Checks firestore.rules against the local Firestore emulator only - it never
// touches the real project. Run from the firebase/ folder:
//   1. firebase emulators:start --only firestore --project demo-bd
//      (needs Java; Android Studio's bundled runtime works: add
//       "C:\Program Files\Android\Android Studio\jbr\bin" to PATH)
//   2. node tests/firestore-rules.test.mjs
const PROJECT = 'demo-bd';
const BASE = `http://127.0.0.1:8080/v1/projects/${PROJECT}/databases/(default)/documents`;
const DOC = (p) => `projects/${PROJECT}/databases/(default)/documents/${p}`;

const b64 = (o) => Buffer.from(JSON.stringify(o)).toString('base64url');
// The email each test user is signed in with (none unless set).
const EMAILS = {};
const token = (uid) => {
  const now = Math.floor(Date.now() / 1000);
  return `${b64({ alg: 'none', typ: 'JWT' })}.${b64({
    sub: uid, user_id: uid, aud: PROJECT, iss: `https://securetoken.google.com/${PROJECT}`,
    iat: now, exp: now + 3600, auth_time: now, firebase: { sign_in_provider: 'password', identities: {} },
    ...(EMAILS[uid] ? { email: EMAILS[uid], email_verified: true } : {}),
  })}.`;
};
const headers = (uid) => ({ 'Content-Type': 'application/json', Authorization: `Bearer ${uid === 'owner' ? 'owner' : token(uid)}` });

const val = (v) => {
  if (v === null) return { nullValue: null };
  if (typeof v === 'boolean') return { booleanValue: v };
  if (Number.isInteger(v)) return { integerValue: String(v) };
  if (typeof v === 'number') return { doubleValue: v };
  if (v instanceof Date) return { timestampValue: v.toISOString() };
  if (Array.isArray(v)) return { arrayValue: { values: v.map(val) } };
  if (typeof v === 'object') return { mapValue: { fields: fields(v) } };
  return { stringValue: String(v) };
};
const fields = (o) => Object.fromEntries(Object.entries(o).map(([k, v]) => [k, val(v)]));
const set = (path, data) => ({ update: { name: DOC(path), fields: fields(data) } });
const patch = (path, data) => ({ update: { name: DOC(path), fields: fields(data) }, updateMask: { fieldPaths: Object.keys(data) } });

async function commit(uid, writes) {
  const r = await fetch(`${BASE}:commit`, { method: 'POST', headers: headers(uid), body: JSON.stringify({ writes }) });
  return r.ok;
}
async function read(uid, path) {
  const r = await fetch(`${BASE}/${path}`, { headers: headers(uid) });
  return r.ok;
}

let failures = 0;
async function expectThat(name, promise, allowed) {
  const ok = await promise;
  const pass = ok === allowed;
  if (!pass) failures++;
  console.log(`${pass ? 'PASS' : 'FAIL'}  ${allowed ? 'allows' : 'denies'}  ${name}`);
}

const soon = new Date(Date.now() + 86400000);
const later = new Date(Date.now() + 90000000);
const appeal = (extra) => ({ bloodType: 'O-', compatibleBloodTypes: ['O-'], hospital: 'HKL', unitsNeeded: 5, unitsCollected: 0, urgency: 'critical', status: 'active', expiredAt: later, createdBy: 'admin1', ...extra });
const event = (extra) => ({ name: 'Drive', organizer: 'Hosp', startTime: soon, endTime: later, status: 'upcoming', createdBy: 'admin1', ...extra });
const stamped = (write, field) => ({ ...write, updateTransforms: [{ fieldPath: field, setToServerValue: 'REQUEST_TIME' }] });
// A change together with its activity-log entry, as the console saves it.
let logN = 0;
const logged = (uid, path, write, entry = {}) => {
  const id = `lg${++logN}`;
  const w = { ...write, update: { ...write.update, fields: { ...write.update.fields, logId: val(id) } } };
  if (write.updateMask) w.updateMask = { fieldPaths: [...write.updateMask.fieldPaths, 'logId'] };
  return [w, stamped(set(`auditLog/${id}`, { actorId: uid, action: 'test', targetType: 'test', targetId: path.split('/').pop(), ...entry }), 'at')];
};

// Fresh data each run.
await fetch(`http://127.0.0.1:8080/emulator/v1/projects/${PROJECT}/databases/(default)/documents`, { method: 'DELETE' });
const seeded = await commit('owner', [
  set('admins/admin1', { role: 'admin', active: true, email: 'a@x.com', fullName: 'Aminah' }),
  set('admins/super1', { role: 'super_admin', active: true, email: 's@x.com' }),
  set('admins/gone1', { role: 'admin', active: false, email: 'g@x.com' }),
  set('admins/staff1', { role: 'staff', active: true, email: 'st@x.com' }),
  set('events/full1', event({ currentBookings: 0, maxCapacity: 1 })),
  set('events/open1', event({ currentBookings: 0, maxCapacity: null })),
  set('emergencyAppeals/open1', appeal()),
  set('emergencyAppeals/closed1', appeal({ status: 'closed' })),
  set('emergencyAppeals/past1', appeal({ expiredAt: new Date(Date.now() - 3600000) })),
  set('emergencyAppeals/met1', appeal({ unitsNeeded: 2, unitsCollected: 2 })),
  set('notifications/n1', { title: 'Your donation', type: 'donation_recorded' }),
  set('users/donorA/notifications/n1', { read: false }),
  set('users/donorA', { fullName: 'A', idType: 'ic', icPassport: '900101011111' }),
  set('users/donorB', { fullName: 'B', idType: 'ic', icPassport: '900101012222' }),
  set('users/donorC', { fullName: 'C', idType: 'ic', icPassport: '900101013333' }),
]);

console.log('seeded:', seeded);
console.log('-- bookings and event counts');
await expectThat('a donor booking a place and adding one to the count', commit('donorA', [
  set('bookings/donorA_full1', { userId: 'donorA', eventId: 'full1', status: 'booked' }),
  patch('events/full1', { currentBookings: 1 }),
]), true);
await expectThat('a second donor booking an event that is now full', commit('donorB', [
  set('bookings/donorB_full1', { userId: 'donorB', eventId: 'full1', status: 'booked' }),
  patch('events/full1', { currentBookings: 2 }),
]), false);
await expectThat('a donor raising the count without booking', commit('donorB', [patch('events/open1', { currentBookings: 5 })]), false);
await expectThat('a donor adding one to the count without booking', commit('donorB', [patch('events/open1', { currentBookings: 1 })]), false);
await expectThat('a donor cancelling and taking one off the count', commit('donorA', [
  patch('bookings/donorA_full1', { status: 'cancelled' }),
  patch('events/full1', { currentBookings: 0 }),
]), true);
await expectThat('a donor taking one off again for an already-cancelled booking', commit('donorA', [
  patch('bookings/donorA_full1', { status: 'cancelled' }),
  patch('events/open1', { currentBookings: 0 }),
]), false);
await expectThat('a donor re-booking after cancelling', commit('donorA', [
  set('bookings/donorA_full1', { userId: 'donorA', eventId: 'full1', status: 'booked' }),
  patch('events/full1', { currentBookings: 1 }),
]), true);
await expectThat('a donor renaming an event', commit('donorA', [patch('events/open1', { name: 'Mine now' })]), false);
await expectThat('a donor creating a booking under someone else\'s id', commit('donorB', [
  set('bookings/donorC_open1', { userId: 'donorB', eventId: 'open1', status: 'booked' }),
]), false);
await expectThat('a donor reading their own booking', read('donorA', 'bookings/donorA_full1'), true);
await expectThat('a donor reading another donor\'s booking', read('donorB', 'bookings/donorA_full1'), false);
await expectThat('an admin reading any booking', read('admin1', 'bookings/donorA_full1'), true);
await expectThat('a donor booking without adding one to the count', commit('donorB', [
  set('bookings/donorB_open1', { userId: 'donorB', eventId: 'open1', status: 'booked' }),
]), false);
await expectThat('a donor booking themselves in as already attended', commit('donorB', [
  set('bookings/donorB_open1', { userId: 'donorB', eventId: 'open1', status: 'booked', attendedAt: soon }),
  patch('events/open1', { currentBookings: 1 }),
]), false);
await expectThat('a donor marking their own booking attended', commit('donorA', [
  patch('bookings/donorA_full1', { attendedAt: soon }),
]), false);
await expectThat('a donor cancelling without taking one off the count', commit('donorA', [
  patch('bookings/donorA_full1', { status: 'cancelled' }),
]), false);
await expectThat('an admin marking a booking attended', commit('admin1', [
  patch('bookings/donorA_full1', { attendedAt: soon }),
]), true);
await expectThat('a donor cancelling a booking already attended', commit('donorA', [
  patch('bookings/donorA_full1', { status: 'cancelled' }),
  patch('events/full1', { currentBookings: 0 }),
]), false);

console.log('-- one account per IC or passport');
const donor = (extra) => ({ fullName: 'Ali', idType: 'ic', icPassport: '990101145678', bloodNo: 'BD-1A2B3C', createdAt: soon, ...extra });
await expectThat('a donor registering with a new IC and its register entry', commit('donorD', [
  set('users/donorD', donor()),
  set('identities/ic_990101145678', { userId: 'donorD', createdAt: soon }),
]), true);
await expectThat('a second account registering the same IC', commit('donorE', [
  set('users/donorE', donor()),
  set('identities/ic_990101145678', { userId: 'donorE', createdAt: soon }),
]), false);
await expectThat('an account registering without a register entry', commit('donorE', [
  set('users/donorE', donor({ icPassport: '880202105555' })),
]), false);
await expectThat('a register entry under an IC the account does not hold', commit('donorE', [
  set('users/donorE', donor({ icPassport: '880202105555' })),
  set('identities/ic_770303106666', { userId: 'donorE', createdAt: soon }),
]), false);
await expectThat('a donor registering with their blood type already marked confirmed', commit('donorH', [
  set('users/donorH', donor({ icPassport: '550505108888', bloodType: 'O-', bloodTypeConfirmed: true })),
  set('identities/ic_550505108888', { userId: 'donorH', createdAt: soon }),
]), false);
await expectThat('a donor registering with a blood bank confirmer filled in', commit('donorH', [
  set('users/donorH', donor({ icPassport: '550505108888', bloodTypeConfirmedBy: 'admin1' })),
  set('identities/ic_550505108888', { userId: 'donorH', createdAt: soon }),
]), false);
await expectThat('a passport donor registering with country and upper-cased number', commit('donorF', [
  set('users/donorF', donor({ idType: 'passport', passportCountry: 'Japan', icPassport: 'tk1234567' })),
  set('identities/passport_Japan_TK1234567', { userId: 'donorF', createdAt: soon }),
]), true);
await expectThat('a donor changing their IC after registering', commit('donorD', [
  patch('users/donorD', { icPassport: '770303106666' }),
]), false);
await expectThat('a donor changing their blood number', commit('donorD', [
  patch('users/donorD', { bloodNo: 'BD-AAAAAA' }),
]), false);
await expectThat('a donor removing their blood number', commit('donorD', [
  { update: { name: DOC('users/donorD'), fields: {} }, updateMask: { fieldPaths: ['bloodNo'] } },
]), false);
await expectThat('a donor saving their profile with the blood number unchanged', commit('donorD', [
  patch('users/donorD', { bloodNo: 'BD-1A2B3C', fullName: 'Ali' }),
]), true);
await expectThat('a donor registering with a blood number the app would not make', commit('donorE', [
  set('users/donorE', donor({ icPassport: '880202105555', bloodNo: 'bd-1a2b3c' })),
  set('identities/ic_880202105555', { userId: 'donorE', createdAt: soon }),
]), false);
await expectThat('a donor updating their own profile', commit('donorD', [
  patch('users/donorD', { fullName: 'Ali bin Abu' }),
]), true);
await expectThat('a donor changing their blood type before the lab has confirmed it', commit('donorD', [
  patch('users/donorD', { bloodType: 'A+' }),
]), true);
await expectThat('a donor marking their own blood type confirmed', commit('donorD', [
  patch('users/donorD', { bloodTypeConfirmed: true }),
]), false);
await expectThat('an admin confirming a donor\x27s blood type from the lab result', commit('admin1', [
  patch('users/donorD', { bloodType: 'B+', bloodTypeConfirmed: true, bloodTypeConfirmedBy: 'admin1', bloodTypeConfirmedAt: soon }),
]), true);
await expectThat('an admin changing other profile details', commit('admin1', [
  patch('users/donorD', { fullName: 'Someone else', bloodTypeConfirmedBy: 'admin1' }),
]), false);
await expectThat('a donor changing a confirmed blood type', commit('donorD', [
  patch('users/donorD', { bloodType: 'O+' }),
]), false);
await expectThat('a donor saving their profile with the confirmed blood type unchanged', commit('donorD', [
  patch('users/donorD', { bloodType: 'B+', fullName: 'Ali bin Abu' }),
]), true);
await expectThat('a donor reading their own register entry', read('donorD', 'identities/ic_990101145678'), true);
await expectThat("a donor reading someone else's register entry", read('donorF', 'identities/ic_990101145678'), false);
await expectThat('an existing account adding its missing register entry', commit('owner', [
  set('users/donorG', donor({ icPassport: '660404107777' })),
]).then(() => commit('donorG', [set('identities/ic_660404107777', { userId: 'donorG', createdAt: soon })])), true);
await expectThat("a donor deleting someone else's register entry", commit('donorF', [{ delete: DOC('identities/ic_990101145678') }]), false);
await expectThat('a donor releasing their own register entry', commit('donorD', [{ delete: DOC('identities/ic_990101145678') }]), true);

console.log('-- emergency appeals');
await expectThat('a donor reading an appeal', read('donorB', 'emergencyAppeals/open1'), true);
await expectThat('a donor raising an appeal', commit('donorB', [set('emergencyAppeals/new1', appeal({ createdBy: 'donorB' }))]), false);
await expectThat('a donor changing an appeal', commit('donorB', [patch('emergencyAppeals/open1', { unitsCollected: 5 })]), false);
await expectThat('an admin raising an appeal without its log entry', commit('admin1', [set('emergencyAppeals/new2', appeal())]), false);
await expectThat('an admin raising an appeal', commit('admin1', logged('admin1', 'emergencyAppeals/new2', set('emergencyAppeals/new2', appeal()))), true);
await expectThat('an admin closing an appeal without its log entry', commit('admin1', [patch('emergencyAppeals/new2', { status: 'closed', closedBy: 'admin1' })]), false);
await expectThat('an admin closing an appeal', commit('admin1', logged('admin1', 'emergencyAppeals/new2', patch('emergencyAppeals/new2', { status: 'closed', closedBy: 'admin1' }))), true);
await expectThat('a log entry about another appeal', commit('admin1', logged('admin1', 'emergencyAppeals/open1', patch('emergencyAppeals/new2', { status: 'active' }))), false);
await expectThat('reusing an old log entry', commit('admin1', [patch('emergencyAppeals/new2', { status: 'active', logId: 'lg2' })]), false);
await expectThat('an admin deleting an appeal', commit('admin1', [{ delete: DOC('emergencyAppeals/new2') }]), false);
await expectThat('a deactivated admin raising an appeal', commit('gone1', logged('gone1', 'emergencyAppeals/new3', set('emergencyAppeals/new3', appeal()))), false);

console.log('-- pledges to appeals');
const pledge = (userId, extra) => ({ userId, fullName: 'B', bloodType: 'O-', plannedDate: soon, ...extra });
const bump = (id, n) => patch(`emergencyAppeals/${id}`, { pledgeCount: n });
await expectThat('a donor pledging without counting it', commit('donorB', [set('emergencyAppeals/open1/pledges/donorB', pledge('donorB'))]), false);
await expectThat('a donor pledging after the deadline', commit('donorB', [set('emergencyAppeals/open1/pledges/donorB', pledge('donorB', { plannedDate: new Date(later.getTime() + 86400000) })), bump('open1', 1)]), false);
await expectThat('a donor pledging for a day already past', commit('donorB', [set('emergencyAppeals/open1/pledges/donorB', pledge('donorB', { plannedDate: new Date(Date.now() - 3 * 86400000) })), bump('open1', 1)]), false);
await expectThat('a donor raising the count by two', commit('donorB', [set('emergencyAppeals/open1/pledges/donorB', pledge('donorB')), bump('open1', 2)]), false);
await expectThat('a donor raising the count without pledging', commit('donorC', [bump('open1', 1)]), false);
await expectThat('a donor changing anything else on the appeal', commit('donorB', [set('emergencyAppeals/open1/pledges/donorB', pledge('donorB')), patch('emergencyAppeals/open1', { pledgeCount: 1, unitsCollected: 5 })]), false);
await expectThat('a donor pledging to an open appeal', commit('donorB', [set('emergencyAppeals/open1/pledges/donorB', pledge('donorB')), bump('open1', 1)]), true);
await expectThat('a donor pledging without a planned day', commit('donorC', [
  set('emergencyAppeals/open1/pledges/donorC', pledge('donorC', { plannedDate: 'tomorrow' })),
]), false);
await expectThat('a donor pledging in someone else\x27s name', commit('donorB', [set('emergencyAppeals/open1/pledges/donorC', pledge('donorC'))]), false);
await expectThat('a donor pledging to a closed appeal', commit('donorB', [set('emergencyAppeals/closed1/pledges/donorB', pledge('donorB'))]), false);
await expectThat('a donor pledging to an appeal past its deadline', commit('donorB', [set('emergencyAppeals/past1/pledges/donorB', pledge('donorB'))]), false);
await expectThat('a donor pledging to an appeal that has all its units', commit('donorB', [set('emergencyAppeals/met1/pledges/donorB', pledge('donorB'))]), false);
await expectThat('a donor reading their own pledge', read('donorB', 'emergencyAppeals/open1/pledges/donorB'), true);
await expectThat('another donor reading someone\x27s pledge', read('donorC', 'emergencyAppeals/open1/pledges/donorB'), false);
await expectThat('an admin reading a pledge', read('admin1', 'emergencyAppeals/open1/pledges/donorB'), true);
await expectThat('a donor moving their pledge to another day', commit('donorB', [patch('emergencyAppeals/open1/pledges/donorB', { plannedDate: new Date(soon.getTime() + 3600000) })]), true);
await expectThat('a donor moving their pledge past the deadline', commit('donorB', [patch('emergencyAppeals/open1/pledges/donorB', { plannedDate: new Date(later.getTime() + 86400000) })]), false);
await expectThat('a donor changing anything else on their pledge', commit('donorB', [patch('emergencyAppeals/open1/pledges/donorB', { bloodType: 'A+' })]), false);
await expectThat('a donor moving someone else\'s pledge', commit('donorC', [patch('emergencyAppeals/open1/pledges/donorB', { plannedDate: soon })]), false);
await expectThat('a donor withdrawing without lowering the count', commit('donorB', [{ delete: DOC('emergencyAppeals/open1/pledges/donorB') }]), false);
await expectThat('a donor withdrawing their own pledge', commit('donorB', [{ delete: DOC('emergencyAppeals/open1/pledges/donorB') }, bump('open1', 0)]), true);
await expectThat('old patient requests are no longer readable', read('admin1', 'emergencyRequests/any1'), false);

console.log('-- deferrals');
const deferral = (extra) => ({ userId: 'donorA', reason: 'low_haemoglobin', deferredUntil: later, eventId: 'open1', recordedBy: 'admin1', status: 'active', createdAt: soon, ...extra });
await expectThat('an admin deferring a donor until a date', commit('admin1', [set('deferrals/d1', deferral())]), true);
await expectThat('an admin deferring a donor for good', commit('admin1', [set('deferrals/d2', deferral({ deferredUntil: null }))]), true);
await expectThat('an admin recording a deferral in another admin\x27s name', commit('admin1', [set('deferrals/d3', deferral({ recordedBy: 'super1' }))]), false);
await expectThat('a donor clearing their own deferral by writing one', commit('donorA', [set('deferrals/d4', deferral({ recordedBy: 'donorA' }))]), false);
await expectThat('a donor reading their own deferral', read('donorA', 'deferrals/d1'), true);
await expectThat('another donor reading someone\x27s deferral', read('donorB', 'deferrals/d1'), false);
await expectThat('a donor cancelling their own deferral', commit('donorA', [patch('deferrals/d1', { status: 'cancelled' })]), false);
await expectThat('an admin moving a deferral\x27s date instead of cancelling it', commit('admin1', [patch('deferrals/d1', { deferredUntil: soon })]), false);
await expectThat('staff cancelling a deferral someone else recorded', commit('staff1', [patch('deferrals/d1', { status: 'cancelled', cancelledBy: 'staff1', cancelledAt: soon })]), false);
await expectThat('staff recording a deferral', commit('staff1', [set('deferrals/d5', deferral({ recordedBy: 'staff1' })), set('deferrals/d6', deferral({ recordedBy: 'staff1' }))]), true);
await expectThat('an admin cancelling a deferral staff recorded', commit('admin1', [patch('deferrals/d5', { status: 'cancelled', cancelledBy: 'admin1', cancelledAt: soon })]), false);
await expectThat('staff cancelling a deferral they recorded', commit('staff1', [patch('deferrals/d5', { status: 'cancelled', cancelledBy: 'staff1', cancelledAt: soon })]), true);
await expectThat('a super admin changing more than the cancellation', commit('super1', [patch('deferrals/d6', { status: 'cancelled', recordedBy: 'super1' })]), false);
await expectThat('a super admin cancelling a deferral staff recorded', commit('super1', [patch('deferrals/d6', { status: 'cancelled', cancelledBy: 'super1', cancelledAt: soon })]), true);
await expectThat('an admin cancelling a deferral they entered by mistake', commit('admin1', [patch('deferrals/d1', { status: 'cancelled', cancelledBy: 'admin1', cancelledAt: soon })]), true);
await expectThat('an admin deleting a deferral', commit('admin1', [{ delete: DOC('deferrals/d2') }]), false);

console.log('-- donation record history');
const record = (extra) => ({ userId: 'donorA', eventId: 'open1', bloodType: 'O+', volumeMl: 450, donationDate: soon, recordedBy: 'admin1', status: 'active', ...extra });
const entry = (extra) => ({ action: 'edited', by: 'admin1', at: soon, reason: 'Wrong volume entered', ...extra });
await expectThat('an admin recording a donation with its first history entry', commit('admin1', [set('donationRecords/r1', record()), set('donationRecords/r1/history/h1', entry({ action: 'created', reason: null }))]), true);
await expectThat('an admin adding an edit with a reason', commit('admin1', [patch('donationRecords/r1', { volumeMl: 350 }), set('donationRecords/r1/history/h2', entry())]), true);
await expectThat('an admin adding an edit without a reason', commit('admin1', [set('donationRecords/r1/history/h3', entry({ reason: '' }))]), false);
await expectThat('an admin writing history in another admin\x27s name', commit('admin1', [set('donationRecords/r1/history/h4', entry({ by: 'super1' }))]), false);
await expectThat('an admin rewriting a history entry', commit('admin1', [patch('donationRecords/r1/history/h2', { reason: 'Something else' })]), false);
await expectThat('an admin deleting a history entry', commit('admin1', [{ delete: DOC('donationRecords/r1/history/h2') }]), false);
await expectThat('a donor reading the history of their own record', read('donorA', 'donationRecords/r1/history/h2'), true);
await expectThat('a donor reading the history of someone else\x27s record', read('donorB', 'donationRecords/r1/history/h2'), false);
await expectThat('an admin cancelling a record with a reason', commit('admin1', [patch('donationRecords/r1', { status: 'cancelled', cancelReason: 'Wrong donor' }), set('donationRecords/r1/history/h5', entry({ action: 'cancelled', reason: 'Wrong donor' }))]), true);
await expectThat('an admin editing a cancelled record', commit('admin1', [patch('donationRecords/r1', { status: 'active' })]), false);

console.log('-- check-ins');
const checkIn = (extra) => ({ eventId: 'open1', userId: 'donorA', checkedInBy: 'admin1', checkedInAt: soon, booked: true, ...extra });
await expectThat('an admin checking a donor in', commit('admin1', [set('checkIns/open1_donorA', checkIn())]), true);
await expectThat('an admin checking a donor in under the wrong id', commit('admin1', [set('checkIns/open1_donorB', checkIn())]), false);
await expectThat('a donor checking themself in', commit('donorB', [set('checkIns/open1_donorB', checkIn({ userId: 'donorB', checkedInBy: 'donorB' }))]), false);
await expectThat('a donor reading the check-in list', read('donorA', 'checkIns/open1_donorA'), false);
await expectThat('an admin undoing a check-in made by mistake', commit('admin1', [{ delete: DOC('checkIns/open1_donorA') }]), true);

console.log('-- notifications');
await expectThat('a donor reading a notification delivered to them', read('donorA', 'notifications/n1'), true);
await expectThat('a donor reading a notification delivered to someone else', read('donorB', 'notifications/n1'), false);
await expectThat("a donor deleting someone else's notifications", commit('donorB', [{ delete: DOC('users/donorA/notifications/n1') }]), false);
await expectThat('a donor deleting their own notifications (closing their account)', commit('donorA', [{ delete: DOC('users/donorA/notifications/n1') }]), true);

console.log('-- admins');
await expectThat('an admin creating an event without its log entry', commit('admin1', [set('events/new1', event({ currentBookings: 0 }))]), false);
await expectThat('an active admin creating an event', commit('admin1', logged('admin1', 'events/new1', set('events/new1', event({ currentBookings: 0 })))), true);
await expectThat('an admin editing an event without its log entry', commit('admin1', [patch('events/new1', { name: 'Quietly renamed' })]), false);
await expectThat('an admin editing an event', commit('admin1', logged('admin1', 'events/new1', patch('events/new1', { name: 'Renamed' }))), true);
await expectThat('an admin deleting an event', commit('admin1', [{ delete: DOC('events/new1') }]), false);
await expectThat('an admin voiding an event without a reason', commit('admin1', logged('admin1', 'events/new1', patch('events/new1', { status: 'cancelled', voided: true, voidReason: '' }))), false);
await expectThat('an admin voiding an event made by mistake', commit('admin1', logged('admin1', 'events/new1', patch('events/new1', { status: 'cancelled', voided: true, voidReason: 'Duplicate' }))), true);
await expectThat('an admin editing a voided event', commit('admin1', logged('admin1', 'events/new1', patch('events/new1', { name: 'Still here' }))), false);
await expectThat('an ordinary admin bringing a voided event back', commit('admin1', logged('admin1', 'events/new1', patch('events/new1', { status: 'upcoming', voided: false }))), false);
await expectThat('a super admin bringing a voided event back', commit('super1', logged('super1', 'events/new1', patch('events/new1', { status: 'upcoming', voided: false }))), true);
await expectThat('an admin creating an event already voided', commit('admin1', logged('admin1', 'events/new9', set('events/new9', event({ voided: true, voidReason: 'x' })))), false);
await expectThat('a super admin deleting an event', commit('super1', [{ delete: DOC('events/new1') }]), false);
await expectThat('a deactivated admin creating an event', commit('gone1', logged('gone1', 'events/new2', set('events/new2', event({ currentBookings: 0 })))), false);
await expectThat('a deactivated admin reading a pledge', read('gone1', 'emergencyAppeals/open1/pledges/donorB'), false);
await expectThat('an ordinary admin creating an admin', commit('admin1', [set('admins/x1', { role: 'admin', active: true })]), false);
await expectThat('a super admin creating an admin without its log entry', commit('super1', [set('admins/x2', { role: 'admin', active: true })]), false);
await expectThat('a super admin creating an admin', commit('super1', logged('super1', 'admins/x2', set('admins/x2', { role: 'admin', active: true }))), true);

console.log('-- on-site staff');
await expectThat('staff creating an event', commit('staff1', [set('events/st1', event({ currentBookings: 0 }))]), false);
await expectThat('staff editing an event', commit('staff1', [patch('events/open1', { name: 'Renamed' })]), false);
await expectThat('staff raising an appeal', commit('staff1', [set('emergencyAppeals/st1', appeal())]), false);
await expectThat('staff closing an appeal', commit('staff1', [patch('emergencyAppeals/open1', { status: 'closed' })]), false);
await expectThat('staff counting a unit for an appeal', commit('staff1', [patch('emergencyAppeals/open1', { unitsCollected: 1 })]), true);
await expectThat('staff checking a donor in', commit('staff1', [set('checkIns/open1_donorB', { eventId: 'open1', userId: 'donorB', checkedInBy: 'staff1' })]), true);
await expectThat('staff recording a donation', commit('staff1', [set('donationRecords/st1', record({ recordedBy: 'staff1' })), set('donationRecords/st1/history/h1', entry({ action: 'created', by: 'staff1', reason: null }))]), true);
await expectThat('staff editing their own record', commit('staff1', [patch('donationRecords/st1', { volumeMl: 350 }), set('donationRecords/st1/history/h2', entry({ by: 'staff1' }))]), true);
await expectThat('staff moving their own record, with its check-in, to the event it was given at', commit('staff1', [
  patch('donationRecords/st1', { eventId: 'full1', eventName: 'Other drive', location: 'Hall B' }),
  set('donationRecords/st1/history/h3', entry({ by: 'staff1', changes: { eventName: { from: 'Drive', to: 'Other drive' } } })),
  { delete: DOC('checkIns/open1_donorB') },
  set('checkIns/full1_donorB', { eventId: 'full1', userId: 'donorB', checkedInBy: 'staff1', checkedInAt: soon }),
]), true);
await expectThat('staff editing a record another admin entered', commit('admin1', [set('donationRecords/ad1', record())]).then(() => commit('staff1', [patch('donationRecords/ad1', { volumeMl: 350 })])), false);
await expectThat('an admin editing a record staff entered', commit('admin1', [patch('donationRecords/st1', { volumeMl: 450 })]), false);
await expectThat('a super admin editing a record staff entered', commit('super1', [patch('donationRecords/st1', { volumeMl: 450 })]), true);
await expectThat('recording a donation in someone else\'s name', commit('staff1', [set('donationRecords/st9', record({ recordedBy: 'admin1' }))]), false);
await expectThat('moving a record to another donor', commit('staff1', [patch('donationRecords/st1', { userId: 'donorB' })]), false);
await expectThat('staff creating an admin', commit('staff1', [set('admins/x3', { role: 'admin', active: true })]), false);
await expectThat('staff reading a donor\'s deferral on site', read('staff1', 'deferrals/d1'), true);

console.log('-- lab blood type and deactivating donors (web console)');
await commit('owner', [set('users/donorZ', { fullName: 'Zed', bloodType: 'O+', bloodTypeConfirmed: false, accountStatus: 'active' })]);
await expectThat('an admin confirming a lab blood type and keeping what the donor entered', commit('admin1', [
  patch('users/donorZ', { bloodType: 'A+', bloodTypeConfirmed: true, bloodTypeConfirmedBy: 'admin1', bloodTypeConfirmedAt: soon, selfReportedBloodType: 'O+' }),
]), true);
await expectThat('an admin confirming in another admin\'s name', commit('admin1', [
  patch('users/donorZ', { bloodType: 'B+', bloodTypeConfirmedBy: 'super1' }),
]), false);
await expectThat('a donor changing the blood type they entered once confirmed', commit('donorZ', [patch('users/donorZ', { selfReportedBloodType: 'B+' })]), false);
await expectThat('an officer deactivating a donor without its log entry', commit('admin1', [
  patch('users/donorZ', { accountStatus: 'deactivated', deactivatedAt: soon, deactivatedBy: 'admin1', deactivationReason: 'Duplicate account' }),
]), false);
await expectThat('an officer deactivating a donor with a reason', commit('admin1', logged('admin1', 'users/donorZ',
  patch('users/donorZ', { accountStatus: 'deactivated', deactivatedAt: soon, deactivatedBy: 'admin1', deactivationReason: 'Duplicate account' }),
)), true);
await expectThat('a donor reactivating their own account', commit('donorZ', [patch('users/donorZ', { accountStatus: 'active' })]), false);
await expectThat('staff deactivating a donor', commit('staff1', [
  patch('users/donorZ', { accountStatus: 'deactivated', deactivatedAt: soon, deactivatedBy: 'staff1', deactivationReason: 'x' }),
]), false);
await expectThat('deactivating a donor without a reason', commit('admin1', logged('admin1', 'users/donorZ',
  patch('users/donorZ', { accountStatus: 'deactivated', deactivatedAt: soon, deactivatedBy: 'admin1', deactivationReason: '' }),
)), false);
await expectThat('an officer reactivating a donor', commit('admin1', logged('admin1', 'users/donorZ',
  patch('users/donorZ', { accountStatus: 'active', deactivatedAt: soon, deactivatedBy: 'admin1', deactivationReason: '' }),
)), true);
await expectThat('a donor registering an account already deactivated', commit('donorY', [
  set('users/donorY', { fullName: 'Y', idType: 'ic', icPassport: '770707075555', bloodNo: 'BD-AAAAAA', accountStatus: 'active' }),
  set('identities/ic_770707075555', { userId: 'donorY', createdAt: soon }),
]), false);

console.log('-- activity log (audit log)');
const logEntry = (extra) => ({ actorId: 'admin1', action: 'donor.deactivate', targetType: 'donor', targetId: 'donorZ', reason: 'Duplicate', ...extra });
await expectThat('an admin adding an entry in their own name, stamped now', commit('admin1', [stamped(set('auditLog/l1', logEntry()), 'at')]), true);
await expectThat('an admin adding an entry in someone else\'s name', commit('admin1', [stamped(set('auditLog/l2', logEntry({ actorId: 'super1' })), 'at')]), false);
await expectThat('an admin backdating an entry', commit('admin1', [set('auditLog/l3', logEntry({ at: new Date(Date.now() - 86400000) }))]), false);
await expectThat('a super admin editing an entry', commit('super1', [patch('auditLog/l1', { reason: 'changed' })]), false);
await expectThat('a super admin deleting an entry', commit('super1', [{ delete: DOC('auditLog/l1') }]), false);
await expectThat('a donor reading the activity log', read('donorZ', 'auditLog/l1'), false);
await expectThat('an admin reading the activity log', read('admin1', 'auditLog/l1'), true);

console.log('-- own account (My Profile)');
await expectThat('an admin changing their own name', commit('admin1', [patch('admins/admin1', { fullName: 'Aminah Binti Ali' })]), true);
await expectThat('an admin clearing their own name', commit('admin1', [patch('admins/admin1', { fullName: '' })]), false);
await expectThat('an admin changing someone else\'s name', commit('admin1', [patch('admins/super1', { fullName: 'X' })]), false);
await expectThat('an admin making themselves a super admin', commit('admin1', [patch('admins/admin1', { role: 'super_admin' })]), false);
await expectThat('an admin switching their own account off', commit('admin1', [patch('admins/admin1', { active: false })]), false);
await expectThat('an admin setting an email they do not sign in with', commit('admin1', [stamped(patch('admins/admin1', { email: 'other@x.com' }), 'emailUpdatedAt')]), false);
EMAILS.admin1 = 'new@x.com';
await expectThat('an admin bringing their email in line with their sign-in', commit('admin1', [stamped(patch('admins/admin1', { email: 'new@x.com' }), 'emailUpdatedAt')]), true);
delete EMAILS.admin1;
await expectThat('an admin recording their own sign-in', commit('admin1', [stamped(patch('admins/admin1', {}), 'lastLoginAt')]), true);
await expectThat('an admin backdating their sign-in', commit('admin1', [patch('admins/admin1', { lastLoginAt: new Date(Date.now() - 86400000) })]), false);
await expectThat('an admin recording someone else\'s sign-in', commit('admin1', [stamped(patch('admins/super1', {}), 'lastLoginAt')]), false);

console.log('-- admin management');
await expectThat('a super admin making themselves an admin', commit('super1', logged('super1', 'admins/super1', patch('admins/super1', { role: 'admin' }))), false);
await expectThat('a super admin switching their own account off', commit('super1', logged('super1', 'admins/super1', patch('admins/super1', { active: false }))), false);
await expectThat('a super admin renaming themselves', commit('super1', [patch('admins/super1', { fullName: 'Sam' })]), true);
await expectThat('a super admin switching another admin off without its log entry', commit('super1', [patch('admins/gone1', { active: false, deactivationReason: 'Left' })]), false);
await expectThat('a super admin switching another admin off', commit('super1', logged('super1', 'admins/gone1', patch('admins/gone1', { active: false, deactivationReason: 'Left' }))), true);
await expectThat('a super admin deleting an admin', commit('super1', [{ delete: DOC('admins/gone1') }]), false);
await expectThat('an ordinary admin limiting admin emails', commit('admin1', logged('admin1', 'settings/console', set('settings/console', { adminEmailDomain: 'pdn.gov.my', updatedBy: 'admin1' }))), false);
await expectThat('a super admin limiting admin emails to a domain', commit('super1', logged('super1', 'settings/console', set('settings/console', { adminEmailDomain: 'pdn.gov.my', updatedBy: 'super1' }))), true);
await expectThat('a super admin adding an admin outside the domain', commit('super1', logged('super1', 'admins/x9', set('admins/x9', { role: 'admin', active: true, email: 'x@gmail.com' }))), false);
await expectThat('a super admin adding an admin in the domain', commit('super1', logged('super1', 'admins/x10', set('admins/x10', { role: 'admin', active: true, email: 'X@PDN.gov.my' }))), true);
await expectThat('a super admin turning the limit off', commit('super1', logged('super1', 'settings/console', set('settings/console', { adminEmailDomain: '', updatedBy: 'super1' }))), true);
await expectThat('a super admin adding any email again', commit('super1', logged('super1', 'admins/x11', set('admins/x11', { role: 'admin', active: true, email: 'x@gmail.com' }))), true);

console.log('-- withdrawing notices sent by mistake');
await commit('owner', [
  set('notifications/n1', { title: 'O- needed', type: 'emergency', relatedId: 'open1' }),
  set('notifications/n2', { title: 'O- reminder', type: 'emergency', relatedId: 'open1' }),
  set('notifications/n3', { title: 'New drive', type: 'event', relatedId: 'open1' }),
]);
const withdraw = (uid, id, extra = {}) => logged(uid, 'emergencyAppeals/open1',
  patch(`notifications/${id}`, { withdrawn: true, withdrawnBy: uid, withdrawReason: 'Sent by mistake', correctionId: 'c1', ...extra }));
await expectThat('an admin recording who they sent a notice to', commit('admin1', [set('notificationRecipients/r1', { relatedId: 'open1', userIds: ['donorA'], sentBy: 'admin1' })]), true);
await expectThat('an admin recording a notice in someone else\'s name', commit('admin1', [set('notificationRecipients/r2', { relatedId: 'open1', userIds: [], sentBy: 'super1' })]), false);
await expectThat('a donor reading who got a notice', read('donorA', 'notificationRecipients/r1'), false);
await expectThat('the appeal\'s owner withdrawing a notice without a reason', commit('admin1', withdraw('admin1', 'n1', { withdrawReason: '' })), false);
await expectThat('the appeal\'s owner withdrawing a notice without its log entry', commit('admin1', [patch('notifications/n1', { withdrawn: true, withdrawnBy: 'admin1', withdrawReason: 'Mistake' })]), false);
await expectThat('another admin withdrawing a notice about someone else\'s appeal', commit('x11', withdraw('x11', 'n1')), false);
await expectThat('staff withdrawing a notice', commit('staff1', withdraw('staff1', 'n1')), false);
await expectThat('the appeal\'s owner withdrawing a notice', commit('admin1', withdraw('admin1', 'n1')), true);
await expectThat('withdrawing a notice twice', commit('admin1', withdraw('admin1', 'n1', { withdrawReason: 'Again' })), false);
await expectThat('changing a notice\'s text', commit('admin1', logged('admin1', 'emergencyAppeals/open1', patch('notifications/n2', { title: 'Changed' }))), false);
await expectThat('a super admin withdrawing a notice about someone else\'s appeal', commit('super1', withdraw('super1', 'n2')), true);
await expectThat('deleting a notice', commit('super1', [{ delete: DOC('notifications/n3') }]), false);

console.log('-- donors reporting a problem with a record');
const day = 86400000;
await commit('owner', [set('donationRecords/rp1', record({ userId: 'donorA' })), set('donationRecords/rp2', record({ userId: 'donorB' }))]);
const sentLine = (text) => ({ kind: 'submitted', text, at: new Date() });
const report = (extra = {}) => ({ recordId: 'rp1', userId: 'donorA', message: 'Volume is wrong', status: 'submitted', dueAt: new Date(Date.now() + 4 * day), log: [sentLine('Volume is wrong')], ...extra });
const sendReport = (uid, id, data) => [stamped(set(`donationReports/${id}`, data), 'submittedAt')];
await expectThat('a donor checking whether they have a report yet', fetch(`${BASE}/donationReports/rp1`, { headers: headers('donorA') }).then((r) => r.status === 404), true);
await expectThat('a donor reporting a record that is not theirs', commit('donorA', sendReport('donorA', 'rp2', report({ recordId: 'rp2' }))), false);
await expectThat('a donor sending an empty report', commit('donorA', sendReport('donorA', 'rp1', report({ message: '', log: [sentLine('')] }))), false);
await expectThat('a donor setting a reply date months away', commit('donorA', sendReport('donorA', 'rp1', report({ dueAt: new Date(Date.now() + 60 * day) }))), false);
await expectThat('a donor sending a report already resolved', commit('donorA', sendReport('donorA', 'rp1', report({ status: 'resolved' }))), false);
await expectThat('a donor sending a report with a reply in it', commit('donorA', sendReport('donorA', 'rp1', report({ reply: 'Done' }))), false);
await expectThat('a donor reporting their own record', commit('donorA', sendReport('donorA', 'rp1', report())), true);
await expectThat('a donor reading their own report', read('donorA', 'donationReports/rp1'), true);
await expectThat('another donor reading it', read('donorB', 'donationReports/rp1'), false);
await expectThat('staff reading it', read('staff1', 'donationReports/rp1'), true);
await expectThat('a donor sending it again while it is open', commit('donorA', [stamped(patch('donationReports/rp1', { message: 'Again', dueAt: new Date(Date.now() + 4 * day), log: [...report().log, sentLine('Again')] }), 'submittedAt')]), false);
let log = [sentLine('Volume is wrong')];
await commit('owner', [patch('donationReports/rp1', { log })]);
const step = (uid, data, kind = data.status, when = null) => {
  const w = patch('donationReports/rp1', { handledBy: uid, log: [...log, { kind, text: 'x', at: new Date() }], ...data });
  return logged(uid, 'donationReports/rp1', when ? stamped(w, when) : w);
};
const ok = async (name, uid, data, when) => {
  const writes = step(uid, data, data.status, when);
  const next = [...log, { kind: data.status, text: 'x', at: new Date() }];
  writes[0].update.fields.log = val(next);
  await expectThat(name, commit(uid, writes), true);
  log = next;
};
await expectThat('staff answering a report', commit('staff1', step('staff1', { status: 'processing' })), false);
await expectThat('an admin starting on a report without a log entry', commit('admin1', [step('admin1', { status: 'processing' })[0]]), false);
await ok('an admin starting on a report', 'admin1', { status: 'processing' });
await expectThat('asking for more time without a reason', commit('admin1', step('admin1', { status: 'more_time', delayReason: '', dueAt: new Date(Date.now() + 6 * day) })), false);
await expectThat('asking for more time with a date in the past', commit('admin1', step('admin1', { status: 'more_time', delayReason: 'Lab', dueAt: new Date(Date.now() - day) })), false);
await ok('asking for more time with a reason', 'admin1', { status: 'more_time', delayReason: 'Lab', dueAt: new Date(Date.now() + 6 * day) });
await ok('asking for more time again', 'admin1', { status: 'more_time', delayReason: 'Lab again', dueAt: new Date(Date.now() + 9 * day) });
await expectThat('changing the donor\'s message', commit('admin1', step('admin1', { status: 'more_time', delayReason: 'Lab', message: 'Nothing', dueAt: new Date(Date.now() + 6 * day) })), false);
await expectThat('dropping earlier lines of the report\'s log', commit('admin1', step('admin1', { status: 'more_time', delayReason: 'Lab', dueAt: new Date(Date.now() + 6 * day), log: log.slice(1) })), false);
await expectThat('handing a report to another admin', commit('admin1', logged('admin1', 'donationReports/rp1', patch('donationReports/rp1', { assignedTo: 'super1' }))), true);
await expectThat('resolving without a reply', commit('admin1', step('admin1', { status: 'resolved', outcome: 'confirmed', reply: '' }, 'resolved', 'resolvedAt')), false);
await expectThat('a donor resolving their own report', commit('donorA', [stamped(patch('donationReports/rp1', { status: 'resolved', outcome: 'corrected', reply: 'x' }), 'resolvedAt')]), false);
await ok('resolving with a reply', 'admin1', { status: 'resolved', outcome: 'confirmed', reply: 'Checked' }, 'resolvedAt');
await expectThat('changing a resolved report', commit('admin1', step('admin1', { status: 'more_time', delayReason: 'Lab', dueAt: new Date(Date.now() + 6 * day) })), false);
const again = { message: 'Still wrong', status: 'submitted', dueAt: new Date(Date.now() + 4 * day), log: [...log, sentLine('Still wrong')] };
const reopen = { ...stamped(patch('donationReports/rp1', again), 'submittedAt') };
await expectThat('a donor reporting again but keeping the old reply', commit('donorA', [reopen]), false);
reopen.updateMask = { fieldPaths: [...Object.keys(again), 'delayReason', 'outcome', 'reply', 'resolvedAt'] };
await expectThat('a donor reporting again after the reply', commit('donorA', [reopen]), true);
await expectThat('deleting a report', commit('super1', [{ delete: DOC('donationReports/rp1') }]), false);

console.log('-- donor limits by IC or passport');
const limit = (by, extra) => stamped(set('donorLimits/ic_900101011111', { earliestDate: later, permanent: false, deactivated: false, updatedBy: by, ...extra }), 'updatedAt');
await expectThat('a donor checking their limit before there is one', fetch(`${BASE}/donorLimits/ic_900101011111`, { headers: headers('donorA') }).then((r) => r.status === 404), true);
await expectThat('a donor writing their own limit', commit('donorA', [limit('donorA', { earliestDate: null })]), false);
await expectThat('staff writing a limit', commit('staff1', [limit('staff1')]), true);
await expectThat('staff writing a limit in another admin\'s name', commit('staff1', [limit('admin1')]), false);
await expectThat('a limit with a name in it', commit('staff1', [limit('staff1', { fullName: 'A' })]), false);
await expectThat('staff switching a person off', commit('staff1', [limit('staff1', { deactivated: true })]), false);
await expectThat('a donor reading their own limit', read('donorA', 'donorLimits/ic_900101011111'), true);
await expectThat('a donor reading someone else\'s limit', read('donorB', 'donorLimits/ic_900101011111'), false);
await expectThat('an officer switching a person off', commit('admin1', [limit('admin1', { deactivated: true })]), true);
await expectThat('staff updating a switched-off person\'s date', commit('staff1', [limit('staff1', { deactivated: true, earliestDate: soon })]), true);
await expectThat('staff switching them back on', commit('staff1', [limit('staff1')]), false);
await expectThat('deleting a limit', commit('super1', [{ delete: DOC('donorLimits/ic_900101011111') }]), false);

console.log('-- switched-off donors and events that are over');
await commit('owner', [
  set('users/off1', { idType: 'ic', icPassport: '900101014444', accountStatus: 'deactivated' }),
  set('events/b1', event({ currentBookings: 0 })), set('events/b2', event({ currentBookings: 0, status: 'cancelled' })),
  set('events/b3', event({ currentBookings: 0, startTime: new Date(Date.now() - 7200000), endTime: new Date(Date.now() - 3600000) })),
  set('events/b4', event({ currentBookings: 0, voided: true })),
  set('events/b5', event({ currentBookings: 1 })), set('bookings/off1_b5', { userId: 'off1', eventId: 'b5', status: 'booked' }),
  set('emergencyAppeals/p1', appeal({ pledgeCount: 0 })),
]);
const book = (uid, id) => commit(uid, [set(`bookings/${uid}_${id}`, { userId: uid, eventId: id, status: 'booked' }), patch(`events/${id}`, { currentBookings: 1 })]);
await expectThat('a switched-off donor booking', book('off1', 'b1'), false);
await expectThat('a donor whose earlier account was switched off booking', book('donorA', 'b1'), false);
await expectThat('a switched-off donor pledging', commit('off1', [set('emergencyAppeals/p1/pledges/off1', pledge('off1')), bump('p1', 1)]), false);
await expectThat('a switched-off donor cancelling a booking they have', commit('off1', [patch('bookings/off1_b5', { status: 'cancelled' }), patch('events/b5', { currentBookings: 0 })]), true);
await expectThat('a switched-off donor booking it again', commit('off1', [patch('bookings/off1_b5', { status: 'booked' }), patch('events/b5', { currentBookings: 1 })]), false);
await expectThat('booking a cancelled event', book('donorB', 'b2'), false);
await expectThat('booking an event that is over', book('donorB', 'b3'), false);
await expectThat('booking a voided event', book('donorB', 'b4'), false);
await expectThat('booking an open event', book('donorB', 'b1'), true);

console.log('-- blood numbers');
const reg = (uid, ic, bloodNo, withNo = true) => commit(uid, [
  set(`users/${uid}`, donor({ icPassport: ic, bloodNo })), set(`identities/ic_${ic}`, { userId: uid, createdAt: soon }),
  ...(withNo ? [set(`bloodNumbers/${bloodNo}`, { userId: uid, createdAt: soon })] : []),
]);
await expectThat('registering with a blood number and its entry', reg('bn1', '910101011111', 'BD-ABC001'), true);
await expectThat('registering with a number another account holds', reg('bn2', '910101012222', 'BD-ABC001'), false);
await expectThat('the same without saying so', reg('bn2', '910101012222', 'BD-ABC001', false), false);
await expectThat('an older app registering without the entry', reg('bn2', '910101012222', 'BD-ABC002', false), true);
await expectThat('that account adding its entry later', commit('bn2', [set('bloodNumbers/BD-ABC002', { userId: 'bn2', createdAt: soon })]), true);
await expectThat('taking a number that is not your own', commit('bn2', [set('bloodNumbers/BD-ABC003', { userId: 'bn2', createdAt: soon })]), false);
await expectThat('seeing that a number is free', fetch(`${BASE}/bloodNumbers/BD-ABC009`, { headers: headers('bn2') }).then((r) => r.status === 404), true);
await expectThat('reading whose number it is', read('bn2', 'bloodNumbers/BD-ABC001'), false);
await expectThat('releasing a number', commit('bn1', [{ delete: DOC('bloodNumbers/BD-ABC001') }]), false);

console.log('-- blood bags');
const bag = (uid, no, recordId, userId = 'donorA') => stamped(set(`bloodBags/${no}`, { recordId, userId, createdBy: uid }), 'createdAt');
const bagRecord = (id, no, extra) => set(`donationRecords/${id}`, record({ recordedBy: 'staff1', bagNo: no, ...extra }));
await expectThat('a bag number without its register entry', commit('staff1', [bagRecord('g1', 'BAG0001')]), false);
await expectThat('a bag number with its register entry', commit('staff1', [bagRecord('g1', 'BAG0001'), bag('staff1', 'BAG0001', 'g1')]), true);
await expectThat('the same bag for another donation', commit('staff1', [bagRecord('g2', 'BAG0001'), bag('staff1', 'BAG0001', 'g2')]), false);
await expectThat('a bag entry for a record without that number', commit('staff1', [bag('staff1', 'BAG0002', 'g1')]), false);
await expectThat('a donor reading a bag entry', read('donorA', 'bloodBags/BAG0001'), false);
await expectThat('editing a record and keeping its bag', commit('staff1', [patch('donationRecords/g1', { volumeMl: 350 })]), true);
await expectThat('correcting a bag number', commit('staff1', [patch('donationRecords/g1', { bagNo: 'BAG0002' }), bag('staff1', 'BAG0002', 'g1')]), true);
await expectThat('using the freed number', commit('staff1', [bagRecord('g2', 'BAG0001'), bag('staff1', 'BAG0001', 'g2')]), true);
await expectThat('reusing a cancelled record\'s bag', commit('staff1', [patch('donationRecords/g2', { status: 'cancelled' })]).then(() => commit('staff1', [bagRecord('g3', 'BAG0001'), bag('staff1', 'BAG0001', 'g3')])), true);
await expectThat('deleting a bag entry', commit('super1', [{ delete: DOC('bloodBags/BAG0001') }]), false);

console.log('-- lab result on records others entered');
const lab = (uid, type, recType = type, extra = {}) => [
  stamped(patch('users/donorA', { bloodType: type, bloodTypeConfirmed: true, bloodTypeConfirmedBy: uid }), 'bloodTypeConfirmedAt'),
  patch('donationRecords/g3', { bloodType: recType, updatedBy: uid, updatedAt: soon, ...extra }),
];
await expectThat('staff entering a lab blood type', commit('staff1', [lab('staff1', 'B+')[0]]), false);
await expectThat('an officer changing a record\'s blood type on its own', commit('admin1', [lab('admin1', 'B+')[1]]), false);
await expectThat('an officer putting another type on the record than the lab\'s', commit('admin1', lab('admin1', 'B+', 'A-')), false);
await expectThat('an officer changing the volume with it', commit('admin1', lab('admin1', 'B+', 'B+', { volumeMl: 200 })), false);
await expectThat('an officer entering the lab result on profile and record', commit('admin1', lab('admin1', 'B+', 'B+', { countsTowardAppeal: false })), true);

console.log('-- contact details and switched-off admins');
const contact = (extra) => set('settings/contact', { phone: '03-2613 2688', email: 'x@example.test', hoursEn: 'Mon-Fri', hoursMs: 'Isn-Jum', ...extra });
await expectThat('an admin setting the contact details', commit('admin1', logged('admin1', 'settings/contact', contact())), false);
await expectThat('a super admin setting them without a log entry', commit('super1', [contact()]), false);
await expectThat('a super admin setting them', commit('super1', logged('super1', 'settings/contact', contact())), true);
await expectThat('anything else in them', commit('super1', logged('super1', 'settings/contact', contact({ note: 'x' }))), false);
await expectThat('reading them without signing in', fetch(`${BASE}/settings/contact`).then((r) => r.ok), true);
await expectThat('reading the console settings without signing in', fetch(`${BASE}/settings/console`).then((r) => r.status === 403), true);
await expectThat('a switched-off admin reading their own entry', read('gone1', 'admins/gone1'), true);
await expectThat('a switched-off admin reading another admin', read('gone1', 'admins/admin1'), false);
await expectThat('a donor reading an admin', read('donorA', 'admins/admin1'), false);

console.log(failures === 0 ? '\nALL RULE CHECKS PASSED' : `\n${failures} RULE CHECK(S) FAILED`);
process.exit(failures === 0 ? 0 : 1);
