# Product

## Platform

adaptive

Three clients share one design language:
- `blood_donation_user`: donor app, Flutter, Android first (Material 3).
- `blood_donation_admin`: on-site admin app, Flutter, Android (Material 3).
- `blood_donation_admin_web`: back-office web console, Next.js 16 + Tailwind + shadcn/ui, desktop browsers.

## Users

- **Donors** in Malaysia, on their phones, often between other things. They want to know whether they can donate yet, find a drive near them, book a slot, and answer a blood bank appeal for their blood type. English or Malay (the donor app is fully bilingual; Malay strings run longer).
- **On-site blood bank staff** with the admin app at a donation drive: scan a donor's QR, check them in, record a donation or a deferral, then move to the next donor. Standing, one hand busy, a queue in front of them.
- **Back-office blood bank staff** at a desk with the web console: plan events, raise and close appeals, watch collection against targets, look up donors, export reports. English only, by decision (internal staff).

## Product Purpose

Connect Malaysian blood donors with blood drives and with blood bank appeals, and give blood bank staff one place to plan drives, record donations on site and see what is short. Success: a donor can tell in one glance whether and where they can donate; staff record a donor in seconds; shortages are visible before they become emergencies.

## Positioning

Appeals come from the blood bank, not from patients: a bank raises an appeal for a blood type it is short of, only compatible, eligible donors nearby are alerted, donors pledge a day, and donations recorded on site count towards the appeal. Eligibility follows the PDN rules (age 17–70, first-time donors 60 or under, 45 kg minimum, 90-day interval, on-site deferrals).

## Operating Context

- Donor app: QR code shown at the drive, Waze / Google Maps directions, WhatsApp sharing, calendar entries, local reminders (no push notifications: Firebase Spark plan).
- Admin app: camera QR scanning, check-in queue, record-and-next flow, bag size chosen by donor weight (350 / 450 ml).
- Web console: dashboard with today's events and collection progress by blood type, events, appeals, donors (IC masked by default, PDPA), donation records with change history, reports and CSV export.

## Capabilities and Constraints

- Firebase (Auth + Firestore) only; no Cloud Functions, Storage or push.
- Maps: free tiles only (OpenFreeMap / OpenStreetMap); no paid map APIs.
- Admin app and web console are English only; donor app is English + Malay.
- This is a final-year project (FYP) that a supervisor reviews; screens appear as figures in the report.

## Product Principles

1. The donor's next possible donation date is the most important fact in the donor app.
2. Red means blood and urgency. It is never decoration.
3. On site, speed beats richness: one primary action per screen, large targets, no dead ends.
4. Show staff the real state (what is short, who is waiting), not ornaments around it.
5. Personal data is shown only when needed (IC masked until asked).

## Accessibility & Inclusion

WCAG 2.2 AA contrast (4.5:1 text, 3:1 large text and UI parts). 48 dp touch targets in both apps. Text follows the system font scale. Malay strings must fit without truncation.
