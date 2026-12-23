"use client";
import Link from "next/link";
import { Plus } from "lucide-react";
import { KpiRow } from "@/components/dashboard/kpi-row";
import { DonationTrend } from "@/components/dashboard/donation-trend";
import { BloodInventorySection } from "@/components/dashboard/blood-inventory-section";
import { AlertsSection } from "@/components/dashboard/alerts-section";
import { RecentDonationsSection } from "@/components/dashboard/recent-donations-section";
import { TodayEventsSection } from "@/components/dashboard/today-events-section";
import { Button } from "@/components/ui/button";

export default function DashboardHome() {
  return (
    <div className="space-y-6 p-6 lg:p-8">
      <div className="flex flex-wrap items-end justify-between gap-4">
        <div>
          <h1 className="text-2xl font-semibold tracking-[-0.02em]">Dashboard</h1>
          <p className="text-sm text-muted-foreground">Donations, drives and appeals across the blood bank.</p>
        </div>
        <Button asChild variant="crimson">
          <Link href="/emergency/create"><Plus />New appeal</Link>
        </Button>
      </div>

      <KpiRow />

      <div className="grid grid-cols-[minmax(0,1fr)] gap-4 xl:grid-cols-3">
        <div className="xl:col-span-2"><DonationTrend /></div>
        <AlertsSection />
      </div>

      <TodayEventsSection />

      <div className="grid grid-cols-[minmax(0,1fr)] gap-4 xl:grid-cols-3 items-start">
        <div className="xl:col-span-2"><BloodInventorySection /></div>
        <RecentDonationsSection />
      </div>
    </div>
  );
}
