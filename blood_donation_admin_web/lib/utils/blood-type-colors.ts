export const BLOOD_TYPES = ["O+", "O-", "A+", "A-", "B+", "B-", "AB+", "AB-"] as const;

const COLORS: Record<string, string> = {
  "O+": "#2E7D32",
  "O-": "#1B5E20",
  "A+": "#C62828",
  "A-": "#8E0000",
  "B+": "#1565C0",
  "B-": "#0D47A1",
  "AB+": "#6A1B9A",
  "AB-": "#4A148C",
};

export function bloodTypeColor(type: string): string {
  return COLORS[type] ?? "#9E9E9E";
}
