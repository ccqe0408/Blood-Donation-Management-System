import { test, expect } from "@playwright/test";

test("login form renders all fields", async ({ page }) => {
  await page.goto("/login");
  await expect(page.getByRole("heading", { name: /sign in/i })).toBeVisible();
  await expect(page.getByLabel(/email/i)).toBeVisible();
  await expect(page.getByLabel("Password", { exact: true })).toBeVisible();
  await expect(page.getByRole("button", { name: /sign in/i })).toBeVisible();
});

test("client-side validation rejects empty submit", async ({ page }) => {
  await page.goto("/login");
  // Button is disabled when fields are empty (mode: "onChange" + isValid guard).
  // Playwright won't click a disabled button without force: true.
  await expect(page.getByRole("button", { name: /sign in/i })).toBeDisabled();
  await page.getByRole("button", { name: /sign in/i }).click({ force: true });
  await expect(page).toHaveURL(/\/login$/);
});

test("password can be shown and hidden", async ({ page }) => {
  await page.goto("/login");
  const password = page.getByLabel("Password", { exact: true });
  await expect(password).toHaveAttribute("type", "password");
  await page.getByRole("button", { name: "Show password" }).click();
  await expect(password).toHaveAttribute("type", "text");
  await page.getByRole("button", { name: "Hide password" }).click();
  await expect(password).toHaveAttribute("type", "password");
});
