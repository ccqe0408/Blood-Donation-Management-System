import type { Metadata } from "next";
import { Geist } from "next/font/google";
import { NextIntlClientProvider } from "next-intl";
import { getLocale, getMessages, setRequestLocale } from "next-intl/server";
import { defaultLocale } from "@/i18n";
import { AuthProvider } from "@/components/providers/auth-provider";
import { QueryProvider } from "@/components/providers/query-provider";
import "./globals.css";

// Geist (Vercel, SIL OFL), self-hosted by next/font at build time; see DESIGN.md.
const geist = Geist({ subsets: ["latin"], weight: ["300", "400", "500", "600"], variable: "--font-geist" });

export const metadata: Metadata = {
  title: "Blood Donation Admin",
  description: "Admin console for blood donation management",
};

export default async function RootLayout({ children }: { children: React.ReactNode }) {
  // Pin to defaultLocale for static export (no locale-prefixed routes in Phase 1).
  // setRequestLocale caches the locale so getLocale()/getMessages() don't
  // fall back to reading request headers, which is incompatible with output:"export".
  setRequestLocale(defaultLocale);
  const locale = await getLocale();
  const messages = await getMessages();
  return (
    <html lang={locale} className={geist.variable}>
      <body className="font-sans">
        <NextIntlClientProvider messages={messages}>
          <QueryProvider>
            <AuthProvider>{children}</AuthProvider>
          </QueryProvider>
        </NextIntlClientProvider>
      </body>
    </html>
  );
}
