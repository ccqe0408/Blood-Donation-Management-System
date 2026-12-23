import { RoleGuard } from "@/components/auth/role-guard";
import { Sidebar } from "@/components/nav/sidebar";
import { ConnectionBanner } from "@/components/nav/connection-banner";
import { TopBar } from "@/components/nav/top-bar";
import { MobileNavProvider } from "@/components/nav/mobile-nav";
import { CrumbProvider } from "@/components/nav/breadcrumb";
import { LastSignInNotice } from "@/components/nav/last-sign-in-notice";

export default function DashboardLayout({ children }: { children: React.ReactNode }) {
  return (
    <RoleGuard>
      <MobileNavProvider>
        <CrumbProvider>
        <div className="min-h-screen flex">
          <Sidebar />
          <main className="min-w-0 flex-1">
            <TopBar />
            <ConnectionBanner />
            <LastSignInNotice />
            {children}
          </main>
        </div>
      </CrumbProvider>
      </MobileNavProvider>
    </RoleGuard>
  );
}
