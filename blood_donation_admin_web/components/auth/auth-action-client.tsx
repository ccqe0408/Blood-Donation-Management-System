"use client";
import { useEffect, useRef, useState } from "react";
import { useSearchParams } from "next/navigation";
import { FirebaseError } from "firebase/app";
import { applyActionCode, checkActionCode, confirmPasswordReset, verifyPasswordResetCode } from "firebase/auth";
import { AlertCircle, CheckCircle2, Droplet, Eye, EyeOff, Loader2 } from "lucide-react";
import { firebaseAuth } from "@/lib/firebase/client";
import { Button } from "@/components/ui/button";
import { Input } from "@/components/ui/input";
import { Label } from "@/components/ui/label";
import { cn } from "@/lib/utils/cn";

/**
 * Where the links in Firebase's account emails land (Authentication →
 * Templates → action URL). They serve donors as well as staff, so the page
 * speaks Malay when the email was sent in Malay (`lang=ms`).
 */
const TEXT = {
  en: {
    product: "Blood Donation",
    checking: "Checking your link…",
    resetTitle: "Choose a new password",
    resetFor: (email: string) => `For ${email}`,
    newPassword: "New password",
    confirmPassword: "Confirm new password",
    rule: "At least 8 characters, with a letter and a number.",
    ruleBroken: "Use at least 8 characters, with a letter and a number.",
    mismatch: "The two passwords do not match.",
    show: "Show passwords",
    hide: "Hide passwords",
    save: "Save new password",
    saving: "Saving…",
    resetDone: "Your password has been changed.",
    signInAgain: "Donors: sign in to the Blood Donation app with the new password. Blood bank staff: sign in to the console.",
    toConsole: "Go to the console sign-in",
    verifyDone: "Your email is verified.",
    verifyNext: "Go back to the Blood Donation app and tap “I’ve verified”, or simply reopen it.",
    recoverDone: (email: string) => `Your sign-in email is back to ${email}.`,
    changeDone: (email: string) => `Your sign-in email is now ${email}.`,
    changeNext: "Sign in to the console with the new email. Your old address was sent a link to undo this, in case you did not ask for it.",
    recoverNext: "If you did not ask for the change, reset your password now from the app or the console sign-in page.",
    expired: "This link has expired or has already been used. Ask for a new one from the app or the console sign-in page.",
    invalid: "This link is not valid. Open it straight from the email, or ask for a new one.",
    disabled: "This account has been switched off. Contact the blood bank.",
    network: "No connection. Check your network and try again.",
    generic: "Something went wrong. Try again, or ask for a new link.",
  },
  ms: {
    product: "Derma Darah",
    checking: "Menyemak pautan anda…",
    resetTitle: "Pilih kata laluan baharu",
    resetFor: (email: string) => `Untuk ${email}`,
    newPassword: "Kata laluan baharu",
    confirmPassword: "Sahkan kata laluan baharu",
    rule: "Sekurang-kurangnya 8 aksara, dengan huruf dan nombor.",
    ruleBroken: "Gunakan sekurang-kurangnya 8 aksara, dengan huruf dan nombor.",
    mismatch: "Kedua-dua kata laluan tidak sama.",
    show: "Tunjuk kata laluan",
    hide: "Sembunyi kata laluan",
    save: "Simpan kata laluan baharu",
    saving: "Sedang menyimpan…",
    resetDone: "Kata laluan anda telah ditukar.",
    signInAgain: "Penderma: daftar masuk ke aplikasi Derma Darah dengan kata laluan baharu. Kakitangan bank darah: daftar masuk ke konsol.",
    toConsole: "Pergi ke daftar masuk konsol",
    verifyDone: "E-mel anda telah disahkan.",
    verifyNext: "Kembali ke aplikasi Derma Darah dan tekan “Saya sudah sahkan”, atau buka semula aplikasi.",
    recoverDone: (email: string) => `E-mel daftar masuk anda kembali kepada ${email}.`,
    changeDone: (email: string) => `E-mel daftar masuk anda kini ${email}.`,
    changeNext: "Daftar masuk ke konsol dengan e-mel baharu. Alamat lama anda telah dihantar pautan untuk membatalkan perubahan ini jika anda tidak memintanya.",
    recoverNext: "Jika anda tidak meminta perubahan ini, tetapkan semula kata laluan sekarang melalui aplikasi atau halaman daftar masuk konsol.",
    expired: "Pautan ini telah tamat tempoh atau sudah digunakan. Minta pautan baharu melalui aplikasi atau halaman daftar masuk konsol.",
    invalid: "Pautan ini tidak sah. Buka terus dari e-mel, atau minta pautan baharu.",
    disabled: "Akaun ini telah dimatikan. Hubungi bank darah.",
    network: "Tiada sambungan. Semak rangkaian anda dan cuba lagi.",
    generic: "Berlaku masalah. Cuba lagi, atau minta pautan baharu.",
  },
};
type Text = (typeof TEXT)["en"];

/** Same rule as the donor app's registration: 8+ characters with a letter and a number. */
export function passwordProblem(password: string, confirm: string): "rule" | "mismatch" | null {
  if (password.length < 8 || !/[A-Za-z]/.test(password) || !/\d/.test(password)) return "rule";
  if (password !== confirm) return "mismatch";
  return null;
}

function linkError(e: unknown, t: Text): string {
  const code = e instanceof FirebaseError ? e.code : "";
  if (code === "auth/expired-action-code") return t.expired;
  if (code === "auth/invalid-action-code" || code === "auth/argument-error") return t.invalid;
  if (code === "auth/user-disabled") return t.disabled;
  if (code === "auth/user-not-found") return t.invalid;
  if (code === "auth/network-request-failed") return t.network;
  return t.generic;
}

type State =
  | { step: "checking" }
  | { step: "reset"; email: string }
  | { step: "done"; title: string; body: string }
  | { step: "failed"; message: string };

export function AuthActionClient() {
  const params = useSearchParams();
  const mode = params.get("mode");
  const code = params.get("oobCode") ?? "";
  const t = params.get("lang")?.toLowerCase().startsWith("ms") ? TEXT.ms : TEXT.en;
  const [state, setState] = useState<State>({ step: "checking" });
  // Verifying an email uses the code up, and React runs effects twice in development.
  const started = useRef(false);

  useEffect(() => {
    if (started.current) return;
    started.current = true;
    const run = async (): Promise<State> => {
      if (!code) return { step: "failed", message: t.invalid };
      if (mode === "resetPassword") return { step: "reset", email: await verifyPasswordResetCode(firebaseAuth, code) };
      if (mode === "verifyEmail") {
        await applyActionCode(firebaseAuth, code);
        return { step: "done", title: t.verifyDone, body: t.verifyNext };
      }
      if (mode === "verifyAndChangeEmail") {
        const info = await checkActionCode(firebaseAuth, code);
        await applyActionCode(firebaseAuth, code);
        return { step: "done", title: t.changeDone(info.data.email ?? ""), body: t.changeNext };
      }
      if (mode === "recoverEmail") {
        const info = await checkActionCode(firebaseAuth, code);
        await applyActionCode(firebaseAuth, code);
        return { step: "done", title: t.recoverDone(info.data.email ?? ""), body: t.recoverNext };
      }
      return { step: "failed", message: t.invalid };
    };
    run().then(setState, (e) => setState({ step: "failed", message: linkError(e, t) }));
  }, [code, mode, t]);

  return (
    <main className="flex min-h-screen flex-col items-center justify-center bg-background px-4 py-12">
      <div className="w-full max-w-[400px]">
        <div className="mb-8 flex flex-col items-center text-center">
          <span className="grid h-10 w-10 place-items-center rounded-lg bg-night" aria-hidden>
            <Droplet className="h-5 w-5 fill-night-rose text-night-rose" />
          </span>
          <p className="mt-4 text-sm font-medium text-muted-foreground">{t.product}</p>
        </div>
        <div className="rounded-xl border bg-card p-6 shadow-[0_1px_2px_rgba(17,17,19,0.04)] sm:p-8">
          {state.step === "checking" && (
            <p className="flex items-center gap-2 text-sm text-muted-foreground"><Loader2 className="h-4 w-4 animate-spin" aria-hidden />{t.checking}</p>
          )}
          {state.step === "reset" && (
            <ResetPasswordForm
              email={state.email}
              code={code}
              t={t}
              onDone={() => setState({ step: "done", title: t.resetDone, body: t.signInAgain })}
              onLinkFailed={(e) => setState({ step: "failed", message: linkError(e, t) })}
            />
          )}
          {state.step === "done" && (
            <div className="space-y-4" role="status">
              <CheckCircle2 className="h-6 w-6 text-ok" aria-hidden />
              <div className="space-y-1.5">
                <h1 className="text-base font-semibold">{state.title}</h1>
                <p className="text-sm text-muted-foreground">{state.body}</p>
              </div>
              <a href="/login" className="inline-block text-sm font-medium underline underline-offset-4">{t.toConsole}</a>
            </div>
          )}
          {state.step === "failed" && (
            <div role="alert" className="flex items-start gap-2.5 text-sm text-crimson">
              <AlertCircle className="mt-0.5 h-4 w-4 shrink-0" aria-hidden />
              <span>{state.message}</span>
            </div>
          )}
        </div>
      </div>
    </main>
  );
}

function ResetPasswordForm({ email, code, t, onDone, onLinkFailed }: {
  email: string;
  code: string;
  t: Text;
  onDone: () => void;
  onLinkFailed: (e: unknown) => void;
}) {
  const [password, setPassword] = useState("");
  const [confirm, setConfirm] = useState("");
  const [show, setShow] = useState(false);
  const [submitted, setSubmitted] = useState(false);
  const [saving, setSaving] = useState(false);
  const [error, setError] = useState<string | null>(null);

  const problem = passwordProblem(password, confirm);
  const ruleError = submitted && problem === "rule";
  const mismatchError = submitted && problem === "mismatch";

  async function onSubmit(e: React.FormEvent) {
    e.preventDefault();
    setSubmitted(true);
    if (problem) return;
    setSaving(true);
    setError(null);
    try {
      await confirmPasswordReset(firebaseAuth, code, password);
      onDone();
    } catch (err) {
      setSaving(false);
      const c = err instanceof FirebaseError ? err.code : "";
      if (c === "auth/weak-password") setError(t.ruleBroken);
      else if (c === "auth/network-request-failed") setError(t.network);
      else onLinkFailed(err);
    }
  }

  const type = show ? "text" : "password";
  return (
    <form onSubmit={onSubmit} noValidate className="space-y-5">
      <div className="space-y-1.5">
        <h1 className="text-base font-semibold">{t.resetTitle}</h1>
        <p className="text-sm text-muted-foreground">{t.resetFor(email)}</p>
      </div>
      {error && (
        <div role="alert" className="flex items-start gap-2.5 rounded-lg border border-crimson/20 bg-crimson-soft px-3 py-2.5 text-sm text-crimson">
          <AlertCircle className="mt-0.5 h-4 w-4 shrink-0" aria-hidden />
          <span>{error}</span>
        </div>
      )}
      {/* Lets a password manager save the new password against the right account. */}
      <input type="email" autoComplete="username" value={email} readOnly hidden />
      <div className="space-y-2">
        <Label htmlFor="new-password">{t.newPassword}</Label>
        <div className="relative">
          <Input
            id="new-password"
            type={type}
            autoComplete="new-password"
            autoFocus
            value={password}
            onChange={(e) => setPassword(e.target.value)}
            aria-invalid={ruleError}
            aria-describedby="new-password-rule"
            className={cn("pr-10", ruleError && "border-crimson focus-visible:ring-crimson/30")}
          />
          <button
            type="button"
            onClick={() => setShow((v) => !v)}
            aria-label={show ? t.hide : t.show}
            aria-pressed={show}
            className="absolute inset-y-0 right-0 grid w-10 place-items-center rounded-r-lg text-muted-foreground hover:text-foreground focus-visible:outline-none focus-visible:ring-2 focus-visible:ring-ring"
          >
            {show ? <EyeOff className="h-4 w-4" aria-hidden /> : <Eye className="h-4 w-4" aria-hidden />}
          </button>
        </div>
        <p id="new-password-rule" className={cn("text-xs", ruleError ? "text-crimson" : "text-muted-foreground")}>{ruleError ? t.ruleBroken : t.rule}</p>
      </div>
      <div className="space-y-2">
        <Label htmlFor="confirm-password">{t.confirmPassword}</Label>
        <Input
          id="confirm-password"
          type={type}
          autoComplete="new-password"
          value={confirm}
          onChange={(e) => setConfirm(e.target.value)}
          aria-invalid={mismatchError}
          aria-describedby={mismatchError ? "confirm-password-error" : undefined}
          className={cn(mismatchError && "border-crimson focus-visible:ring-crimson/30")}
        />
        {mismatchError && <p id="confirm-password-error" className="text-xs text-crimson">{t.mismatch}</p>}
      </div>
      <Button type="submit" disabled={saving} className="w-full">
        {saving && <Loader2 className="animate-spin" aria-hidden />}
        {saving ? t.saving : t.save}
      </Button>
    </form>
  );
}
