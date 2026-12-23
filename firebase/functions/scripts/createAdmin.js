// One-off script to create an admin account.
// Usage (from firebase/functions):
//   1. Download service account JSON from Firebase Console
//      (Project Settings -> Service Accounts -> Generate new private key)
//      Save as firebase/functions/serviceAccount.json  (gitignored)
//   2. node scripts/createAdmin.js <email> "<full name>" [admin|super_admin]
//      It asks for the password without showing it (or reads ADMIN_PASSWORD).
//      Never write a password into this file: it is committed to git.
//
// Or use Application Default Credentials:
//   gcloud auth application-default login
//   then step 2 above.

const admin = require("firebase-admin");
const path = require("path");
const fs = require("fs");

const [EMAIL, FULL_NAME, ROLE = "admin"] = process.argv.slice(2);
if (!EMAIL || !FULL_NAME || !["admin", "super_admin"].includes(ROLE)) {
  console.error("Usage: node scripts/createAdmin.js <email> \"<full name>\" [admin|super_admin]");
  process.exit(1);
}

/** Asks for the password without echoing it, so it never lands in the terminal history. */
function askPassword() {
  if (process.env.ADMIN_PASSWORD) return Promise.resolve(process.env.ADMIN_PASSWORD);
  return new Promise((resolve) => {
    process.stdout.write("Password for " + EMAIL + ": ");
    const stdin = process.stdin;
    stdin.setRawMode(true);
    stdin.resume();
    stdin.setEncoding("utf8");
    let password = "";
    stdin.on("data", function onData(ch) {
      if (ch === "\r" || ch === "\n") {
        stdin.setRawMode(false);
        stdin.pause();
        stdin.removeListener("data", onData);
        process.stdout.write("\n");
        resolve(password);
      } else if (ch === "\u0003") {
        process.exit(130);
      } else if (ch === "\u007f" || ch === "\b") {
        password = password.slice(0, -1);
      } else {
        password += ch;
      }
    });
  });
}

const saPath = path.join(__dirname, "..", "serviceAccount.json");
if (fs.existsSync(saPath)) {
  admin.initializeApp({
    credential: admin.credential.cert(require(saPath)),
    projectId: "blood-donation2-2ecb7",
  });
} else {
  admin.initializeApp({ projectId: "blood-donation2-2ecb7" });
}

(async () => {
  try {
    const PASSWORD = await askPassword();
    if (PASSWORD.length < 8) throw new Error("The password must be at least 8 characters.");
    let user;
    try {
      user = await admin.auth().getUserByEmail(EMAIL);
      await admin.auth().updateUser(user.uid, { password: PASSWORD, displayName: FULL_NAME });
      console.log(`Updated existing auth user: ${user.uid}`);
    } catch (e) {
      if (e.code === "auth/user-not-found") {
        user = await admin.auth().createUser({ email: EMAIL, password: PASSWORD, displayName: FULL_NAME });
        console.log(`Created auth user: ${user.uid}`);
      } else {
        throw e;
      }
    }

    await admin.firestore().collection("admins").doc(user.uid).set({
      fullName: FULL_NAME,
      email: EMAIL,
      role: ROLE,
      createdBy: "script",
      createdAt: admin.firestore.FieldValue.serverTimestamp(),
    }, { merge: true });

    console.log(`admins/${user.uid} written with role=${ROLE}`);
    process.exit(0);
  } catch (err) {
    console.error("Failed:", err);
    process.exit(1);
  }
})();
