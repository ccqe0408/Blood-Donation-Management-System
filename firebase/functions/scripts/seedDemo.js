// Demo data for presenting the system: realistic Malaysian donors, blood
// donation events, bookings, check-ins, donations, deferrals and emergency
// appeals from Dec 2025 to May 2027.
//
// The whole timeline is generated the same way on every run (fixed seed,
// fixed ids), and only what has already happened by "now" is written. So the
// same script both seeds the data and, run again later (e.g. the day before a
// presentation), adds what has happened since: the events since the last run
// get their check-ins, donations and deferrals, new appeals open, bookings
// fill up. Documents that already exist are never rewritten, apart from the
// counts and states that move with time (booking counts, appeal units and
// pledges, attended bookings, a closed appeal, a confirmed blood type), so
// changes made by hand in the apps are kept.
//
// Do not change how the data is generated once it has been written: a run
// with different rules would add a second, different future next to the
// first. Every document written carries `demo: true`.
//
// Usage (from firebase/functions, with serviceAccount.json in place):
//   node scripts/seedDemo.js                 preview only: what would be written
//   node scripts/seedDemo.js --write         write it
//   node scripts/seedDemo.js --now=2027-01-20T10:00:00+08:00
//                                            preview as of another moment
//   node scripts/seedDemo.js --clear         preview removing all demo data
//   node scripts/seedDemo.js --clear --write remove all demo data

const admin = require("firebase-admin");
const crypto = require("crypto");
const fs = require("fs");
const path = require("path");

const args = process.argv.slice(2);
const WRITE = args.includes("--write");
const CLEAR = args.includes("--clear");
const nowArg = args.find((a) => a.startsWith("--now="));
const NOW = nowArg ? new Date(nowArg.slice(6)) : new Date();
if (Number.isNaN(NOW.getTime())) throw new Error("--now is not a date");
if (WRITE && nowArg) throw new Error("--now is for previewing only.");

const SEED = "blood-donation-demo-v1";
const PROJECT_ID = "blood-donation2-2ecb7";
// The account the user presents with: a donor and the super admin.
const ME = "f6hgLycMHyMdeqry6KlDRXXpfhV2";

// ---------------------------------------------------------------- randomness

function seedOf(key) {
  return crypto.createHash("sha256").update(SEED + "|" + key).digest().readUInt32LE(0);
}

/** An independent random stream for one thing (a donor, an event, a day). */
function R(key) {
  let a = seedOf(key);
  const f = () => {
    a = (a + 0x6d2b79f5) | 0;
    let t = Math.imul(a ^ (a >>> 15), 1 | a);
    t = (t + Math.imul(t ^ (t >>> 7), 61 | t)) ^ t;
    return ((t ^ (t >>> 14)) >>> 0) / 4294967296;
  };
  const r = {
    f,
    int: (lo, hi) => lo + Math.floor(f() * (hi - lo + 1)),
    real: (lo, hi) => lo + f() * (hi - lo),
    pick: (arr) => arr[Math.floor(f() * arr.length)],
    chance: (p) => f() < p,
    weighted: (pairs) => {
      let s = pairs.reduce((t, [, w]) => t + w, 0) * f();
      for (const [v, w] of pairs) if ((s -= w) < 0) return v;
      return pairs[pairs.length - 1][0];
    },
    shuffle: (arr) => {
      const a2 = [...arr];
      for (let i = a2.length - 1; i > 0; i--) {
        const j = Math.floor(f() * (i + 1));
        [a2[i], a2[j]] = [a2[j], a2[i]];
      }
      return a2;
    },
  };
  return r;
}

const B62 = "0123456789ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz";
/** A Firestore-looking id that is always the same for the same key. */
function makeId(key, len = 20) {
  let n = BigInt("0x" + crypto.createHash("sha256").update(SEED + "#" + key).digest("hex"));
  let s = "";
  while (s.length < len) {
    s += B62[Number(n % 62n)];
    n /= 62n;
  }
  return s;
}

// --------------------------------------------------------------------- time

const DAY = 86400000;
/** A moment in Malaysia time (UTC+8). */
const myt = (y, m, d, h = 0, mi = 0) => new Date(Date.UTC(y, m - 1, d, h - 8, mi));
const addDays = (t, n) => new Date(t.getTime() + n * DAY);
const addMin = (t, n) => new Date(t.getTime() + n * 60000);
function parts(t) {
  const x = new Date(t.getTime() + 8 * 3600000);
  return { y: x.getUTCFullYear(), m: x.getUTCMonth() + 1, d: x.getUTCDate(), dow: x.getUTCDay() };
}
const dayOf = (t) => {
  const p = parts(t);
  return myt(p.y, p.m, p.d);
};
const dayKey = (t) => {
  const p = parts(t);
  return `${p.y}-${String(p.m).padStart(2, "0")}-${String(p.d).padStart(2, "0")}`;
};
function ageOn(dob, t) {
  const a = parts(dob);
  const b = parts(t);
  let age = b.y - a.y;
  if (b.m < a.m || (b.m === a.m && b.d < a.d)) age--;
  return age;
}

const START = myt(2025, 12, 1);
const END = myt(2027, 5, 31);
// Records edited or cancelled by staff are picked from before this day, so
// they are all in the past whenever the data is first written.
const CORRECTIONS_BEFORE = myt(2026, 11, 25);

// --------------------------------------------------------------- geography

const STATES = {
  "Kuala Lumpur": { region: "KV", ic: "14", w: 19, cities: [
    ["Cheras", "56000", 3.089, 101.743], ["Setapak", "53300", 3.196, 101.714], ["Kepong", "52100", 3.21, 101.636],
    ["Bangsar", "59100", 3.13, 101.671], ["Bukit Jalil", "57000", 3.058, 101.689], ["Wangsa Maju", "53300", 3.205, 101.737],
  ] },
  Selangor: { region: "KV", ic: "10", w: 30, cities: [
    ["Petaling Jaya", "46000", 3.107, 101.607], ["Shah Alam", "40000", 3.073, 101.518], ["Subang Jaya", "47500", 3.044, 101.581],
    ["Klang", "41000", 3.045, 101.446], ["Kajang", "43000", 2.993, 101.787], ["Puchong", "47100", 3.025, 101.617],
    ["Seri Kembangan", "43300", 3.021, 101.706], ["Rawang", "48000", 3.321, 101.577], ["Bandar Baru Bangi", "43650", 2.918, 101.776],
    ["Ampang", "68000", 3.15, 101.76],
  ] },
  Johor: { region: "JH", ic: "01", w: 22, cities: [
    ["Johor Bahru", "80100", 1.493, 103.741], ["Skudai", "81300", 1.533, 103.66], ["Iskandar Puteri", "79100", 1.426, 103.64],
    ["Pasir Gudang", "81700", 1.47, 103.903], ["Kulai", "81000", 1.656, 103.603], ["Batu Pahat", "83000", 1.855, 102.933],
    ["Kluang", "86000", 2.03, 103.318],
  ] },
  "Pulau Pinang": { region: "PG", ic: "07", w: 12, cities: [
    ["George Town", "10200", 5.414, 100.329], ["Bayan Lepas", "11900", 5.295, 100.259], ["Butterworth", "12300", 5.399, 100.364],
    ["Bukit Mertajam", "14000", 5.363, 100.467], ["Gelugor", "11700", 5.37, 100.306], ["Air Itam", "11500", 5.4, 100.28],
  ] },
  Perak: { region: "PK", ic: "08", w: 10, cities: [
    ["Ipoh", "30450", 4.598, 101.09], ["Taiping", "34000", 4.85, 100.733], ["Teluk Intan", "36000", 4.026, 101.021],
    ["Seri Iskandar", "32610", 4.36, 100.97],
  ] },
  Melaka: { region: "MN", ic: "04", w: 4, cities: [["Melaka", "75000", 2.19, 102.25], ["Ayer Keroh", "75450", 2.27, 102.29]] },
  "Negeri Sembilan": { region: "MN", ic: "05", w: 3, cities: [["Seremban", "70000", 2.726, 101.942], ["Nilai", "71800", 2.817, 101.8]] },
};
const IC_CODES = Object.values(STATES).map((s) => s.ic);

const STAFF = [
  { id: makeId("staff:kv1", 28), fullName: "LIM SZE YING", email: "sze-ying.lim@bloodbank-demo.my", regions: ["KV"] },
  { id: makeId("staff:kv2", 28), fullName: "MUHAMMAD HAZIQ BIN ZAINAL", email: "haziq.zainal@bloodbank-demo.my", regions: ["KV", "MN"] },
  { id: makeId("staff:jh", 28), fullName: "NUR AFIQAH BINTI ROSLAN", email: "afiqah.roslan@bloodbank-demo.my", regions: ["JH"] },
  { id: makeId("staff:pg", 28), fullName: "KAVITHA A/P RAMAN", email: "kavitha.raman@bloodbank-demo.my", regions: ["PG"] },
  { id: makeId("staff:pk", 28), fullName: "WONG KAH HOE", email: "kahhoe.wong@bloodbank-demo.my", regions: ["PK"] },
];
const staffFor = (region, rng) => rng.pick(STAFF.filter((s) => s.regions.includes(region))).id;

// Venues for donation drives: real places, approximate pins.
const VENUES = {
  KV: [
    { key: "pdn", type: "pdn", name: "Pusat Darah Negara", short: "Pusat Darah Negara", address: "Jalan Tun Razak, 50400 Kuala Lumpur", lat: 3.1716, lng: 101.7064, org: "Pusat Darah Negara", cap: null },
    { key: "midvalley", type: "mall", name: "Mid Valley Megamall (Centre Court)", short: "Mid Valley Megamall", address: "Lingkaran Syed Putra, Mid Valley City, 59200 Kuala Lumpur", lat: 3.1178, lng: 101.6773, org: "Pusat Darah Negara", cap: 150 },
    { key: "sunway", type: "mall", name: "Sunway Pyramid (Orange Concourse)", short: "Sunway Pyramid", address: "3, Jalan PJS 11/15, Bandar Sunway, 47500 Subang Jaya, Selangor", lat: 3.0727, lng: 101.6066, org: "Persatuan Bulan Sabit Merah Malaysia (Selangor)", cap: 120 },
    { key: "um", type: "uni", name: "Universiti Malaya — Dewan Tunku Canselor", short: "Universiti Malaya", address: "Universiti Malaya, 50603 Kuala Lumpur", lat: 3.1212, lng: 101.6544, org: "Kelab Sukarelawan Universiti Malaya", cap: 100 },
    { key: "1u", type: "mall", name: "1 Utama Shopping Centre (Oval, New Wing)", short: "1 Utama", address: "1, Lebuh Bandar Utama, Bandar Utama, 47800 Petaling Jaya, Selangor", lat: 3.1502, lng: 101.6152, org: "Rotary Club of Damansara", cap: 120 },
    { key: "uitm", type: "uni", name: "UiTM Shah Alam — Dewan Agung Tuanku Canselor", short: "UiTM Shah Alam", address: "Universiti Teknologi MARA, 40450 Shah Alam, Selangor", lat: 3.0687, lng: 101.499, org: "Majlis Perwakilan Pelajar UiTM", cap: 120 },
    { key: "htar", type: "hospital", name: "Hospital Tengku Ampuan Rahimah — Blood Bank", short: "Hospital Tengku Ampuan Rahimah", address: "Jalan Langat, 41200 Klang, Selangor", lat: 3.0197, lng: 101.4413, org: "Hospital Tengku Ampuan Rahimah", cap: 60 },
    { key: "pavilion", type: "mall", name: "Pavilion Kuala Lumpur (Centre Court)", short: "Pavilion Kuala Lumpur", address: "168, Jalan Bukit Bintang, 55100 Kuala Lumpur", lat: 3.149, lng: 101.7135, org: "Pusat Darah Negara", cap: 120 },
    { key: "ioi", type: "mall", name: "IOI City Mall (Centre Court)", short: "IOI City Mall", address: "Lebuh IRC, IOI Resort City, 62502 Putrajaya", lat: 2.9698, lng: 101.7136, org: "Lions Club of Putrajaya", cap: 100 },
    { key: "selayang", type: "hospital", name: "Hospital Selayang — Blood Bank", short: "Hospital Selayang", address: "Lebuhraya Selayang-Kepong, 68100 Batu Caves, Selangor", lat: 3.2425, lng: 101.6455, org: "Hospital Selayang", cap: 60 },
  ],
  JH: [
    { key: "aeonbi", type: "mall", name: "AEON Mall Bukit Indah (Centre Court)", short: "AEON Mall Bukit Indah", address: "8, Jalan Indah 15/2, Taman Bukit Indah, 79100 Iskandar Puteri, Johor", lat: 1.4829, lng: 103.6563, org: "Hospital Sultanah Aminah Blood Bank", cap: 100 },
    { key: "utm", type: "uni", name: "Universiti Teknologi Malaysia — Dewan Sultan Iskandar", short: "UTM Skudai", address: "UTM Johor Bahru, 81310 Skudai, Johor", lat: 1.5594, lng: 103.6386, org: "Kelab Sukarelawan UTM", cap: 100 },
    { key: "hsa", type: "hospital", name: "Hospital Sultanah Aminah — Blood Bank", short: "Hospital Sultanah Aminah", address: "Jalan Persiaran Abu Bakar Sultan, 80100 Johor Bahru, Johor", lat: 1.4585, lng: 103.7459, org: "Hospital Sultanah Aminah", cap: 60 },
    { key: "southkey", type: "mall", name: "Mid Valley Southkey (Centre Court)", short: "Mid Valley Southkey", address: "1, Persiaran Southkey 1, Kota Southkey, 80150 Johor Bahru, Johor", lat: 1.4993, lng: 103.7766, org: "Persatuan Bulan Sabit Merah Malaysia (Johor)", cap: 120 },
    { key: "paradigm", type: "mall", name: "Paradigm Mall Johor Bahru", short: "Paradigm Mall JB", address: "Jalan Bertingkat Skudai, Taman Bukit Mewah, 81200 Johor Bahru, Johor", lat: 1.5137, lng: 103.6856, org: "Rotary Club of Johor Bahru", cap: 100 },
    { key: "hsi", type: "hospital", name: "Hospital Sultan Ismail — Blood Bank", short: "Hospital Sultan Ismail", address: "Jalan Mutiara Emas Utama, Taman Mount Austin, 81100 Johor Bahru, Johor", lat: 1.5413, lng: 103.7804, org: "Hospital Sultan Ismail", cap: 60 },
    { key: "bpmall", type: "mall", name: "Batu Pahat Mall", short: "Batu Pahat Mall", address: "Jalan Kluang, 83000 Batu Pahat, Johor", lat: 1.865, lng: 102.945, org: "Lions Club of Batu Pahat", cap: 80 },
  ],
  PG: [
    { key: "gurney", type: "mall", name: "Gurney Plaza (Level 1 Concourse)", short: "Gurney Plaza", address: "170, Persiaran Gurney, 10250 George Town, Pulau Pinang", lat: 5.4371, lng: 100.3097, org: "Persatuan Bulan Sabit Merah Malaysia (Pulau Pinang)", cap: 100 },
    { key: "usm", type: "uni", name: "Universiti Sains Malaysia — Dewan Tuanku Syed Putra", short: "USM", address: "Universiti Sains Malaysia, 11800 Gelugor, Pulau Pinang", lat: 5.3568, lng: 100.3016, org: "Kelab Sukarelawan USM", cap: 100 },
    { key: "hpp", type: "hospital", name: "Hospital Pulau Pinang — Blood Bank", short: "Hospital Pulau Pinang", address: "Jalan Residensi, 10450 George Town, Pulau Pinang", lat: 5.4163, lng: 100.3115, org: "Hospital Pulau Pinang", cap: 60 },
    { key: "queensbay", type: "mall", name: "Queensbay Mall (Centre Court)", short: "Queensbay Mall", address: "100, Persiaran Bayan Indah, 11900 Bayan Lepas, Pulau Pinang", lat: 5.3346, lng: 100.3066, org: "Rotary Club of Penang", cap: 100 },
    { key: "carnival", type: "mall", name: "Sunway Carnival Mall", short: "Sunway Carnival Mall", address: "3068, Jalan Todak, 13700 Seberang Jaya, Pulau Pinang", lat: 5.3976, lng: 100.399, org: "Lions Club of Seberang Perai", cap: 80 },
  ],
  PK: [
    { key: "hrpb", type: "hospital", name: "Hospital Raja Permaisuri Bainun — Blood Bank", short: "Hospital Raja Permaisuri Bainun", address: "Jalan Raja Ashman Shah, 30450 Ipoh, Perak", lat: 4.6035, lng: 101.09, org: "Hospital Raja Permaisuri Bainun", cap: 60 },
    { key: "ipohparade", type: "mall", name: "Ipoh Parade (Centre Court)", short: "Ipoh Parade", address: "105, Jalan Sultan Abdul Jalil, 30450 Ipoh, Perak", lat: 4.5951, lng: 101.0905, org: "Lions Club of Ipoh", cap: 80 },
    { key: "aeonipoh", type: "mall", name: "AEON Mall Ipoh Station 18", short: "AEON Mall Ipoh Station 18", address: "2, Persiaran Medan Ipoh 6, 31400 Ipoh, Perak", lat: 4.5622, lng: 101.1121, org: "Persatuan Bulan Sabit Merah Malaysia (Perak)", cap: 80 },
    { key: "utp", type: "uni", name: "Universiti Teknologi PETRONAS — Chancellor Hall", short: "UTP", address: "Persiaran UTP, 32610 Seri Iskandar, Perak", lat: 4.385, lng: 100.979, org: "UTP Volunteer Club", cap: 80 },
  ],
  MN: [
    { key: "hmelaka", type: "hospital", name: "Hospital Melaka — Blood Bank", short: "Hospital Melaka", address: "Jalan Mufti Haji Khalil, 75400 Melaka", lat: 2.2183, lng: 102.2615, org: "Hospital Melaka", cap: 60 },
    { key: "dataran", type: "mall", name: "Dataran Pahlawan Melaka Megamall", short: "Dataran Pahlawan", address: "Jalan Merdeka, Bandar Hilir, 75000 Melaka", lat: 2.1902, lng: 102.2499, org: "Lions Club of Melaka", cap: 80 },
    { key: "htj", type: "hospital", name: "Hospital Tuanku Ja'afar — Blood Bank", short: "Hospital Tuanku Ja'afar", address: "Jalan Rasah, 70300 Seremban, Negeri Sembilan", lat: 2.7106, lng: 101.9435, org: "Hospital Tuanku Ja'afar", cap: 60 },
  ],
};
const venueByKey = Object.fromEntries(Object.entries(VENUES).flatMap(([region, vs]) => vs.map((v) => [v.key, { ...v, region }])));

// Blood banks that raise appeals.
const HOSPITALS = {
  hkl: { name: "Hospital Kuala Lumpur", address: "Jalan Pahang, 50586 Kuala Lumpur", lat: 3.1716, lng: 101.701, region: "KV" },
  selayang: { name: "Hospital Selayang", address: "Lebuhraya Selayang-Kepong, 68100 Batu Caves, Selangor", lat: 3.2425, lng: 101.6455, region: "KV" },
  htar: { name: "Hospital Tengku Ampuan Rahimah", address: "Jalan Langat, 41200 Klang, Selangor", lat: 3.0197, lng: 101.4413, region: "KV" },
  serdang: { name: "Hospital Serdang", address: "Jalan Puchong, 43000 Kajang, Selangor", lat: 2.977, lng: 101.719, region: "KV" },
  hsa: { name: "Hospital Sultanah Aminah", address: "Jalan Persiaran Abu Bakar Sultan, 80100 Johor Bahru, Johor", lat: 1.4585, lng: 103.7459, region: "JH" },
  hsi: { name: "Hospital Sultan Ismail", address: "Jalan Mutiara Emas Utama, Taman Mount Austin, 81100 Johor Bahru, Johor", lat: 1.5413, lng: 103.7804, region: "JH" },
  hpp: { name: "Hospital Pulau Pinang", address: "Jalan Residensi, 10450 George Town, Pulau Pinang", lat: 5.4163, lng: 100.3115, region: "PG" },
  hrpb: { name: "Hospital Raja Permaisuri Bainun", address: "Jalan Raja Ashman Shah, 30450 Ipoh, Perak", lat: 4.6035, lng: 101.09, region: "PK" },
  hmelaka: { name: "Hospital Melaka", address: "Jalan Mufti Haji Khalil, 75400 Melaka", lat: 2.2183, lng: 102.2615, region: "MN" },
  htj: { name: "Hospital Tuanku Ja'afar", address: "Jalan Rasah, 70300 Seremban, Negeri Sembilan", lat: 2.7106, lng: 101.9435, region: "MN" },
};

const COMPATIBLE = {
  "A+": ["A+", "A-", "O+", "O-"], "A-": ["A-", "O-"], "B+": ["B+", "B-", "O+", "O-"], "B-": ["B-", "O-"],
  "AB+": ["A+", "A-", "B+", "B-", "AB+", "AB-", "O+", "O-"], "AB-": ["A-", "B-", "AB-", "O-"], "O+": ["O+", "O-"], "O-": ["O-"],
};

function distanceKm(a, b) {
  const rad = (x) => (x * Math.PI) / 180;
  const dLat = rad(b.lat - a.lat);
  const dLng = rad(b.lng - a.lng);
  const h = Math.sin(dLat / 2) ** 2 + Math.cos(rad(a.lat)) * Math.cos(rad(b.lat)) * Math.sin(dLng / 2) ** 2;
  return 6371 * 2 * Math.asin(Math.sqrt(h));
}

// ------------------------------------------------------------------- names

const MALAY_M = ["MUHAMMAD HAFIZ", "AHMAD FAIZ", "MOHD AZLAN", "MUHAMMAD AIMAN", "AMIRUL HAKIM", "MUHAMMAD SYAFIQ", "HAZIQ", "AHMAD FIRDAUS",
  "KHAIRUL ANUAR", "ZULKIFLI", "MUHAMMAD HAKIMI", "DANIAL", "MUHAMMAD IRFAN", "AQIL", "MUHAMMAD FARHAN", "IKHWAN", "SHAHRUL NIZAM",
  "MOHD RIZAL", "AZMI", "MOHD NAZRI", "FADZLI", "HAIRUL", "AFIQ", "IMRAN", "LUQMAN", "ADAM", "HARIS", "MOHD FAIZAL", "SYAHMI", "ARIF"];
const MALAY_F = ["NURUL AINA", "SITI AISYAH", "NUR SYAFIQAH", "FARAH NADIA", "NUR IZZATI", "AISYAH HUMAIRA", "NURUL HUDA", "SITI NURHALIZA",
  "NABILA", "NUR ATIQAH", "AMIRA", "FATIN NABILAH", "NUR AIN", "SYAZWANI", "HANIS", "NAJWA", "ALYA MAISARAH", "NURFARAHIN", "DAYANA",
  "IZYAN", "SITI KHADIJAH", "NUR AMALINA", "AINUL MARDHIAH", "WAN NUR SYAHIRAH", "NOR AZIAH", "ROSNANI"];
const MALAY_FATHER = ["ABDULLAH", "ISMAIL", "AHMAD", "HASSAN", "HUSSIN", "IBRAHIM", "YUSOF", "OSMAN", "ABDUL RAHMAN", "ABDUL RAZAK", "KAMAL",
  "SALLEH", "HAMID", "MAHMUD", "ZAINAL", "ABDUL AZIZ", "ROSLI", "HASHIM", "JAMAL", "SULAIMAN", "MOKHTAR", "RAMLI", "SHAMSUDIN", "ABU BAKAR",
  "OMAR", "MOHD NOOR", "ZAKARIA", "ARIFFIN"];
const CN_SURNAME = ["TAN", "LIM", "LEE", "WONG", "NG", "CHONG", "CHAN", "ONG", "TEH", "GOH", "LOW", "YAP", "CHIN", "LAU", "HO", "KOH", "CHUA",
  "TEO", "LOH", "SIM", "FOO", "YEOH", "KHOO", "CHEAH", "LAI", "LIEW", "SOO", "TAY", "CHEW", "PANG", "CHOONG", "LEONG"];
const CN_GIVEN = ["WEI", "JIA", "XIN", "HUI", "MING", "KAI", "JUN", "YI", "LING", "MEI", "HAO", "ZHI", "XUAN", "YONG", "KEAT", "SIEW", "CHEE",
  "BOON", "KAH", "HOCK", "PEI", "SHAN", "WEN", "YEE", "LI", "QI", "YU", "EN", "JING", "KHAI", "SZE", "YAN", "HONG", "SENG"];
const CN_ENGLISH_M = ["JASON", "KELVIN", "DARREN", "ALVIN", "MARCUS", "RYAN", "BRANDON", "NICHOLAS", "JONATHAN", "ERIC", "SHAWN", "BENJAMIN"];
const CN_ENGLISH_F = ["JOANNE", "MICHELLE", "VIVIAN", "CRYSTAL", "RACHEL", "SHARON", "AMANDA", "JASMINE", "CHERYL", "NICOLE", "GRACE", "ELAINE"];
const IN_M = ["ARJUN", "KUMAR", "RAVI", "SURESH", "PRAKASH", "VIGNESH", "KARTHIK", "DINESH", "THINESH", "RAJESH", "SARAVANAN", "GANESH",
  "MUGILAN", "KISHORE", "NAVIN", "HARISH"];
const IN_F = ["PRIYA", "KAVITHA", "SHALINI", "DEVI", "NISHA", "THIVYA", "REVATHI", "SANGEETHA", "YAMUNA", "MALATHI", "KALAIVANI", "ANUSHA",
  "DHARSHINI", "LOGESWARI"];
const IN_FATHER = ["MUTHU", "SUBRAMANIAM", "KRISHNAN", "RAMAN", "RAJENDRAN", "GANESAN", "ARUMUGAM", "SELVARAJ", "NADARAJAH",
  "PALANIAPPAN", "VEERASAMY", "MANIAM", "GOVINDASAMY", "SUPPIAH"];
const OTHER_M = ["MARCUS", "JOSHUA", "AARON", "DANIEL", "RAYMOND", "GERALD", "SAMUEL", "ADRIAN"];
const OTHER_F = ["JOANNA", "CLARISSA", "MELISSA", "AUDREY", "VANESSA", "STEPHANIE", "CAROLINE", "BRENDA"];
const OTHER_SURNAME = ["DE SILVA", "ANAK JUGAH", "GOMEZ", "ANAK LIMBANG", "JOSEPH", "PEREIRA", "ANAK SAGING", "FERNANDEZ", "GOMES", "ANAK NYANDANG", "D'CRUZ", "MOJUNTIN"];

function personName(race, male, rng) {
  if (race === "Malay") return `${rng.pick(male ? MALAY_M : MALAY_F)} ${male ? "BIN" : "BINTI"} ${rng.pick(MALAY_FATHER)}`;
  if (race === "Indian") return `${rng.pick(male ? IN_M : IN_F)} ${male ? "A/L" : "A/P"} ${rng.pick(IN_FATHER)}`;
  if (race === "Chinese") {
    const core = `${rng.pick(CN_SURNAME)} ${rng.pick(CN_GIVEN)} ${rng.pick(CN_GIVEN)}`;
    return rng.chance(0.25) ? `${rng.pick(male ? CN_ENGLISH_M : CN_ENGLISH_F)} ${core}` : core;
  }
  return `${rng.pick(male ? OTHER_M : OTHER_F)} ${rng.pick(OTHER_SURNAME)}`;
}

const STREETS = ["Mawar", "Melati", "Kenanga", "Cempaka", "Seroja", "Teratai", "Dahlia", "Anggerik", "Bunga Raya", "Meranti", "Merbau",
  "Cengal", "Delima", "Intan", "Mutiara", "Permata", "Nilam", "Bayu", "Damai", "Harmoni", "Setia", "Bestari", "Indah", "Murni"];
const TAMANS = ["Taman Sri Muda", "Taman Desa Jaya", "Taman Bukit Indah", "Taman Universiti", "Taman Pelangi", "Taman Molek", "Taman Mutiara",
  "Taman Sri Putra", "Taman Bukit Mewah", "Taman Seri Mas", "Taman Desa Harmoni", "Taman Bunga Raya", "Taman Setia Jaya", "Taman Megah",
  "Taman Sentosa", "Taman Permai", "Bandar Baru", "Taman Damai Jaya"];

// -------------------------------------------------------------- the donors

const DONOR_COUNT = 520;
const LATE_JOINERS = 70; // register between Sep 2026 and Apr 2027

const BLOOD_TYPES = [["O+", 36], ["B+", 28], ["A+", 25], ["AB+", 7], ["O-", 1.6], ["A-", 1], ["B-", 0.8], ["AB-", 0.6]];

function makeDonors() {
  const donors = [];
  const usedIc = new Set(["123123123123"]);
  const usedNo = new Set(["BD-F462BC"]);
  const usedName = new Set(["CHOONG QIAN ER"]);
  for (let i = 0; i < DONOR_COUNT; i++) {
    const rng = R("donor:" + i);
    const state = rng.weighted(Object.entries(STATES).map(([name, s]) => [name, s.w]));
    const st = STATES[state];
    const [city, postcode, clat, clng] = rng.pick(st.cities);
    const race = rng.weighted(st.region === "PG" ? [["Chinese", 48], ["Malay", 38], ["Indian", 11], ["Other", 3]]
      : st.region === "JH" ? [["Malay", 55], ["Chinese", 35], ["Indian", 7], ["Other", 3]]
        : [["Malay", 56], ["Chinese", 27], ["Indian", 12], ["Other", 5]]);
    const male = rng.chance(0.58);
    const late = i >= DONOR_COUNT - LATE_JOINERS;
    const age = rng.weighted([[[18, 24], 26], [[25, 34], 30], [[35, 44], 22], [[45, 54], 14], [[55, 60], 6], [[61, 65], 2]]);
    const ageNow = rng.int(age[0], age[1]);
    // Born so that they are [ageNow] on 6 Dec 2026.
    const birth = addDays(myt(2026 - ageNow, 12, 6), -rng.int(1, 364));
    const b = parts(birth);
    let ic;
    do {
      const pb = rng.chance(0.78) ? st.ic : rng.pick(IC_CODES);
      const serial = rng.int(1, 999) * 10 + (male ? rng.pick([1, 3, 5, 7, 9]) : rng.pick([0, 2, 4, 6, 8]));
      ic = `${String(b.y % 100).padStart(2, "0")}${String(b.m).padStart(2, "0")}${String(b.d).padStart(2, "0")}${pb}${String(serial).padStart(4, "0")}`;
    } while (usedIc.has(ic));
    usedIc.add(ic);
    let bloodNo;
    let k = 0;
    do bloodNo = "BD-" + crypto.createHash("sha256").update(SEED + "bloodNo" + i + "-" + k++).digest("hex").slice(0, 6).toUpperCase();
    while (usedNo.has(bloodNo));
    usedNo.add(bloodNo);
    const weightKg = male ? rng.int(52, 98) : rng.weighted([[[45, 50], 18], [[51, 62], 55], [[63, 80], 27]]);
    const weight = Array.isArray(weightKg) ? rng.int(weightKg[0], weightKg[1]) : weightKg;
    const activity = late ? rng.weighted([["regular", 30], ["occasional", 50], ["rare", 20]])
      : rng.weighted([["regular", 42], ["occasional", 40], ["rare", 18]]);
    const joined = late
      ? addMin(myt(2026, 9, 1), rng.int(0, Math.floor((myt(2027, 4, 15) - myt(2026, 9, 1)) / 60000)))
      : addMin(myt(2023, 1, 10), rng.int(0, Math.floor((myt(2025, 11, 20) - myt(2023, 1, 10)) / 60000)));
    const mobilePrefix = rng.pick(["10", "11", "12", "13", "14", "16", "17", "18", "19"]);
    const mobile = `+60${mobilePrefix}${String(rng.int(0, mobilePrefix === "11" ? 99999999 : 9999999)).padStart(mobilePrefix === "11" ? 8 : 7, "0")}`;
    donors.push({
      id: makeId("donor:" + i, 28),
      i,
      fullName: (() => {
        let n;
        let tries = 0;
        do n = personName(race, male, rng);
        while (usedName.has(n) && ++tries < 200);
        if (usedName.has(n)) throw new Error("ran out of names");
        usedName.add(n);
        return n;
      })(),
      ic,
      bloodNo,
      dob: myt(b.y, b.m, b.d),
      male,
      weightKg: weight,
      bloodType: rng.weighted(BLOOD_TYPES),
      state, city, postcode, region: st.region,
      race,
      addressLine1: `${rng.int(1, 88)}, Jalan ${rng.pick(STREETS)} ${rng.int(1, 12)}${rng.chance(0.5) ? "/" + rng.int(1, 9) : ""}`,
      addressLine2: rng.pick(TAMANS),
      location: { lat: clat + rng.real(-0.03, 0.03), lng: clng + rng.real(-0.03, 0.03) },
      language: race === "Malay" && rng.chance(0.45) ? "ms" : "en",
      mobile,
      activity,
      joined,
      // Most had given blood before the records here begin.
      nextEligible: addDays(START, rng.int(-70, 60)),
      deferredUntil: undefined, // undefined: not deferred; null: for good
      reservedUntil: START,
      donations: 0,
      firstDonation: null,
      lastDonation: null,
    });
  }
  return donors;
}

// ---------------------------------------------------------------- the events

const SPECIAL = {
  "2026-02-21": { region: "KV", venue: "sunway", name: "Ramadan Blood Donation Night", night: true },
  "2026-03-28": { region: "PG", venue: "gurney", name: "Hari Raya Blood Donation Drive" },
  "2026-06-14": { region: "KV", venue: "pdn", name: "World Blood Donor Day 2026", big: true },
  "2026-08-29": { region: "KV", venue: "midvalley", name: "Kempen Derma Darah Merdeka 2026" },
  "2026-12-12": { region: "JH", venue: "southkey", name: "Year-End Blood Donation Drive" },
  "2026-12-19": { region: "KV", venue: "pavilion", name: "Christmas Blood Donation Drive" },
  "2027-01-09": { region: "KV", venue: "midvalley", name: "New Year Blood Donation Drive 2027" },
  "2027-01-30": { region: "PG", venue: "gurney", name: "Chinese New Year Blood Donation Drive" },
  "2027-02-03": { region: "JH", venue: "aeonbi", name: "Blood Donation Drive @ AEON Mall Bukit Indah" },
  "2027-02-20": { region: "KV", venue: "sunway", name: "Ramadan Blood Donation Night", night: true },
  // The user's own past donations (her account was made on 12 Apr 2026).
  "2026-04-25": { region: "JH", venue: "utm" },
  "2026-07-25": { region: "JH", venue: "southkey" },
};
const SKIP_DAYS = new Set(["2025-12-25", "2026-01-01", "2026-02-17", "2026-02-18", "2026-03-20", "2026-03-21", "2026-12-25", "2027-01-01",
  "2027-02-06", "2027-02-07", "2027-03-10", "2027-03-11"]);
const CANCELLED_EVENT_DAY = "2026-02-28";

const DESCRIPTIONS = [
  "Walk-ins are welcome, but booking helps us plan. Bring your MyKad, have a proper meal and drink plenty of water before you come. Every donor gets a free check of blood pressure and haemoglobin, and refreshments after donating.",
  "Join us to help keep hospital blood stocks up. Please eat beforehand, sleep well the night before and bring your MyKad or passport. Donors aged 17 need written consent from a parent or guardian.",
  "Our mobile blood donation team will be on site. Donating takes about 45 minutes from registration to refreshments. Bring your MyKad; first-time donors are very welcome.",
  "Every donation can help up to three patients. Please do not donate on an empty stomach, and avoid heavy exercise for the rest of the day. Free health screening for all donors.",
];
const NIGHT_DESCRIPTION = "A night drive after terawih prayers during Ramadan. Please break your fast with a proper meal and drink plenty of water before donating. Bring your MyKad.";

function eventName(v, rng) {
  if (v.type === "pdn") return "Program Derma Darah Bulanan — Pusat Darah Negara";
  if (v.type === "hospital") return `${v.short} Blood Donation Day`;
  if (v.type === "uni") return `${v.short} Blood Donation Campaign`;
  return rng.pick([`Blood Donation Drive @ ${v.short}`, `Kempen Derma Darah ${v.short}`, `Blood Donation Drive @ ${v.short}`]);
}

/**
 * Staff publish events in office hours: a time before 9 am moves to the day
 * before, from 9 am; one after 6 pm moves to 9 am the same day on. Always
 * earlier, so bookings made after the original time still come after it.
 */
function inOfficeHours(t) {
  const minute = Math.round((t - dayOf(t)) / 60000);
  if (minute < 9 * 60) return addMin(addDays(dayOf(t), -1), 9 * 60 + minute);
  if (minute >= 18 * 60) return addMin(dayOf(t), 9 * 60 + (minute - 18 * 60));
  return t;
}

function makeEvents() {
  const events = [];
  const lastUse = {};
  for (let t = START; t <= END; t = addDays(t, 1)) {
    const key = dayKey(t);
    const { y, m, d, dow } = parts(t);
    const rng = R("eventday:" + key);
    const special = SPECIAL[key];
    let include = !!special;
    if (!include && !SKIP_DAYS.has(key)) {
      const dense = t >= myt(2026, 12, 1) && t < myt(2027, 3, 1);
      if (dense) include = (dow === 6 && rng.chance(0.9)) || (dow === 0 && rng.chance(0.75)) || (dow === 3 && rng.chance(0.65));
      else if (t < myt(2026, 12, 1)) include = dow === 6 || (dow === 3 && rng.chance(0.1));
      else include = dow === 6 && rng.chance(0.9);
    }
    if (!include) continue;
    const region = special?.region ?? rng.weighted(t >= myt(2026, 12, 1)
      ? [["KV", 50], ["JH", 30], ["PG", 10], ["PK", 6], ["MN", 4]]
      : [["KV", 45], ["JH", 22], ["PG", 13], ["PK", 12], ["MN", 8]]);
    let venue;
    if (special?.venue) venue = venueByKey[special.venue];
    else {
      // A hospital blood bank on weekdays; elsewhere, the venue used least lately.
      const choices = VENUES[region].filter((v) => (dow === 3 ? v.type === "hospital" || v.type === "uni" : v.type !== "hospital"));
      venue = { ...rng.shuffle(choices).sort((a, b) => (lastUse[a.key] ?? 0) - (lastUse[b.key] ?? 0))[0], region };
    }
    lastUse[venue.key] = t.getTime();
    const night = !!special?.night;
    const [sh, sm, eh, em] = night ? [21, 30, 25, 0]
      : venue.type === "pdn" ? [8, 0, 17, 0]
        : venue.type === "hospital" ? [8, 30, 15, 30]
          : venue.type === "uni" ? [9, 0, 16, 0] : [10, 0, 17, 0];
    const start = myt(y, m, d, sh, sm);
    const end = myt(y, m, d, eh, em);
    // Drives from December 2026 on were published together as one schedule.
    const createdAt = start >= myt(2026, 12, 1)
      ? inOfficeHours(addMin(myt(2026, 11, 18, 9), rng.int(0, 16 * 24 * 60)))
      : addMin(addDays(dayOf(start), -rng.int(28, 60)), rng.int(9 * 60, 18 * 60));
    events.push({
      id: makeId("event:" + key + ":" + venue.key),
      key,
      region: venue.region ?? region,
      venue,
      name: special?.name ?? eventName(venue, rng),
      organizer: venue.org,
      description: night ? NIGHT_DESCRIPTION : rng.pick(DESCRIPTIONS),
      start,
      end,
      capacity: special?.big ? 250 : venue.cap,
      createdAt,
      createdBy: rng.chance(0.2) ? ME : staffFor(venue.region ?? region, rng),
      cancelled: key === CANCELLED_EVENT_DAY,
      big: !!special?.big,
    });
  }
  return events;
}

// ---------------------------------------------------------------- the appeals

// [hospital, blood type, urgency, units, created (MYT), deadline (MYT day), closed early after days]
const APPEALS = [
  ["hkl", "O+", "high", 20, [2025, 12, 8, 9, 10], [2025, 12, 18]],
  ["hsa", "B+", "critical", 15, [2025, 12, 22, 8, 40], [2025, 12, 29]],
  ["hpp", "A+", "normal", 12, [2026, 1, 12, 10, 5], [2026, 1, 26]],
  ["selayang", "O-", "critical", 4, [2026, 1, 28, 7, 55], [2026, 2, 4]],
  ["hrpb", "B+", "high", 10, [2026, 2, 16, 9, 30], [2026, 2, 26]],
  ["serdang", "AB+", "normal", 8, [2026, 3, 9, 11, 0], [2026, 3, 23]],
  ["hsi", "O+", "high", 15, [2026, 3, 30, 8, 20], [2026, 4, 9]],
  ["htar", "A+", "high", 12, [2026, 4, 20, 9, 45], [2026, 4, 30], 5],
  ["hkl", "B+", "normal", 15, [2026, 5, 11, 10, 15], [2026, 5, 25]],
  ["hmelaka", "O+", "high", 10, [2026, 6, 1, 8, 50], [2026, 6, 11]],
  ["hpp", "O+", "critical", 14, [2026, 6, 22, 7, 30], [2026, 6, 29]],
  ["hsa", "A+", "normal", 10, [2026, 7, 13, 9, 0], [2026, 7, 27]],
  ["hkl", "AB-", "critical", 3, [2026, 8, 3, 8, 0], [2026, 8, 10]],
  ["hrpb", "O+", "high", 12, [2026, 8, 24, 9, 20], [2026, 9, 3]],
  ["htj", "B+", "normal", 8, [2026, 9, 7, 10, 30], [2026, 9, 21]],
  ["serdang", "O+", "critical", 18, [2026, 9, 28, 7, 45], [2026, 10, 5]],
  ["hpp", "B+", "high", 10, [2026, 10, 12, 9, 5], [2026, 10, 22], 6],
  ["hsa", "B+", "high", 8, [2026, 10, 23, 14, 0], [2026, 10, 31]], // the user pledges and donates
  ["hkl", "A+", "high", 15, [2026, 11, 9, 9, 40], [2026, 11, 21]],
  ["hsi", "O+", "normal", 12, [2026, 11, 20, 10, 10], [2026, 12, 4]],
  ["hkl", "O+", "critical", 25, [2026, 11, 30, 8, 15], [2026, 12, 20]],
  ["hsa", "A+", "high", 12, [2026, 12, 2, 9, 25], [2027, 1, 8]],
  ["hpp", "B+", "normal", 10, [2026, 12, 4, 11, 0], [2027, 1, 15]],
  ["selayang", "O-", "critical", 5, [2026, 12, 5, 8, 5], [2026, 12, 31]],
  ["serdang", "O+", "high", 20, [2026, 12, 21, 9, 30], [2027, 1, 18]],
  ["hsa", "B+", "high", 30, [2027, 1, 5, 9, 0], [2027, 2, 12]], // open when the user can give again (22 Jan)
  ["hkl", "A+", "high", 20, [2027, 1, 12, 9, 50], [2027, 2, 10]],
  ["hrpb", "O+", "critical", 15, [2027, 1, 18, 8, 30], [2027, 2, 1]],
  ["hsi", "O+", "high", 18, [2027, 1, 25, 10, 20], [2027, 2, 19]],
  ["serdang", "B+", "normal", 12, [2027, 2, 1, 9, 0], [2027, 2, 26]],
  ["hkl", "AB+", "normal", 10, [2027, 2, 8, 10, 0], [2027, 2, 28]],
  ["hsi", "O+", "high", 15, [2027, 2, 17, 9, 15], [2027, 3, 5]],
  ["hpp", "A+", "high", 12, [2027, 2, 24, 9, 40], [2027, 3, 12]],
];
const ME_APPEAL = 17;

function appealDescription(a, h) {
  if (a.urgency === "critical") {
    return `${h.name}'s ${a.bloodType} red cell stock is below one day's supply after several emergency cases. Please come to the blood bank (open 8 am – 5 pm daily, walk-ins welcome) as soon as you can.`;
  }
  if (a.urgency === "high") {
    return `${a.bloodType} stock at ${h.name} is running low with surgeries scheduled this week. Donate at the blood bank, 8 am – 5 pm daily. Please bring your MyKad.`;
  }
  return `${h.name} is building up its ${a.bloodType} stock ahead of the coming weeks. Donors can give at the blood bank on any weekday, 8 am – 5 pm.`;
}

function makeAppeals() {
  return APPEALS.map(([hk, bloodType, urgency, unitsNeeded, c, e, closeAfter], i) => {
    const h = HOSPITALS[hk];
    const rng = R("appeal:" + i);
    const createdAt = myt(...c);
    const a = {
      i, id: makeId("appeal:" + i), hospital: h, bloodType, compatible: COMPATIBLE[bloodType], urgency, unitsNeeded,
      createdAt, expiredAt: myt(e[0], e[1], e[2], 23, 59), createdBy: staffFor(h.region, rng),
      closedAt: closeAfter ? addMin(dayOf(addDays(createdAt, closeAfter)), rng.int(10 * 60, 16 * 60)) : null,
      pledges: [], collected: [], fulfilledAt: null,
    };
    a.description = appealDescription(a, h);
    return a;
  });
}

// --------------------------------------------------------------- simulation

const ACTIVITY = { regular: 0.75, occasional: 0.34, rare: 0.1 };
// More donors use the app as it becomes known: from 0.6x in Dec 2025 to 1.4x by Dec 2026.
const uptake = (t) => 0.6 + 0.8 * Math.min(1, Math.max(0, (t - START) / (myt(2026, 12, 1) - START)));

function simulate() {
  const donors = makeDonors();
  const events = makeEvents();
  const appeals = makeAppeals();
  const me = {
    id: ME, fullName: "CHOONG QIAN ER", bloodType: "B+", region: "JH", weightKg: null, scripted: true,
    location: { lat: 1.5341, lng: 103.6816 }, joined: myt(2026, 4, 12, 15, 2),
  };

  const bookings = []; // {id, userId, eventId, bookedAt, cancelledAt, attendedAt}
  const checkIns = []; // {id, eventId, userId, at, by, booked}
  const records = []; // donation records
  const deferrals = [];

  const eligible = (d, day) => {
    if (d.joined > day) return false;
    const age = ageOn(d.dob, day);
    if (age < 18 || age > 65 || (age > 60 && d.donations === 0)) return false;
    if (d.weightKg < 45) return false;
    if (d.deferredUntil === null) return false;
    if (d.deferredUntil && dayOf(d.deferredUntil) > day) return false;
    if (d.reservedUntil > day) return false;
    return dayOf(d.nextEligible) <= day;
  };

  const donate = (d, { at, by, eventId, eventName, location, appealId, venueType }, rng) => {
    const component = !!eventId && d.male && d.weightKg >= 60 && (venueType === "hospital" || venueType === "pdn") && rng.chance(0.15);
    const donationType = component ? "component" : "whole_blood";
    const rec = {
      id: makeId("rec:" + d.id + ":" + at.getTime()),
      userId: d.id, eventId, eventName, location, appealId: appealId ?? null,
      bloodType: d.bloodType, volumeMl: d.weightKg !== null && d.weightKg <= 50 ? 350 : 450, donationType,
      donationDate: at, createdAt: addMin(at, rng.int(2, 9)), recordedBy: by,
      nextEligibleDate: addDays(at, component ? 14 : 90),
      notes: d.donations === 0 && d.firstDonation === null && rng.chance(0.5) ? "First-time donor."
        : rng.chance(0.03) ? "Felt light-headed after donating; rested 15 minutes with fluids before leaving." : null,
      status: "active",
    };
    records.push(rec);
    if (!d.scripted) {
      d.nextEligible = rec.nextEligibleDate;
      d.donations++;
      d.firstDonation ??= at;
      d.lastDonation = at;
    }
    return rec;
  };

  const DEFERRALS = [
    ["low_haemoglobin", 50, 90], ["blood_pressure", 18, 14], ["unwell", 14, 14], ["medication", 6, 30],
    ["recent_travel", 6, 120], ["recent_procedure", 6, 180],
  ];
  const defer = (d, { at, by, eventId, appealId }, rng) => {
    const reason = rng.weighted(DEFERRALS.map(([r, w]) => [r, r === "low_haemoglobin" && !d.male ? w * 2 : w]));
    const days = DEFERRALS.find(([r]) => r === reason)[2];
    const notes = reason === "low_haemoglobin" ? `Hb ${(d.male ? rng.real(11.6, 13.4) : rng.real(10.8, 12.4)).toFixed(1)} g/dL.`
      : reason === "blood_pressure" ? `BP ${rng.int(162, 182)}/${rng.int(101, 112)} mmHg.`
        : reason === "unwell" ? rng.pick(["Fever and cough this week.", "Recovering from dengue fever.", "Sore throat, on antibiotics."])
          : reason === "recent_travel" ? rng.pick(["Returned from Indonesia (Papua) last month.", "Travelled to India three weeks ago."])
            : reason === "recent_procedure" ? rng.pick(["New tattoo two months ago.", "Dental surgery last week."])
              : rng.pick(["On antibiotics for a skin infection.", "Started blood pressure medication recently."]);
    const forGood = reason === "medication" && rng.chance(0.15);
    const def = {
      id: makeId("def:" + d.id + ":" + at.getTime()),
      userId: d.id, eventId: eventId ?? "", appealId: appealId ?? null, reason,
      notes: forGood ? "Long-term anticoagulant therapy." : notes,
      deferredUntil: forGood ? null : dayOf(addDays(at, days)), createdAt: at, recordedBy: by, status: "active",
    };
    deferrals.push(def);
    d.deferredUntil = def.deferredUntil;
    return def;
  };

  const byDay = {};
  for (const e of events) (byDay[e.key] ??= []).push(e);

  for (let day = START; day <= END; day = addDays(day, 1)) {
    const key = dayKey(day);

    // The user's own pledge and donation for the October appeal.
    const meAppeal = appeals[ME_APPEAL];
    if (key === "2026-10-23") meAppeal.pledges.push({ donor: me, plannedDate: myt(2026, 10, 24), pledgedAt: myt(2026, 10, 23, 21, 12) });
    if (key === "2026-10-24") {
      const rng = R("me:appeal");
      meAppeal.collected.push(donate(me, { at: myt(2026, 10, 24, 10, 41), by: staffFor("JH", rng), eventId: "", eventName: meAppeal.hospital.name, location: meAppeal.hospital.address, appealId: meAppeal.id }, rng));
      if (meAppeal.collected.length >= meAppeal.unitsNeeded) meAppeal.fulfilledAt = myt(2026, 10, 24, 10, 41);
    }

    // --- appeals: pledges and donations at the hospital blood bank
    for (const a of appeals) {
      const open = day >= dayOf(a.createdAt) && day <= dayOf(a.expiredAt);
      if (!open) continue;
      const rng = R(`appealday:${a.i}:${key}`);
      const isClosed = (t) => a.closedAt && t >= a.closedAt;
      const full = () => a.collected.length >= a.unitsNeeded;

      // Donations planned for today.
      for (const p of a.pledges.filter((x) => dayKey(x.plannedDate) === key)) {
        const d = p.donor;
        d.reservedUntil = START;
        if (d.scripted) continue;
        if (full() || isClosed(addMin(day, 10 * 60)) || !rng.chance(0.82)) continue;
        if (!eligible(d, day)) continue;
        const at = addMin(day, rng.int(9 * 60, 16 * 60 + 30));
        const ctx = { at, by: staffFor(a.hospital.region, rng), eventId: "", eventName: a.hospital.name, location: a.hospital.address, appealId: a.id };
        if (rng.chance(0.05)) defer(d, ctx, rng);
        else {
          a.collected.push(donate(d, ctx, rng));
          if (full()) a.fulfilledAt = at;
        }
      }
      // A few donors walk in for the appeal without pledging.
      if (!full() && !isClosed(addMin(day, 12 * 60)) && rng.chance(a.urgency === "critical" ? 0.6 : a.urgency === "high" ? 0.35 : 0.15)) {
        const d = rng.shuffle(donors).find((x) => x.region === a.hospital.region && a.compatible.includes(x.bloodType) && eligible(x, day)
          && !a.pledges.some((p) => p.donor === x));
        if (d) {
          const at = addMin(day, rng.int(9 * 60, 16 * 60 + 30));
          a.collected.push(donate(d, { at, by: staffFor(a.hospital.region, rng), eventId: "", eventName: a.hospital.name, location: a.hospital.address, appealId: a.id }, rng));
          if (full()) a.fulfilledAt = at;
        }
      }
      // New pledges, while the appeal still needs donors.
      const outstanding = a.pledges.filter((p) => p.plannedDate >= day).length;
      if (full() || isClosed(addMin(day, 20 * 60)) || a.collected.length + outstanding >= a.unitsNeeded * 1.3) continue;
      const want = Math.round((a.urgency === "critical" ? 2.6 : a.urgency === "high" ? 1.8 : 1.2) * rng.real(0.4, 1.5));
      const pool = rng.shuffle(donors.filter((x) => x.region === a.hospital.region && a.compatible.includes(x.bloodType)
        && !a.pledges.some((p) => p.donor === x)));
      let made = 0;
      for (const d of pool) {
        if (made >= want) break;
        const plannedDay = dayOf(addDays(day, rng.int(1, 4)));
        if (plannedDay > dayOf(a.expiredAt) || !eligible(d, plannedDay) || d.reservedUntil > day) continue;
        const firstMinute = dayKey(a.createdAt) === key ? Math.ceil((a.createdAt - day) / 60000) + 20 : 8 * 60;
        if (firstMinute > 22 * 60) break;
        const pledgedAt = addMin(day, rng.int(firstMinute, 22 * 60 + 30));
        if (isClosed(pledgedAt)) break;
        a.pledges.push({ donor: d, plannedDate: plannedDay, pledgedAt });
        d.reservedUntil = addDays(plannedDay, 1);
        made++;
      }
    }

    // --- the day's donation drives
    for (const e of byDay[key] ?? []) {
      const rng = R("turnout:" + e.id);
      const duration = (e.end - e.start) / 60000;
      const nearby = donors.filter((x) => x.region === e.region || (e.region === "MN" && x.region === "KV" && rng.chance(0.08))
        || (e.region === "KV" && x.region === "MN" && rng.chance(0.25)));
      let arrivals = 0;
      const cap = e.capacity ?? 200;
      const comers = [];
      for (const d of rng.shuffle(nearby)) {
        if (!eligible(d, day)) continue;
        const age = ageOn(d.dob, day);
        const fit = e.venue.type === "uni" ? (age <= 26 ? 1.6 : 0.35) : e.venue.type === "hospital" ? 0.55 : e.big ? 1.5 : 1;
        if (!rng.chance(Math.min(0.97, ACTIVITY[d.activity] * fit * uptake(day)))) continue;
        comers.push(d);
      }
      // The user, at the three drives she gave blood at.
      if (["2026-04-25", "2026-07-25"].includes(key)) comers.unshift(me);
      for (const d of comers) {
        const r2 = R("visit:" + e.id + ":" + d.id);
        // Booking in the app catches on as more donors use it.
        const bookShare = (e.venue.type === "hospital" ? 0.45 : e.venue.type === "uni" ? 0.55 : 0.72) + (e.start >= myt(2026, 12, 1) ? 0.15 : 0);
        const booksAhead = d.scripted || r2.chance(bookShare);
        let booking = null;
        if (booksAhead) {
          const lead = r2.weighted([[[0.3, 3], 15], [[3, 14], 30], [[14, 45], 35], [[45, 110], 20]]);
          let bookedAt = addMin(e.start, -Math.round(r2.real(lead[0], lead[1]) * 24 * 60));
          if (d.scripted) bookedAt = addMin(e.start, -r2.int(3, 9) * 24 * 60 - r2.int(0, 600));
          const earliest = new Date(Math.max(e.createdAt.getTime() + 2 * 3600000, d.joined.getTime() + 3600000));
          if (bookedAt < earliest) bookedAt = addMin(earliest, r2.int(10, 300));
          if (bookedAt < addMin(e.start, -60)) {
            booking = { id: `${d.id}_${e.id}`, userId: d.id, eventId: e.id, bookedAt, cancelledAt: null, attendedAt: null };
            bookings.push(booking);
          }
        }
        if (e.cancelled) continue;
        if (booking && !d.scripted) {
          if (r2.chance(0.06)) {
            booking.cancelledAt = new Date(booking.bookedAt.getTime() + r2.f() * (e.start - booking.bookedAt));
            continue;
          }
          if (r2.chance(0.09)) continue; // did not turn up
        }
        if (arrivals >= cap) continue;
        arrivals++;
        const by = d.scripted ? staffFor(e.region, r2) : staffFor(e.region, r2);
        const at = addMin(e.start, r2.int(0, Math.max(30, duration - 50)));
        checkIns.push({ id: `${e.id}_${d.id}`, eventId: e.id, userId: d.id, at, by, booked: !!booking });
        const ctx = { at: addMin(at, r2.int(20, 45)), by, eventId: e.id, eventName: e.name, location: e.venue.name, venueType: e.venue.type };
        if (!d.scripted && r2.chance(0.07)) defer(d, { ...ctx, at: addMin(at, r2.int(8, 15)) }, r2);
        else {
          const rec = donate(d, ctx, r2);
          if (booking) booking.attendedAt = addMin(rec.createdAt, 0);
        }
      }
    }
  }

  // The user's booking for an early-February drive near home.
  const meEvent = events.find((e) => e.key === "2027-02-03");
  bookings.push({ id: `${ME}_${meEvent.id}`, userId: ME, eventId: meEvent.id, bookedAt: addMin(meEvent.createdAt, 26 * 60 + 37), cancelledAt: null, attendedAt: null });

  return { donors, me, events, appeals, bookings, checkIns, records, deferrals };
}

// --------------------------------------------- documents, as of a moment

function buildDocs(world, now) {
  const { donors, me, events, appeals, bookings, checkIns, records, deferrals } = world;
  const docs = new Map(); // path -> data
  const put = (p, data) => docs.set(p, { demo: true, ...data });
  const happened = (t) => t && t <= now;

  for (const s of STAFF) {
    put(`admins/${s.id}`, { fullName: s.fullName, email: s.email, role: "admin", active: true, createdBy: ME, createdAt: myt(2026, 4, 15, 10, 0) });
  }

  // Corrections: a few records entered twice and cancelled, a few with the volume fixed.
  const pastRecords = records.filter((r) => r.donationDate < CORRECTIONS_BEFORE && r.userId !== ME && r.eventId);
  const rngC = R("corrections");
  const duplicates = new Set(rngC.shuffle(pastRecords).slice(0, 4).map((r) => r.id));
  const edited = new Set(rngC.shuffle(pastRecords.filter((r) => !duplicates.has(r.id) && r.volumeMl === 450)).slice(0, 4).map((r) => r.id));

  const donorById = new Map(donors.map((d) => [d.id, d]));
  const confirmBy = new Map(); // userId -> {at, by}
  for (const r of records) {
    if (!confirmBy.has(r.userId)) confirmBy.set(r.userId, { at: addDays(r.donationDate, 2), by: r.recordedBy });
  }

  for (const d of donors) {
    if (!happened(d.joined)) continue;
    const consentAt = d.joined >= myt(2026, 11, 11) ? d.joined : addMin(myt(2026, 11, 11, 9), R("consent:" + d.id).int(0, 20 * 24 * 60));
    const c = confirmBy.get(d.id);
    put(`users/${d.id}`, {
      fullName: d.fullName, idType: "ic", icPassport: d.ic, passportCountry: null, bloodNo: d.bloodNo,
      dateOfBirth: d.dob, weightKg: d.weightKg, bloodType: d.bloodType,
      ...(c && happened(c.at) ? { bloodTypeConfirmed: true, bloodTypeConfirmedBy: c.by, bloodTypeConfirmedAt: c.at } : {}),
      addressLine1: d.addressLine1, addressLine2: d.addressLine2, postcode: d.postcode, city: d.city, state: d.state,
      mobile: d.mobile, race: d.race, profileCompleted: true, profileImageUrl: null,
      location: { __geo: d.location }, language: d.language, fcmToken: null,
      privacyConsentVersion: happened(consentAt) ? "2026-11-11" : null, privacyConsentAt: happened(consentAt) ? consentAt : null,
      createdAt: d.joined,
    });
    put(`identities/ic_${d.ic}`, { userId: d.id, createdAt: d.joined });
  }

  for (const e of events) {
    if (!happened(e.createdAt)) continue;
    put(`events/${e.id}`, {
      name: e.name, organizer: e.organizer, description: e.description, location: { __geo: { lat: e.venue.lat, lng: e.venue.lng } },
      locationName: e.venue.name, address: e.venue.address, startTime: e.start, endTime: e.end, maxCapacity: e.capacity,
      currentBookings: 0, // counted below
      status: e.cancelled ? "cancelled" : "upcoming", createdBy: e.createdBy, createdAt: e.createdAt,
    });
  }

  for (const b of bookings) {
    if (!happened(b.bookedAt)) continue;
    put(`bookings/${b.id}`, {
      userId: b.userId, eventId: b.eventId, status: happened(b.cancelledAt) ? "cancelled" : "booked", bookedAt: b.bookedAt,
      ...(happened(b.attendedAt) ? { attendedAt: b.attendedAt } : {}),
    });
  }

  for (const c of checkIns) {
    if (!happened(c.at)) continue;
    put(`checkIns/${c.id}`, { eventId: c.eventId, userId: c.userId, checkedInBy: c.by, checkedInAt: c.at, booked: c.booked });
  }

  for (const r of records) {
    if (!happened(r.createdAt)) continue;
    const base = {
      userId: r.userId, eventId: r.eventId, bloodType: r.bloodType, volumeMl: r.volumeMl, donationDate: r.donationDate,
      location: r.location, eventName: r.eventName, donationType: r.donationType, nextEligibleDate: r.nextEligibleDate,
      notes: r.notes, recordedBy: r.recordedBy, createdAt: r.createdAt, status: "active",
      ...(r.appealId ? { appealId: r.appealId } : {}),
    };
    put(`donationRecords/${r.id}`, base);
    put(`donationRecords/${r.id}/history/${makeId("hist:" + r.id)}`, { action: "created", by: r.recordedBy, at: r.createdAt });
    if (edited.has(r.id)) {
      const at = addMin(r.createdAt, 26 * 60 + R("edit:" + r.id).int(0, 600));
      Object.assign(docs.get(`donationRecords/${r.id}`), { volumeMl: 350, updatedBy: r.recordedBy, updatedAt: at });
      put(`donationRecords/${r.id}/history/${makeId("hist2:" + r.id)}`, {
        action: "edited", by: r.recordedBy, at, reason: "Bag weighed at the blood bank: 350 ml was collected, not 450 ml.",
        changes: { volumeMl: { from: 450, to: 350 } },
      });
    }
    if (duplicates.has(r.id)) {
      const dupId = makeId("dup:" + r.id);
      const createdAt = addMin(r.createdAt, 3);
      const cancelledAt = addMin(createdAt, 40 + R("dup:" + r.id).int(0, 200));
      put(`donationRecords/${dupId}`, {
        ...base, createdAt, status: "cancelled", cancelReason: "Duplicate entry: the same donation was recorded twice.",
        cancelledBy: r.recordedBy, cancelledAt,
      });
      put(`donationRecords/${dupId}/history/${makeId("hist:" + dupId)}`, { action: "created", by: r.recordedBy, at: createdAt });
      put(`donationRecords/${dupId}/history/${makeId("hist3:" + dupId)}`, {
        action: "cancelled", by: r.recordedBy, at: cancelledAt, reason: "Duplicate entry: the same donation was recorded twice.",
      });
    }
  }

  for (const f of deferrals) {
    if (!happened(f.createdAt)) continue;
    put(`deferrals/${f.id}`, {
      userId: f.userId, reason: f.reason, notes: f.notes, deferredUntil: f.deferredUntil, eventId: f.eventId,
      ...(f.appealId ? { appealId: f.appealId } : {}), recordedBy: f.recordedBy, createdAt: f.createdAt, status: "active",
    });
  }

  for (const a of appeals) {
    if (!happened(a.createdAt)) continue;
    const closed = happened(a.closedAt);
    put(`emergencyAppeals/${a.id}`, {
      bloodType: a.bloodType, compatibleBloodTypes: a.compatible, hospital: a.hospital.name, hospitalAddress: a.hospital.address,
      hospitalLocation: { __geo: { lat: a.hospital.lat, lng: a.hospital.lng } }, unitsNeeded: a.unitsNeeded,
      unitsCollected: 0, pledgeCount: 0, // counted below
      urgency: a.urgency, description: a.description, expiredAt: a.expiredAt, status: closed ? "closed" : "active",
      createdBy: a.createdBy, createdAt: a.createdAt, closedAt: closed ? a.closedAt : null, closedBy: closed ? a.createdBy : null,
    });
    for (const p of a.pledges) {
      if (!happened(p.pledgedAt)) continue;
      put(`emergencyAppeals/${a.id}/pledges/${p.donor.id}`, {
        userId: p.donor.id, fullName: p.donor.fullName, bloodType: p.donor.bloodType, plannedDate: p.plannedDate, pledgedAt: p.pledgedAt,
      });
    }
  }

  // --- the user's own notifications
  const notify = (key, at, message) => {
    if (!happened(at)) return;
    const id = makeId("notif:" + key);
    put(`notifications/${id}`, { ...message, createdAt: at });
    put(`users/${ME}/notifications/${id}`, { read: at < addDays(now, -3), receivedAt: at });
  };
  const when = (e, lang) => {
    const tag = lang === "ms" ? "ms-MY" : "en-GB";
    const zone = "Asia/Kuala_Lumpur";
    const dayText = e.start.toLocaleDateString(tag, { timeZone: zone, weekday: "short", day: "numeric", month: "short" }).replace(/,/g, "");
    const time = (t) => t.toLocaleTimeString(tag, { timeZone: zone, hour: "2-digit", minute: "2-digit", hour12: false });
    return `${dayText}, ${time(e.start)}–${time(e.end)}`;
  };
  for (const e of events) {
    if (e.createdAt < me.joined || distanceKm(me.location, e.venue) > 50) continue;
    notify("event:" + e.id, addMin(e.createdAt, 1), {
      title: e.name,
      body: `New blood donation event on ${when(e, "en")} at ${e.venue.name}. ${e.organizer} is hosting.`,
      titleMs: e.name,
      bodyMs: `Acara derma darah baharu pada ${when(e, "ms")} di ${e.venue.name}. ${e.organizer} menganjurkan.`,
      type: "event", relatedId: e.id, priority: "normal", targetBloodTypes: null,
    });
  }
  for (const r of records.filter((x) => x.userId === ME)) {
    notify("donation:" + r.id, addMin(r.createdAt, 1), {
      title: "Donation Recorded Successfully",
      body: `${r.bloodType} · ${r.volumeMl} ml at ${r.eventName}. Thank you for your donation!`,
      titleMs: "Derma Darah Berjaya Direkodkan",
      bodyMs: `${r.bloodType} · ${r.volumeMl} ml di ${r.eventName}. Terima kasih atas derma anda!`,
      type: "donation_recorded", relatedId: r.id, priority: "normal", targetBloodTypes: null,
    });
  }
  const ma = appeals[ME_APPEAL];
  notify("appeal:" + ma.id, addMin(ma.createdAt, 1), {
    title: `Urgent: ${ma.bloodType} Blood Needed`,
    body: `${ma.hospital.name} is short of ${ma.bloodType} blood and needs ${ma.unitsNeeded} donors. Your blood type can help.`,
    titleMs: `Segera: Darah ${ma.bloodType} Diperlukan`,
    bodyMs: `${ma.hospital.name} kekurangan darah ${ma.bloodType} dan memerlukan ${ma.unitsNeeded} penderma. Jenis darah anda boleh membantu.`,
    type: "emergency", relatedId: ma.id, priority: "high", targetBloodTypes: ma.compatible,
  });
  if (ma.fulfilledAt) {
    notify("fulfilled:" + ma.id, addMin(ma.fulfilledAt, 2), {
      title: `${ma.bloodType} appeal fulfilled`,
      body: `${ma.hospital.name} has received all the ${ma.bloodType} donations it asked for. Thank you for answering the appeal.`,
      titleMs: `Rayuan ${ma.bloodType} dipenuhi`,
      bodyMs: `${ma.hospital.name} telah menerima semua derma ${ma.bloodType} yang diperlukan. Terima kasih kerana menyahut rayuan.`,
      type: "emergency_fulfilled", relatedId: ma.id, priority: "normal", targetBloodTypes: null,
    });
  }

  // The lab confirms the user's blood type after her first donation.
  const mc = confirmBy.get(ME);
  const meUpdate = mc && happened(mc.at) ? { bloodTypeConfirmed: true, bloodTypeConfirmedBy: mc.by, bloodTypeConfirmedAt: mc.at } : null;

  return { docs, meUpdate, donorById };
}

// ------------------------------------------------------------ Firestore I/O

function initAdmin() {
  const saPath = path.join(__dirname, "..", "serviceAccount.json");
  if (!fs.existsSync(saPath)) throw new Error("serviceAccount.json is missing (see the top of this file).");
  admin.initializeApp({ credential: admin.credential.cert(require(saPath)), projectId: PROJECT_ID });
  return admin.firestore();
}

function toFirestore(v) {
  if (v instanceof Date) return admin.firestore.Timestamp.fromDate(v);
  if (Array.isArray(v)) return v.map(toFirestore);
  if (v && typeof v === "object") {
    if (v.__geo) return new admin.firestore.GeoPoint(v.__geo.lat, v.__geo.lng);
    return Object.fromEntries(Object.entries(v).map(([k, x]) => [k, toFirestore(x)]));
  }
  return v;
}

async function readExisting(db) {
  const existing = new Map(); // path -> data
  const add = (snap) => snap.docs.forEach((d) => existing.set(d.ref.path, d.data()));
  let reads = 0;
  for (const c of ["admins", "users", "identities", "events", "bookings", "checkIns", "donationRecords", "deferrals", "emergencyAppeals", "notifications"]) {
    const snap = await db.collection(c).get();
    reads += snap.size || 1;
    add(snap);
  }
  const pledges = await db.collectionGroup("pledges").get();
  reads += pledges.size || 1;
  add(pledges);
  const mine = await db.collection(`users/${ME}/notifications`).get();
  reads += mine.size || 1;
  add(mine);
  return { existing, reads };
}

/** What to create, and which time-moving fields to update, so Firestore matches [docs]. */
function plan(docs, existing, meUpdate) {
  const creates = [];
  const updates = [];
  for (const [p, data] of docs) {
    // A record's history goes in with the record.
    const m = p.match(/^donationRecords\/([^/]+)\/history\//);
    if (m) {
      if (!existing.has(`donationRecords/${m[1]}`)) creates.push([p, data]);
      continue;
    }
    const cur = existing.get(p);
    if (!cur) {
      creates.push([p, data]);
      continue;
    }
    if (!cur.demo) continue; // never touch the user's own data here
    const u = {};
    if (p.startsWith("bookings/")) {
      if (cur.status === "booked" && !cur.attendedAt && data.attendedAt) u.attendedAt = data.attendedAt;
      if (cur.status === "booked" && !cur.attendedAt && data.status === "cancelled") u.status = "cancelled";
    } else if (p.startsWith("emergencyAppeals/") && !p.includes("/pledges/")) {
      if (cur.status === "active" && data.status === "closed") Object.assign(u, { status: "closed", closedAt: data.closedAt, closedBy: data.closedBy });
    } else if (p.startsWith("users/") && !p.includes("/notifications/")) {
      if (data.bloodTypeConfirmed && cur.bloodTypeConfirmed !== true) {
        Object.assign(u, { bloodTypeConfirmed: true, bloodTypeConfirmedBy: data.bloodTypeConfirmedBy, bloodTypeConfirmedAt: data.bloodTypeConfirmedAt });
      }
      if (data.privacyConsentAt && !cur.privacyConsentAt) Object.assign(u, { privacyConsentVersion: data.privacyConsentVersion, privacyConsentAt: data.privacyConsentAt });
    }
    if (Object.keys(u).length) updates.push([p, u]);
  }
  const meCur = existing.get(`users/${ME}`);
  if (meUpdate && meCur && meCur.bloodTypeConfirmed !== true) updates.push([`users/${ME}`, meUpdate]);

  // Counts follow what will be stored, the user's own bookings and pledges included.
  const final = new Map(existing);
  for (const [p, d] of creates) final.set(p, d);
  for (const [p, u] of updates) final.set(p, { ...final.get(p), ...u });
  const booked = {};
  const collected = {};
  const pledged = {};
  for (const [p, d] of final) {
    if (p.startsWith("bookings/") && d.status === "booked") booked[d.eventId] = (booked[d.eventId] ?? 0) + 1;
    if (p.match(/^donationRecords\/[^/]+$/) && d.appealId && d.status !== "cancelled") collected[d.appealId] = (collected[d.appealId] ?? 0) + 1;
    const pm = p.match(/^emergencyAppeals\/([^/]+)\/pledges\//);
    if (pm) pledged[pm[1]] = (pledged[pm[1]] ?? 0) + 1;
  }
  const setCount = (p, field, value) => {
    const created = creates.find(([cp]) => cp === p);
    if (created) created[1][field] = value;
    else if (existing.get(p)?.demo && (existing.get(p)[field] ?? 0) !== value) {
      const up = updates.find(([up2]) => up2 === p);
      if (up) up[1][field] = value;
      else updates.push([p, { [field]: value }]);
    }
  };
  for (const [p] of final) {
    if (!final.get(p)?.demo) continue;
    const em = p.match(/^events\/([^/]+)$/);
    if (em) setCount(p, "currentBookings", booked[em[1]] ?? 0);
    const am = p.match(/^emergencyAppeals\/([^/]+)$/);
    if (am) {
      setCount(p, "unitsCollected", collected[am[1]] ?? 0);
      setCount(p, "pledgeCount", pledged[am[1]] ?? 0);
    }
  }
  return { creates, updates };
}

async function commit(db, ops) {
  for (let i = 0; i < ops.length; i += 450) {
    const batch = db.batch();
    for (const op of ops.slice(i, i + 450)) {
      const ref = db.doc(op.path);
      if (op.kind === "set") batch.set(ref, toFirestore(op.data));
      else if (op.kind === "update") batch.update(ref, toFirestore(op.data));
      else batch.delete(ref);
    }
    await batch.commit();
    process.stdout.write(`  ${Math.min(i + 450, ops.length)} / ${ops.length}\r`);
  }
  process.stdout.write("\n");
}

// ------------------------------------------------------------------ report

const fmt = (t) => (t ? dayKey(t) : "—");

function report(world, docs, creates, updates, reads) {
  const byCol = {};
  for (const [p] of creates) {
    const col = p.split("/").filter((_, i) => i % 2 === 0).join("/");
    byCol[col] = (byCol[col] ?? 0) + 1;
  }
  console.log(`\nAs of ${NOW.toISOString()} (Malaysia ${dayKey(NOW)})`);
  console.log(`Reads to compare with Firestore: ${reads}`);
  console.log(`\nNew documents (${creates.length}):`);
  for (const [c, n] of Object.entries(byCol).sort()) console.log(`  ${c.padEnd(42)} ${n}`);
  const updBy = {};
  for (const [p, u] of updates) {
    const k = p.split("/")[0] + ": " + Object.keys(u).join(", ");
    updBy[k] = (updBy[k] ?? 0) + 1;
  }
  console.log(`\nUpdated documents (${updates.length}):`);
  for (const [k, n] of Object.entries(updBy)) console.log(`  ${k.padEnd(60)} ${n}`);
  console.log(`\nWrites in all: ${creates.length + updates.length} (Spark allows 20,000 a day)`);

  const all = [...docs.entries()];
  const recs = all.filter(([p, d]) => /^donationRecords\/[^/]+$/.test(p) && d.status === "active").map(([, d]) => d);
  const months = {};
  for (const r of recs) months[dayKey(r.donationDate).slice(0, 7)] = (months[dayKey(r.donationDate).slice(0, 7)] ?? 0) + 1;
  console.log(`\nDonations that count, by month (${recs.length} in all; ${recs.filter((r) => r.appealId).length} for appeals):`);
  console.log("  " + Object.entries(months).map(([m, n]) => `${m}: ${n}`).join("  "));

  const evs = world.events.filter((e) => docs.has(`events/${e.id}`));
  const evMonths = {};
  for (const e of evs) evMonths[e.key.slice(0, 7)] = (evMonths[e.key.slice(0, 7)] ?? 0) + 1;
  console.log(`\nEvents by month (${evs.length}; past ${evs.filter((e) => e.end < NOW).length}, upcoming ${evs.filter((e) => e.start > NOW).length}):`);
  console.log("  " + Object.entries(evMonths).map(([m, n]) => `${m}: ${n}`).join("  "));
  const regions = {};
  for (const e of evs) regions[e.region] = (regions[e.region] ?? 0) + 1;
  console.log("  by region: " + Object.entries(regions).map(([r, n]) => `${r} ${n}`).join(", "));
  const upcoming = evs.filter((e) => e.start > NOW).slice(0, 12);
  console.log("  next ones (booked / capacity):");
  for (const e of upcoming) {
    const c = creates.find(([p]) => p === `events/${e.id}`)?.[1] ?? docs.get(`events/${e.id}`);
    console.log(`    ${e.key}  ${e.name.padEnd(55)} ${String(c.currentBookings).padStart(3)} / ${e.capacity ?? "∞"}`);
  }

  const users = all.filter(([p]) => /^users\/[^/]+$/.test(p)).length;
  const defs = all.filter(([p]) => /^deferrals\//.test(p)).length;
  const bks = all.filter(([p]) => /^bookings\//.test(p));
  console.log(`\nDonors: ${users}   Bookings: ${bks.length} (cancelled ${bks.filter(([, d]) => d.status === "cancelled").length})   Check-ins: ${all.filter(([p]) => /^checkIns\//.test(p)).length}   Deferrals: ${defs}`);

  console.log(`\nAppeals:`);
  for (const a of world.appeals) {
    const p = `emergencyAppeals/${a.id}`;
    if (!docs.has(p)) continue;
    const c = creates.find(([cp]) => cp === p)?.[1] ?? { ...docs.get(p), ...(updates.find(([up]) => up === p)?.[1] ?? {}) };
    const state = c.status === "closed" ? "closed" : c.unitsCollected >= c.unitsNeeded ? "fulfilled" : a.expiredAt < NOW ? "expired" : "ACTIVE";
    console.log(`  ${fmt(a.createdAt)}  ${a.hospital.name.padEnd(32)} ${a.bloodType.padEnd(3)} ${a.urgency.padEnd(8)} ${String(c.unitsCollected).padStart(2)}/${String(c.unitsNeeded).padEnd(2)} pledges ${String(c.pledgeCount).padStart(2)}  ${state}`);
  }

  console.log(`\nSample donors:`);
  const rng = R("sample");
  for (const d of rng.shuffle(world.donors.filter((x) => docs.has(`users/${x.id}`))).slice(0, 6)) {
    const mine = recs.filter((r) => r.userId === d.id).sort((a, b) => a.donationDate - b.donationDate);
    const last = mine[mine.length - 1];
    console.log(`  ${d.fullName.padEnd(36)} ${d.ic}  ${d.bloodNo}  ${d.bloodType.padEnd(3)} ${String(d.weightKg).padStart(2)} kg  ${d.race.padEnd(7)} ${d.city}, ${d.state}  ${d.mobile}`);
    console.log(`      ${mine.length} donation${mine.length === 1 ? "" : "s"}${last ? `, last ${fmt(last.donationDate)} at ${last.eventName}, next eligible ${fmt(last.nextEligibleDate)}` : ""}`);
  }

  console.log(`\nYour account (CHOONG QIAN ER):`);
  for (const r of recs.filter((x) => x.userId === ME)) console.log(`  donated ${fmt(r.donationDate)}  ${r.eventName}${r.appealId ? " (appeal)" : ""}  next eligible ${fmt(r.nextEligibleDate)}`);
  for (const [p, d] of all.filter(([p2, d2]) => p2.startsWith("bookings/") && d2.userId === ME)) {
    const e = world.events.find((x) => x.id === d.eventId);
    console.log(`  booking ${e.key}  ${e.name}  ${d.status}${d.attendedAt ? ", attended" : ""}`);
  }
  console.log(`  notifications: ${all.filter(([p]) => p.startsWith(`users/${ME}/notifications/`)).length}`);
}

// -------------------------------------------------------------------- main

module.exports = { simulate, buildDocs, initAdmin, toFirestore, ME };
if (require.main !== module) return;

(async () => {
  const db = initAdmin();
  if (CLEAR) {
    const { existing, reads } = await readExisting(db);
    const ops = [];
    for (const [p, d] of existing) if (d.demo) ops.push({ kind: "delete", path: p });
    const recIds = [...existing.keys()].filter((p) => /^donationRecords\/[^/]+$/.test(p) && existing.get(p).demo);
    for (const p of recIds) {
      const h = await db.collection(`${p}/history`).get();
      h.docs.forEach((x) => ops.push({ kind: "delete", path: x.ref.path }));
    }
    const me = existing.get(`users/${ME}`);
    if (me && STAFF.some((s) => s.id === me.bloodTypeConfirmedBy)) {
      const del = admin.firestore.FieldValue.delete();
      ops.push({ kind: "update", path: `users/${ME}`, data: { bloodTypeConfirmed: del, bloodTypeConfirmedBy: del, bloodTypeConfirmedAt: del } });
    }
    console.log(`Demo documents to delete: ${ops.length} (read ${reads}).`);
    if (!WRITE) return console.log("Preview only. Add --write to delete them.");
    // FieldValue.delete() must not go through toFirestore's object walk.
    for (let i = 0; i < ops.length; i += 450) {
      const batch = db.batch();
      for (const op of ops.slice(i, i + 450)) op.kind === "delete" ? batch.delete(db.doc(op.path)) : batch.update(db.doc(op.path), op.data);
      await batch.commit();
    }
    return console.log("Demo data removed.");
  }

  const world = simulate();
  const { docs, meUpdate } = buildDocs(world, NOW);
  const { existing, reads } = await readExisting(db);
  if (!existing.has(`users/${ME}`)) throw new Error("The presenting account is not in Firestore; stopping.");
  const { creates, updates } = plan(docs, existing, meUpdate);
  report(world, docs, creates, updates, reads);

  if (!WRITE) return console.log("\nPreview only: nothing was written. Add --write to write it.");
  console.log("\nWriting...");
  await commit(db, [...creates.map(([p, d]) => ({ kind: "set", path: p, data: d })), ...updates.map(([p, d]) => ({ kind: "update", path: p, data: d }))]);
  console.log("Done.");
})().catch((err) => {
  console.error(err);
  process.exit(1);
});
