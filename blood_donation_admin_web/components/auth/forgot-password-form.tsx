"use client";
import { useState } from "react";
import { useTranslations } from "next-intl";
import { FirebaseError } from "firebase/app";
import { AlertCircle, ArrowLeft, Loader2, MailCheck } from "lucide-react";
import { requestPasswordReset } from "@/lib/auth/sign-in";
import { Button } from "@/components/ui/button";
import { Input } from "@/components/ui/input";
import { Label } from "@/components/ui/label";
import { cn } from "@/lib/utils/cn";
import { useCooldown } from "@/lib/hooks/use-cooldown";

const EMAIL = /^[^\s@]+@[^\s@]+\.[^\s@]+$/;

interface ForgotPasswordFormProps {
  /** What the admin already typed on the sign-in form, so they need not type it again. */
  initialEmail: string;
  onBack: () => void;
}

/**
 * Takes the place of the sign-in card while an admin asks for a reset link.
 * Every admin, super admins included, can reset their own password here.
 */
export function ForgotPasswordForm({ initialEmail, onBack }: ForgotPasswordFormProps) {
  const t = useTranslations("login");
  const [email, setEmail] = useState(initialEmail);
  const [touched, setTouched] = useState(false);
  const [sending, setSending] = useState(false);
  const [sentTo, setSentTo] = useState<string | null>(null);
  const [error, setError] = useState<string | null>(null);

  const valid = EMAIL.test(email.trim());
  // One reset email a minute, so a double click or an impatient retry does not flood the inbox.
  const cooldown = useCooldown(`reset:${email.trim().toLowerCase()}`);

  async function onSubmit(e: React.FormEvent) {
    e.preventDefault();
    setTouched(true);
    if (!valid || cooldown.left > 0) return;
    setError(null);
    setSending(true);
    try {
      await requestPasswordReset(email);
      cooldown.start();
      setSentTo(email.trim());
    } catch (err) {
      if (err instanceof FirebaseError && err.code === "auth/invalid-email") setError(t("errors.invalidEmail"));
      else if (err instanceof FirebaseError && err.code === "auth/too-many-requests") setError(t("errors.tooManyRequests"));
      else if (err instanceof FirebaseError && err.code === "auth/network-request-failed") setError(t("errors.network"));
      else setError(t("errors.resetFailed"));
    } finally {
      setSending(false);
    }
  }

  const card = "rounded-xl border bg-card p-6 shadow-[0_1px_2px_rgba(17,17,19,0.04)] sm:p-8";
  const back = (
    <button
      type="button"
      onClick={onBack}
      className="inline-flex items-center gap-1.5 text-sm font-medium text-muted-foreground hover:text-foreground focus-visible:outline-none focus-visible:ring-2 focus-visible:ring-ring rounded"
    >
      <ArrowLeft className="h-4 w-4" aria-hidden />
      {t("reset.back")}
    </button>
  );

  if (sentTo) {
    return (
      <div className={cn(card, "space-y-4")} role="status">
        <MailCheck className="h-6 w-6 text-foreground" aria-hidden />
        <div className="space-y-1.5">
          <h2 className="text-base font-semibold">{t("reset.sentTitle")}</h2>
          <p className="text-sm text-muted-foreground">{t("reset.sent", { email: sentTo })}</p>
        </div>
        {back}
      </div>
    );
  }

  return (
    <form onSubmit={onSubmit} noValidate className={cn(card, "space-y-5")}>
      <div className="space-y-1.5">
        <h2 className="text-base font-semibold">{t("reset.title")}</h2>
        <p className="text-sm text-muted-foreground">{t("reset.subtitle")}</p>
      </div>

      {error && (
        <div role="alert" className="flex items-start gap-2.5 rounded-lg border border-crimson/20 bg-crimson-soft px-3 py-2.5 text-sm text-crimson">
          <AlertCircle className="mt-0.5 h-4 w-4 shrink-0" aria-hidden />
          <span>{error}</span>
        </div>
      )}

      <div className="space-y-2">
        <Label htmlFor="reset-email">{t("email")}</Label>
        <Input
          id="reset-email"
          type="email"
          autoComplete="username"
          autoFocus
          placeholder="name@example.com"
          value={email}
          onChange={(e) => setEmail(e.target.value)}
          onBlur={() => setTouched(true)}
          aria-invalid={touched && !valid}
          aria-describedby={touched && !valid ? "reset-email-error" : undefined}
          className={cn(touched && !valid && "border-crimson focus-visible:ring-crimson/30")}
        />
        {touched && !valid && <p id="reset-email-error" className="text-xs text-crimson">{t("errors.invalidEmail")}</p>}
      </div>

      <Button type="submit" disabled={sending || cooldown.left > 0} className="w-full">
        {sending && <Loader2 className="animate-spin" aria-hidden />}
        {sending ? t("reset.submitting") : cooldown.left > 0 ? `${t("reset.submit")} (${cooldown.left}s)` : t("reset.submit")}
      </Button>

      <div className="flex flex-col gap-3">
        {back}
        <p className="text-xs leading-5 text-muted-foreground">{t("reset.help")}</p>
      </div>
    </form>
  );
}
