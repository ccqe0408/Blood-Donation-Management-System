---
name: Blood Donation Malaysia
description: Friendly, modern and quietly premium. Soft near-white ground, white cards with hairline edges, one dark hero card per screen, light-weight large numerals, crimson only for urgent blood.
colors:
  ink: "#111113"
  ink-secondary: "#3F3F46"
  muted: "#6B6B73"
  ground: "#F7F7F5"
  card: "#FFFFFF"
  sunken: "#F1F1EF"
  hairline: "rgba(17,17,19,0.07)"
  hairline-strong: "rgba(17,17,19,0.12)"
  crimson: "#C8173A"
  crimson-pressed: "#A3122F"
  crimson-soft: "#FBF3F4"
  night: "#111113"
  night-raised: "#1C1C1F"
  night-hairline: "rgba(255,255,255,0.09)"
  night-muted: "#A1A1A8"
  night-rose: "#FF6B85"
  ok: "#16794A"
  wait: "#A35A00"
  info: "#2F5BD3"
  ok-on-night: "#5EDB97"
  wait-on-night: "#F5B25C"
  info-on-night: "#8FB0FF"
typography:
  display-number:
    fontFamily: "Geist, Roboto, system-ui, sans-serif"
    fontSize: "46px"
    fontWeight: 300
    lineHeight: 1
    letterSpacing: "-0.045em"
  figure:
    fontFamily: "Geist, Roboto, system-ui, sans-serif"
    fontSize: "40px"
    fontWeight: 300
    lineHeight: 1
    letterSpacing: "-0.045em"
  heading:
    fontFamily: "Geist, Roboto, system-ui, sans-serif"
    fontSize: "28px"
    fontWeight: 500
    lineHeight: 1.15
    letterSpacing: "-0.03em"
  screen-title:
    fontFamily: "Geist, Roboto, system-ui, sans-serif"
    fontSize: "20px"
    fontWeight: 500
    lineHeight: 1.25
    letterSpacing: "-0.02em"
  title:
    fontFamily: "Geist, Roboto, system-ui, sans-serif"
    fontSize: "16px"
    fontWeight: 600
    lineHeight: 1.3
    letterSpacing: "-0.01em"
  body:
    fontFamily: "Geist, Roboto, system-ui, sans-serif"
    fontSize: "16px"
    fontWeight: 400
    lineHeight: 1.55
    letterSpacing: "-0.005em"
  body-small:
    fontFamily: "Geist, Roboto, system-ui, sans-serif"
    fontSize: "14px"
    fontWeight: 400
    lineHeight: 1.45
  caption:
    fontFamily: "Geist, Roboto, system-ui, sans-serif"
    fontSize: "13px"
    fontWeight: 500
    lineHeight: 1.35
rounded:
  sm: "10px"
  input: "16px"
  md: "18px"
  lg: "24px"
  xl: "32px"
  full: "999px"
spacing:
  xs: "4px"
  sm: "8px"
  md: "12px"
  lg: "16px"
  xl: "20px"
  2xl: "24px"
  3xl: "32px"
  section: "72px"
components:
  button-primary:
    backgroundColor: "{colors.crimson}"
    textColor: "{colors.card}"
    rounded: "{rounded.full}"
    height: "52px"
    padding: "0 24px"
  button-primary-pressed:
    backgroundColor: "{colors.crimson-pressed}"
  button-ink:
    backgroundColor: "{colors.ink}"
    textColor: "{colors.card}"
    rounded: "{rounded.full}"
    height: "52px"
    padding: "0 24px"
  button-ghost:
    backgroundColor: "{colors.card}"
    textColor: "{colors.ink}"
    rounded: "{rounded.full}"
    height: "52px"
  button-small:
    height: "40px"
    padding: "0 18px"
  card:
    backgroundColor: "{colors.card}"
    rounded: "{rounded.lg}"
    padding: "20px"
  hero-card:
    backgroundColor: "{colors.night}"
    textColor: "{colors.card}"
    rounded: "{rounded.lg}"
    padding: "22px"
  chip:
    backgroundColor: "{colors.card}"
    textColor: "{colors.ink-secondary}"
    rounded: "{rounded.full}"
    padding: "4px 11px"
    typography: "{typography.caption}"
  blood-type-tag:
    backgroundColor: "{colors.crimson-soft}"
    textColor: "{colors.crimson}"
    rounded: "{rounded.full}"
    height: "30px"
    padding: "0 10px"
  blood-type-tag-urgent:
    backgroundColor: "{colors.crimson}"
    textColor: "{colors.card}"
  input:
    backgroundColor: "{colors.card}"
    textColor: "{colors.ink}"
    rounded: "{rounded.input}"
    height: "52px"
  segmented:
    backgroundColor: "{colors.sunken}"
    rounded: "{rounded.input}"
    height: "54px"
  tab-bar:
    backgroundColor: "{colors.card}"
    rounded: "{rounded.full}"
  tab-active:
    backgroundColor: "{colors.ink}"
    textColor: "{colors.card}"
    rounded: "{rounded.full}"
---

# Design System: Blood Donation Malaysia (Design C+)

Approved 2026-11-26. Visual reference: `docs/design-preview-v4.html`.

## Overview

**Friendly, modern, quietly premium.** The apps should feel like the ones people already enjoy using (Apple Health and premium banking apps on the phone, Linear on the desktop), not like a hospital form. Premium comes from restraint: few colours, generous space, hairline edges, large numbers set light, and one dark card per screen that holds the thing that matters most. Crimson is rare, so when it appears it means "blood is needed".

The three clients share this language; each keeps its job in front:
- **Donor app:** "When can I give, and where?" The dark hero card is the next donation date with the recovery ring.
- **Admin app:** "Who is next?" The waiting queue sits at the top; the dark card is the donor being recorded; one big button records and moves on.
- **Web console:** "What is happening, what is short?" A dark overview with the four figures and the 14-day chart; quiet white cards below.

## Colors

### Primary
- **Ink** `#111113`: text, the admin app's main action button, active tab, dark hero cards (as **night**).
- **Crimson** `#C8173A`: urgent appeals only: the appeal's blood-type tag, its progress bar, the "I'll donate" / "New appeal" buttons, the short blood type in charts, unread dots and appeal counts. White on crimson 5.8:1.
- **Crimson soft** `#FBF3F4`: background of the non-urgent blood-type tag.

### Neutral
- **Ground** `#F7F7F5` page; **Card** `#FFFFFF`; **Sunken** `#F1F1EF` for segmented controls, bar tracks, avatar backgrounds.
- **Ink secondary** `#3F3F46`, **Muted** `#6B6B73` (5.3:1 on white, 4.9:1 on ground).
- **Hairlines:** `rgba(17,17,19,.07)` on cards, `.12` on inputs and chips.

### On the dark hero card (night)
- Text white (18.9:1), secondary `#A1A1A8` (7.4:1), accent rose `#FF6B85` (6.9:1) for the ring, today's chart bar and warnings. Hairline `rgba(255,255,255,.09)`. A very faint rose radial glow in the top-right corner is allowed only here.

### Status
Status is a neutral chip with a 6 px coloured dot, never a tinted block: ok `#16794A` (eligible, donated, live), wait `#A35A00` (deferred, waiting, low), info `#2F5BD3` (upcoming, lab confirmed), crimson (urgent), muted (cancelled). On night: `#5EDB97`, `#F5B25C`, `#8FB0FF`. Standalone coloured text uses the same values (all ≥ 5.2:1 on white).

### Named Rules
- **Crimson means urgent blood.** Never on app bars, headings, icons, decoration or ordinary primary buttons.
- **One dark card per screen.** Two dark cards cancel each other out.
- **Colour never stands alone:** every dot has a word.

## Typography

**Geist** (Vercel, SIL Open Font License, Google Fonts). Web: `next/font/google`. Flutter: bundle the TTFs (300, 400, 500, 600) as assets; do not download at runtime. Fallback Roboto / system-ui.

### Hierarchy
- **Display number 46 / 300, -0.045em:** the hero date ("12 Dec"). **Figure 40 / 300:** web overview figures; 22 / 400 for small stats.
- **Heading 28 / 500, -0.03em:** web page titles. **Screen title 20 / 500:** app screen titles.
- **Title 16 / 600:** card titles, list primary text uses 16 / 500.
- **Body 16 / 400**, **body small 14 / 400**, **caption 13 / 500** (labels, chips, form labels).
- Flutter: map to `TextTheme` roles in sp (displaySmall = display number, headlineSmall = screen title, titleMedium = title, bodyLarge, bodyMedium, labelMedium = caption).
- **Flutter implementation (2026-11-26):** both apps share `lib/config/theme.dart` (tokens + ThemeData) and `lib/shared/cplus.dart` (CPlusCard, HeroCard, NightButton, StatusChip, BloodTypeTag, RoundIconButton, InitialsAvatar, RecoveryRing, ThinBar, SectionHeader, FloatingTabBar, BrandMark); keep the two copies identical apart from the token values.
- **Screenshots:** `test_screens/` in each app renders the screens with sample data to PNGs (`flutter test test_screens --update-goldens`). Only Geist Regular is bundled; 300 / 500 / 600 fall back to Regular and synthetic bold.
- **One design family (2026-12-06):** current state. The admin app uses the web console's ink look (same tokens: ink `#111113`, ground `#F7F7F5`, rose `#FF6B85` on the dark card), because the same staff use the console and the app. The donor app uses the same components, type and spacing but keeps the original wine red as its brand (`brand` `#C62828`, `brandPressed` `#8E0000`, hero gradient `#8E0000` → `#C62828`, warm ground `#FAF7F6`). Both apps share `theme.dart` and `cplus.dart`; only the token values differ. Crimson still marks urgent blood; in the donor app an urgent appeal is told apart from the brand by its solid tag, urgency chip and progress bar, not by colour alone.

### Named Rules
- **Big and light, small and firm.** Large numbers use weight 300; nothing below 13 px is lighter than 400.
- **Tabular figures** everywhere numbers line up.
- **Sentence case.** No all-caps labels, no eyebrow/kicker above headings.
- Blood types display with a real minus sign "O−" (U+2212); stored as "O-".

## Layout

- Spacing scale 4 / 8 / 12 / 16 / 20 / 24 / 32; 72 px between major sections on the web.
- **Apps:** 18 px side margin, 18 px between blocks. Floating pill tab bar 14 px from the edges and bottom, above the system inset; content scrolls under it with bottom padding.
- **Web:** see the next subsection; the web console follows web conventions.
- **Malay room:** no fixed widths on text; chips and buttons size to content and may wrap.

### Web console: web conventions, not app conventions (decided 2026-11-26)
The web console shares the colours and Geist, but is laid out like a standard SaaS console (Stripe, Vercel, shadcn), not like the phone apps:
- **Shell:** white 240 px sidebar with grouped items (Overview, Operations, Insights, Settings), 32 px items, active item on sunken grey; a 56 px sticky top bar with the breadcrumb (group > page) and the date; content fills the width with 24–32 px padding.
- **Page head:** h1 24 / 600 with a one-line description; page actions on the right. No greeting, no dark hero card.
- **Shapes:** cards 12 px radius with a 1 px border and a 1 px shadow; buttons and inputs 8 px radius, 36 px tall (32 px small); badges stay pill-shaped.
- **Data:** a row of four KPI cards (label and small icon on top, 28 / 600 figure, one context line); charts in cards; lists of records as tables with a header row on the ground colour.
- The dark hero card, pill buttons, 24 px corners and the floating tab bar belong to the two Flutter apps only.
- **No half-width layouts (user feedback 2026-11-26).** Lists of records (events, appeals, admins, donations, donors) are full-width tables, never a 2-column grid of cards. Filters and export sit in a toolbar or the page actions, never in their own card. Settings pages (My profile) are full-width sections of label / value rows with actions in a footer, never two half cards side by side. Two cards side by side are fine only when both carry comparable content (dashboard chart + alerts, report summaries, a detail page's main column + side column).
- Shared building blocks: `components/ui/page-header.tsx` (`PageHeader`, `PageBody`, `SegmentedTabs`, `StatusBadge`, `table` classes). Every page uses them.

## Elevation & Depth

- **Cards:** `0 1px 1px rgba(17,17,19,.03), 0 4px 16px rgba(17,17,19,.04)` plus an inset 1 px hairline. Never a heavier shadow on a card.
- **Floating** (tab bar, menus, dialogs, phone frames in docs): `0 1px 2px rgba(17,17,19,.04), 0 24px 60px rgba(17,17,19,.10)`.
- **Dark hero card:** no shadow; it is already the deepest thing on the page.

## Shapes

- Cards and hero cards 24 px; small stat strips 18 px; inputs and segmented controls 16 px; nav items 10 px; buttons, chips, tags, tab bar: full pill.
- Progress bars are 4 px tall with 2 px radius (thin is premium); the recovery ring stroke is 5 px with round caps.

## Components

### Buttons
- **Primary (crimson):** only for blood actions: "I'll donate", "New appeal", "Book this drive".
- **Ink (black):** the main action everywhere else: "Record and next donor", "Save event", "Sign in".
- **Ghost:** white with hairline, secondary actions ("Cannot donate today", "Cancel").
- **Night:** `rgba(255,255,255,.1)` on the dark card ("Remind me").
- Heights 52 px (apps) / 40 px (web small). One crimson or ink button per screen.

### Hero card (signature)
Dark `night` surface, 24 px radius, 22 px padding. Holds one fact large (display number) with its context, and at most one action in the footer, separated by a night hairline. Donor: next donation date + recovery ring. Admin: the selected donor with blood-type tag and status chips. Web: overview figures + 14-day chart.

### Chips
Neutral pill with a coloured dot and a word. On the dark card: translucent white background, no border.

### Blood-type tag
Pill, 30 px tall, weight 600. Soft crimson normally; solid crimson only for an urgent appeal's type; `rgba(255,107,133,.14)` with rose text on the dark card.

### Cards and lists
White, 24 px radius, hairline + soft shadow. Lists inside a card are rows separated by hairlines with a chevron; never cards inside cards. Stats strip: one card split into equal cells by hairlines.

### Inputs
Label above (caption, ink secondary), 52 px field, 16 px radius, hairline-strong inset border; focus: 2 px ink ring. Segmented controls on sunken with the selected segment as a white raised pill.

### Navigation
- **Apps:** floating pill tab bar, white at 92%, active tab ink with white icon and label.
- **Web:** sidebar on ground; active item is a white raised pill with ink text; appeal count in crimson text.

### Charts
Bars in neutral (`#D4D4D8` on light, white 18% on night), the bar that matters (today, the short type) in crimson / rose with its value labelled. Thin gridlines, light axis labels, values drawn to scale.

### Maps
OpenFreeMap "Liberty" style in a 24 px radius frame; crimson pin.

### Empty states
One sentence and, if there is one, one action. No illustrations, no emoji.

## Do's and Don'ts

### Do:
- Put the answer to the screen's question in the dark hero card.
- Keep red for urgent blood; use ink for every other main action.
- Use real content (real drives, Malaysian places) in screenshots for the report.
- Check donor screens in Malay and at 130% font size.
- Use Material Symbols Rounded (apps) and Lucide (web), 1.5 px stroke.

### Don't:
- No gradients except the faint rose glow inside a dark hero card.
- No tinted status blocks, no coloured numbers outside the hero card's rose accent.
- No icon-in-a-square tiles, no rainbow quick actions, no coloured left-border stripes.
- No red app bars or headings; app bars are the ground colour with ink text.
- No bold large numbers; no all-caps; no emoji icons; no bounce animations (150–220 ms ease-out, respect reduced motion).
