"use client";
import { useState } from "react";
import { useRouter } from "next/navigation";
import { useTranslations } from "next-intl";
import { useForm } from "react-hook-form";
import { zodResolver } from "@hookform/resolvers/zod";
import { z } from "zod";
import { FirebaseError } from "firebase/app";
import { AlertCircle, Droplet, Eye, EyeOff, Loader2 } from "lucide-react";
import { signInAsAdmin, NotAnAdminError, AccountDeactivatedError, StaffUseAppError } from "@/lib/auth/sign-in";
import { Button } from "@/components/ui/button";
import { Input } from "@/components/ui/input";
import { Label } from "@/components/ui/label";
import { cn } from "@/lib/utils/cn";
import { ForgotPasswordForm } from "@/components/auth/forgot-password-form";

const Schema = z.object({
  email: z.string().email(),
  password: z.string().min(6),
});
type FormValues = z.infer<typeof Schema>;

/**
 * Console sign-in, laid out the way web consoles do it (DESIGN.md, web
 * console): one centred column on the ground colour, the product mark above
 * a single card, an ink primary button, and the access rule underneath.
 */
export default function LoginPage() {
  const t = useTranslations("login");
  const router = useRouter();
  const [error, setError] = useState<string | null>(null);
  const [showPassword, setShowPassword] = useState(false);
  const [capsLock, setCapsLock] = useState(false);
  const [resetting, setResetting] = useState(false);
  const { register, handleSubmit, formState, getValues } = useForm<FormValues>({ resolver: zodResolver(Schema), mode: "onTouched" });
  const { errors, isSubmitting, isValid } = formState;

  async function onSubmit(values: FormValues) {
    setError(null);
    try {
      await signInAsAdmin(values.email, values.password);
      router.replace("/");
    } catch (e) {
      if (e instanceof NotAnAdminError) setError(t("errors.notAnAdmin"));
      else if (e instanceof AccountDeactivatedError) setError(t("errors.deactivated"));
      else if (e instanceof StaffUseAppError) setError(t("errors.staffUseApp"));
      else if (e instanceof FirebaseError && (e.code === "auth/invalid-credential" || e.code === "auth/wrong-password" || e.code === "auth/user-not-found"))
        setError(t("errors.invalidCredentials"));
      else if (e instanceof FirebaseError && e.code === "auth/too-many-requests") setError(t("errors.tooManyRequests"));
      else if (e instanceof FirebaseError && e.code === "auth/network-request-failed") setError(t("errors.network"));
      else setError(t("errors.generic"));
    }
  }

  const trackCapsLock = (e: React.KeyboardEvent<HTMLInputElement>) => setCapsLock(e.getModifierState("CapsLock"));

  return (
    <main className="flex min-h-screen flex-col items-center justify-center bg-background px-4 py-12">
      <div className="w-full max-w-[400px]">
        <div className="mb-8 flex flex-col items-center text-center">
          <span className="grid h-10 w-10 place-items-center rounded-lg bg-night" aria-hidden>
            <Droplet className="h-5 w-5 fill-night-rose text-night-rose" />
          </span>
          <p className="mt-4 text-sm font-medium text-muted-foreground">{t("product")}</p>
          <h1 className="mt-1 text-2xl font-semibold tracking-[-0.02em]">{t("title")}</h1>
          <p className="mt-2 text-sm text-muted-foreground">{t("subtitle")}</p>
        </div>

        {resetting ? (
          <ForgotPasswordForm initialEmail={getValues("email") ?? ""} onBack={() => setResetting(false)} />
        ) : (
        <form onSubmit={handleSubmit(onSubmit)} noValidate className="space-y-5 rounded-xl border bg-card p-6 shadow-[0_1px_2px_rgba(17,17,19,0.04)] sm:p-8">
          {error && (
            <div role="alert" className="flex items-start gap-2.5 rounded-lg border border-crimson/20 bg-crimson-soft px-3 py-2.5 text-sm text-crimson">
              <AlertCircle className="mt-0.5 h-4 w-4 shrink-0" aria-hidden />
              <span>{error}</span>
            </div>
          )}

          <div className="space-y-2">
            <Label htmlFor="email">{t("email")}</Label>
            <Input
              id="email"
              type="email"
              autoComplete="username"
              autoFocus
              placeholder="name@example.com"
              aria-invalid={!!errors.email}
              aria-describedby={errors.email ? "email-error" : undefined}
              className={cn(errors.email && "border-crimson focus-visible:ring-crimson/30")}
              {...register("email")}
            />
            {errors.email && <p id="email-error" className="text-xs text-crimson">{t("errors.invalidEmail")}</p>}
          </div>

          <div className="space-y-2">
            <div className="flex items-center justify-between">
              <Label htmlFor="password">{t("password")}</Label>
              <button
                type="button"
                onClick={() => { setError(null); setResetting(true); }}
                className="rounded text-sm font-medium text-muted-foreground hover:text-foreground hover:underline focus-visible:outline-none focus-visible:ring-2 focus-visible:ring-ring"
              >
                {t("forgotPassword")}
              </button>
            </div>
            <div className="relative">
              <Input
                id="password"
                type={showPassword ? "text" : "password"}
                autoComplete="current-password"
                aria-invalid={!!errors.password}
                aria-describedby={errors.password ? "password-error" : capsLock ? "caps-lock" : undefined}
                className={cn("pr-10", errors.password && "border-crimson focus-visible:ring-crimson/30")}
                onKeyDown={trackCapsLock}
                onKeyUp={trackCapsLock}
                {...register("password")}
              />
              <button
                type="button"
                onClick={() => setShowPassword((v) => !v)}
                aria-label={showPassword ? t("hidePassword") : t("showPassword")}
                aria-pressed={showPassword}
                className="absolute inset-y-0 right-0 grid w-10 place-items-center rounded-r-lg text-muted-foreground hover:text-foreground focus-visible:outline-none focus-visible:ring-2 focus-visible:ring-ring"
              >
                {showPassword ? <EyeOff className="h-4 w-4" aria-hidden /> : <Eye className="h-4 w-4" aria-hidden />}
              </button>
            </div>
            {errors.password ? (
              <p id="password-error" className="text-xs text-crimson">{t("errors.passwordTooShort")}</p>
            ) : (
              capsLock && <p id="caps-lock" className="text-xs text-wait">{t("capsLock")}</p>
            )}
          </div>

          <Button type="submit" disabled={isSubmitting || !isValid} className="w-full">
            {isSubmitting && <Loader2 className="animate-spin" aria-hidden />}
            {isSubmitting ? t("submitting") : t("submit")}
          </Button>
        </form>
        )}

        <p className="mt-6 text-center text-xs leading-5 text-muted-foreground">{t("footer")}</p>
      </div>
    </main>
  );
}
