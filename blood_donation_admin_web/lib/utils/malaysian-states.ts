export const MALAYSIAN_STATES = [
  "Johor", "Kedah", "Kelantan", "Kuala Lumpur", "Labuan", "Melaka",
  "Negeri Sembilan", "Pahang", "Penang", "Perak", "Perlis", "Putrajaya",
  "Sabah", "Sarawak", "Selangor", "Terengganu",
] as const;

export function inferState(text: string): string | null {
  const lower = text.toLowerCase();
  for (const state of MALAYSIAN_STATES) {
    if (lower.includes(state.toLowerCase())) return state;
  }
  if (["johor bahru", "jb ", "skudai", "tebrau", "iskandar", "pasir gudang", "gelang patah", "tampoi"].some((s) => lower.includes(s))) return "Johor";
  if (["kuala lumpur", " kl", "bukit bintang", "klcc", "setapak", "jalan pahang", "ampang"].some((s) => lower.includes(s))) return "Kuala Lumpur";
  if (["subang", "shah alam", "petaling", "mid valley"].some((s) => lower.includes(s))) return "Selangor";
  if (["batu caves", "selayang", "sungai buloh", "kepong"].some((s) => lower.includes(s))) return "Selangor";
  return null;
}
