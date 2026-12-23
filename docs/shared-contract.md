# Shared data format: web console, admin app, donor app

Final as of 2026-12-20. `firebase/firestore.rules` enforces it; `firebase/tests/firestore-rules.test.mjs` checks it. Donor reports have their own file, `donation-reports-contract.md`.

**The rules must be live before the new apps are.** The new apps read and write collections the older rules refuse.

## donorLimits/{identityId}

What keeps a person from giving blood, by IC or passport, so that deleting the account does not clear it. `identityId` is the same as for `identities`: `ic_<number>` or `passport_<country>_<NUMBER IN CAPITALS>`.

| Field | Type | Notes |
|---|---|---|
| `earliestDate` | timestamp or null | First day they may donate again |
| `permanent` | bool | Deferred with no end date |
| `deactivated` | bool | Only managers (not staff) may change it |
| `updatedAt` | server timestamp | Must be the time of the write |
| `updatedBy` | uid | Must be the signed-in admin |

No other fields are accepted, so always write all five. Any admin, staff included, writes it. The donor may read their own, also when it does not exist yet. Nobody deletes it.

**How to work it out** (`DonorLimit.updated` in the admin app; the web does the same): add up this account's counted donations (`nextEligibleDate`, or 90 / 14 days after the donation) and active deferrals, before and after the change. Ease the stored limit only when this account is what set it (the stored date equals the account's date before the change). Otherwise keep the stricter one: it may come from a deleted account we can no longer see.

Switching a donor off or on in the console sets `deactivated` in the same write. A donor whose older account was switched off shows as switched off under the new account too.

## bloodNumbers/{bloodNo}

`{ userId, createdAt }`. Only the account whose profile carries the number may add it. No changes, no deleting (the number stays taken after the account is deleted). Readable by admins, by its holder, and by anyone signed in when it does not exist; "permission denied" therefore means "taken".

**Different from the request:** registering is refused when the number belongs to another account, but not when the entry is simply missing. Phones that still have the older donor app could otherwise not register at all. The new donor app must always write the entry.

## bloodBags/{bagNo}

`{ recordId, userId, createdAt, createdBy }`; `createdAt` is the server's time. `bagNo` is 4 to 30 characters, A-Z and 0-9 only. Written in the same transaction as the donation record that carries the number; a record whose `bagNo` changes without it is refused. It may pass to another record only when the old one is cancelled or has another number after the write. Admins only, no deleting.

## donationRecords

- New optional fields: `weightKg`, `haemoglobin` (g/dL) as numbers; `bpSystolic`, `bpDiastolic` as whole numbers; `bagNo` as above. History may hold a `bagNo` change, labelled "Bag No". The donor is not told about a bag number change.
- `recordedBy` must be the signed-in admin when the record is created. `userId` and `recordedBy` never change.
- Edited or cancelled only by `recordedBy` or a super admin. The one exception is the console's lab result, which changes `bloodType`, `countsTowardAppeal`, `appealExclusion`, `updatedBy` and `updatedAt` in the same write as the donor's profile.
- `countsTowardAppeal == false`: cancelling does not take another unit off the appeal.

## users

Lab blood type: managers only, in the web console. The app shows it and does not change it.

## bookings and pledges

Refused when the donor is switched off (`users.accountStatus == 'deactivated'` or `donorLimits.deactivated`). Cancelling and withdrawing still work.

- Booking, and booking again: the event must not be cancelled, voided or past its `endTime`.
- Pledge: the donor may change `plannedDate` only, while the appeal is open, to a day no later than its deadline. `pledgeCount` stays as it is.

The rules do not check recovery dates or deferrals for a booking (a donor may book for a later day); the apps do.

## settings/contact

`{ phone, email, hoursEn, hoursMs }`, all strings, plus `logId`. Set by a super admin in the console, readable without signing in. An empty string means not set.

## admins

A switched-off admin can read their own entry and nothing else.

## auditLog

`{ actorId, action, targetType, targetId, targetLabel, before, after, reason, at }`; `at` is the server's time. Action names the admin app uses: `donor.view_id` (target type `donor`), `donation.edit` and `donation.cancel` (`donation`), `deferral.cancel` (`deferral`). The rules do not require these entries, as older apps do not write them.

## Event and appeal numbers

EVT- and APL- numbers are worked out from `createdAt` order within a year, over all events or appeals. Every signed-in user, staff included, can read both collections.
