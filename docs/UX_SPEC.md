# ParLine — UX Specification

| | |
|---|---|
| **Scope** | Flutter mobile app (Branch Staff + Area Manager); the Streamlit dashboard shares the tokens (§2.4) and the chart rules (§10) |
| **Theme** | Light mode: white rounded cards on a cool-gray canvas, one warm brand gradient for heroes and primary actions (dark mode is a v2 token set) |
| **Languages** | English (EN) and Bahasa Indonesia (ID), switchable live |
| **Design references** | Shopify Polaris (retail/merchant patterns) · Untitled UI (component structure, spacing, tabular numerals, neutral line icons, Orange ramp) · modern analytics-app shots for the visual layer (§2.4) |
| **Related** | [`PRD.md`](PRD.md) · [`API_CONTRACT.md`](API_CONTRACT.md) |

> All product names, quantities and branches in this document are fictional mock content for a simulated chain. Model accuracy figures are **never** written here. Screens that show them read `backend/artifacts/metrics.json` at runtime.

---

## 1. Design principles

1. **Thumb first, one hand.** Staff count with one hand while holding stock. Primary actions sit in the bottom 40 % of the screen, targets are ≥ 48 × 48 dp, and no flow requires a top-corner tap except "back".
2. **Honest offline.** Never pretend something is saved on the server. Every count shows where it lives: *on this phone*, *syncing*, *synced* or *needs review*.
3. **Numbers you can question.** Every recommendation shows its range (p10–p90) and a "Why this number?" path in plain language. Model trust is shown, never asserted.
4. **Status is never colour alone.** Every state is **colour + icon + text**, so it survives colour-blindness, sunlight glare and grayscale printing.
5. **Bilingual by construction.** Layouts flex for Indonesian strings that are up to 2.4× longer than English (measured, §5.2), not just the usual +30 %.

---

## 2. Design-system foundations: Polaris × Untitled UI

ParLine is not a Shopify app and does not use either system's code or assets. It borrows **proven patterns** from two mature systems and re-implements them as Flutter widgets on our own tokens.

### 2.1 Behavioural patterns from Shopify Polaris (retail / merchant)

Polaris is built for people who manage stock, orders and exceptions all day, which is exactly the job here.

| ParLine need | Polaris pattern referenced | How we adapt it on mobile |
|---|---|---|
| Inventory list with status, qty, search | **Index table / Resource list** (scannable rows, primary column, right-aligned numerics) | `InventoryRow`: name + meta on the left, tabular qty right-aligned, status badge, 72 dp rows |
| Status filters with counts | **Index filters** (tabs + filters + sort, counts on tabs) | Horizontally scrolling `FilterChip`s: "Critical 3", "Low 6"… plus a sort sheet |
| Stock status, sync state | **Badge** with *tone* (critical, warning, success, attention, info) | `StatusBadge`: pill with icon + label, tone mapped to our semantic status tokens (§3.3) |
| Offline, demo, conflict notices | **Banner** (system-level message with a clear action) | `OfflineBanner`, `DisclosureBanner`, conflict banner: title, one sentence, ≤ 1 action |
| Nothing to show | **Empty state** (explain + next action) | `EmptyState`: icon, heading, one sentence, one primary action |
| Loading | **Skeleton** page/body (layout-shaped placeholders, not spinners) | `SkeletonList` matching row geometry, static when reduce-motion is on |
| PO review with edits | **Page actions** (one primary, secondary actions) + **contextual save bar** (unsaved changes) | Sticky `BottomActionBar`: "Approve order" primary; "Modify" / "Reject" secondary; unsaved-changes state |
| Confirmation feedback | **Toast** (short, non-critical, optional undo) | `Snackbar`: "Count saved on this phone · Undo" |
| Inline validation | **Inline error** under fields | Error text + icon under the field, focus moved to it |
| Copy | **Content guidelines**: plain language, sentence case, verb + noun buttons, errors say what happened and how to fix it | All strings in §5. "Save count", never "OK". "Couldn't load inventory. Check your connection and try again." |

### 2.2 Structural references from Untitled UI (B2B SaaS)

| Area | What we take | Where in this spec |
|---|---|---|
| Component anatomy | Input = label → field (leading icon, trailing action) → hint / error text. Button hierarchy: primary, secondary, tertiary, destructive. | §7 |
| Spacing | 4 px base scale with 8 px rhythm | §3.6 |
| Type | text-xs…display-sm scale; **tabular numerals** for every number that changes or aligns (typeface: Plus Jakarta Sans, §2.3) | §3.5 |
| Radius & shadow | Radius scale; soft, low-opacity `#101828` shadows | §3.7, §3.8 |
| Palette | Cool gray ramp (`#101828` → `#F9FAFB`); Orange ramp for the brand; Pink for sync conflicts | §3.1 |
| Icons | Neutral line icons, 24 px grid, ~2 px stroke, rounded caps; icon + text, never icon alone for actions | §7.0 |

**Deliberate deviation from Untitled UI defaults (accessibility).** Untitled UI's default input border (gray-300 `#D0D5DD`) is 1.47:1 on white. That is below the WCAG 1.4.11 non-text contrast minimum (3:1) for identifying a control. ParLine uses `border-strong` (`#667085`, 4.97:1) wherever the border is what identifies the control: text inputs, the search field and the icon-only sort button. Chips and secondary (outlined) buttons use the lighter `border-default` (`#D0D5DD`) because their visible label identifies them, so the outline is decoration (WCAG 1.4.11 does not require it to reach 3:1). Dividers use `border-subtle`.

### 2.3 Originality and licensing
- No Polaris or Untitled UI code, Figma components, icons or illustrations are copied. Their icon sets, illustrations and Figma files carry their own licences.
- Icons in the app: **Material Icons, outlined variants** (bundled with Flutter, Apache-2.0), chosen to match the neutral line style. Filled variants mark the selected bottom-nav destination only.
- Typeface: **Plus Jakarta Sans** by Tokotype (SIL Open Font License 1.1), bundled in `mobile/assets/fonts/` (Regular, Medium, SemiBold, Bold) so it works offline. The licence text ships as `assets/fonts/OFL.txt` and is registered with Flutter's `LicenseRegistry`, so it appears in the app's open-source licences page. It has tabular figures (`tnum`), which every number in the app relies on.

### 2.4 Visual layer (design refresh)

The first build used a flat, utility look (white rows on gray, blue accent). The refresh keeps every behaviour above and changes only the visual layer, borrowing the composition of modern analytics and HR dashboard apps:

| Borrowed pattern | ParLine version | Kept honest by |
|---|---|---|
| Gradient hero card with one big number | `HeroCard` on Home (urgent items), Overview (money at risk) and Forecast (recommended order) | Hero numbers are real counts and totals from the current data. No trend deltas ("+15 %") are shown: the app has no time series behind those figures, so it does not invent one. |
| White rounded KPI cards with a tinted icon square | `KpiTile`, `AppCard`, `IconTile` | Tile tint follows the status tone (§3.3), so colour still means something. Icon + label + number, never colour alone. |
| Segmented control with a filled "pill" selection | `PillSegmented` (login role, language, chart view, orders tabs) | Selection is also exposed as `selected` in semantics, not only drawn. |
| Bottom nav with a top indicator line | `AppBottomNav`: 3 dp indicator, filled icon and brand label for the selected item, emphasised centre **Scan** button, count badges | Badges read aloud as "Outbox, 2 waiting". |
| Light orange accent | Deepened to Untitled UI Orange 700 `#B93815`. The bright reference orange fails 4.5:1 under white text. | Every point of the gradient is checked under white text (§3.4). |

Not borrowed: decorative charts without data, avatars of real people, and pastel colours that read as statuses.

**Dashboard (Streamlit).** The same tokens drive `.streamlit/config.toml` (brand, canvas, text inks, alert tones, Plus Jakarta Sans served from `dashboard/static/`) and `dashboard/ui.py` (CSS the theme cannot express):

| Element | Dashboard version |
|---|---|
| Hero | Gradient card with the title, provenance chips (dataset, history range, business date, KPI window) and one number: money at risk today, computed exactly as on S12 (per branch the larger of stockout and expiry risk, summed). The compact value is hidden from screen readers; the full rupiah value is read instead. |
| Disclosure | Info-tone (blue) banner directly under the hero, on every view. |
| Tabs | White pill track; the selected tab is a gradient pill. |
| KPI tiles | White cards with an icon, value, sparkline of the daily series where one exists (revenue, stockout rate, waste cost) and the change against the previous window of equal length. Rates change in percentage points, money in percent. Rising cost or stockouts show red (`inverse`). The caption under the tiles names the comparison window. |
| Cards and tables | Every chart and table sits in a white card. Tables use bilingual headers with units and format numbers in the page language (`1.234.567` / `8,9` in ID), while the values stay numeric for sorting. |
| Layout | KPI tiles and paired chart cards are CSS grids that wrap on narrow screens instead of squeezing into columns. |
| Filters | Options whose labels depend on the language get a per-language widget key, so switching language redraws the labels and keeps the chosen value. |
| Boundaries | Theme `borderColor` is `border-strong` (`#667085`), so inputs, radio rings and expanders keep a 3:1 boundary; cards drop the border and use `shadow-card`, tables use `border-subtle` lines. |

---

## 3. Design tokens

### 3.1 Colour primitives

| Ramp | 25 | 50 | 100 | 200 | 300 | 400 | 500 | 600 | 700 | 800 | 900 |
|---|---|---|---|---|---|---|---|---|---|---|---|
| **Gray** (neutral) | `#FCFCFD` | `#F9FAFB` | `#F2F4F7` | `#EAECF0` | `#D0D5DD` | `#98A2B3` | `#667085` | `#475467` | `#344054` | `#1D2939` | `#101828` |
| **Brand** (Untitled UI Orange) | — | `#FEF6EE` | — | `#F9DBAF` | `#F7B27A` | `#F38744` | — | — | `#B93815` | `#932F19` | — |
| Brand gradient end (custom, between Orange 600 and 700) | `#CF4A0C` |||||||||||
| **Info** (blue) | — | `#EFF4FF` | — | `#B2CCFF` | — | — | — | — | `#1E429F` | — | — |
| **Critical** (red) | — | `#FEF3F2` | — | `#FECDCA` | — | — | — | `#C4231A` | `#B42318` | — | — |
| **Low** (amber) | — | `#FFFAEB` | — | `#FEDF89` | — | — | — | — | — | `#93370D` | — |
| **Healthy** (green) | — | `#ECFDF3` | — | `#ABEFC6` | — | — | — | — | — | `#05603A` | — |
| **Expiry** (violet) | — | `#F4F3FF` | — | `#D9D6FE` | — | — | — | — | `#5925DC` | — | — |
| **Conflict** (pink) | — | `#FDF2FA` | — | `#FCCEEE` | — | — | — | — | `#C11574` | — | — |
| **Chart series** | slot-1 `#257DE0` (from the validated data-viz reference palette, §10) |||||||||||

### 3.2 Semantic tokens

| Token | Value | Use |
|---|---|---|
| `bg-primary` | `#FFFFFF` | Cards, sheets, list rows, chart surface |
| `bg-secondary` | `#F9FAFB` | Inset blocks inside cards (count chips, conflict tiles) |
| `bg-tertiary` | `#F2F4F7` | Neutral icon tiles, segmented-control tracks, pending badge fill |
| `bg-canvas` | `#F2F4F7` | App background behind cards. Text placed directly on it uses `text-primary` or `text-secondary` only. |
| `bg-scrim` | `#101828` @ 60 % | Behind bottom sheets and dialogs |
| `text-primary` | `#101828` | Body, titles, numbers |
| `text-secondary` | `#475467` | Meta lines, axis labels, helper text |
| `text-tertiary` | `#667085` | Placeholders, timestamps. **Not on `bg-tertiary`** (4.51:1, too close to the limit) |
| `text-on-brand` | `#FFFFFF` | Text on brand gradient / destructive fills |
| `border-strong` | `#667085` | Inputs, the search field, icon-only bordered buttons (≥ 3:1) |
| `border-default` | `#D0D5DD` | Outlines of labelled controls: chips, secondary buttons (decorative, §2.2) |
| `border-subtle` | `#EAECF0` | Dividers, skeleton blocks |
| `brand-solid` / `brand-solid-pressed` | `#B93815` / `#932F19` | Text buttons and links, selected nav label and indicator, selected chip fill, focus |
| `brand-gradient` | `#B93815` → `#CF4A0C`, top-left → bottom-right | Hero cards, primary (filled) buttons, selected segment, the centre Scan button |
| `brand-subtle` / `brand-on-subtle` / `brand-border` | `#FEF6EE` / `#B93815` / `#F9DBAF` | Brand icon tiles, the tonal "Count" button, quantity stepper buttons |
| `brand-glow` | `#F38744` | Soft radial glow in a hero corner. **Decoration only, never behind text.** |
| `brand-on-dark` | `#F7B27A` | Snackbar action text on the dark snackbar |
| `danger-solid` | `#C4231A` | Destructive button fill ("Reject order") |
| `focus-ring` | `#B93815`, 2 dp | Keyboard / switch-access focus; focused input border |
| `info` (tone) | `#1E429F` on `#EFF4FF` | Info and demo-disclosure banners (kept blue, so a disclosure never looks like a brand promotion) |

### 3.3 Semantic status tokens (colour + icon + text)

| Status | Meaning | Text/icon | Fill | Border | Icon (Flutter) | EN label | ID label |
|---|---|---|---|---|---|---|---|
| **Critical** | Out of stock, or runs out before the next delivery | `#B42318` | `#FEF3F2` | `#FECDCA` | `Icons.error_outline` | Critical | Kritis |
| **Low** | Cover below lead time + safety days | `#93370D` | `#FFFAEB` | `#FEDF89` | `Icons.arrow_circle_down_outlined` | Low | Menipis |
| **Healthy** | Within target cover | `#05603A` | `#ECFDF3` | `#ABEFC6` | `Icons.check_circle_outline` | Healthy | Aman |
| **Overstock / Expiry risk** | Perishable can't sell before expiry, or excess cover | `#5925DC` | `#F4F3FF` | `#D9D6FE` | `Icons.hourglass_bottom_outlined` (expiry) / `Icons.layers_outlined` (overstock) | Expiry risk / Overstock | Risiko kedaluwarsa / Stok berlebih |
| **Offline / Pending sync** | Saved on this phone, not yet on the server | `#344054` | `#F2F4F7` | `#D0D5DD` | `Icons.cloud_off_outlined` / `Icons.schedule_outlined` | Pending sync | Menunggu sinkron |
| Sync conflict | Server changed since this count | `#C11574` | `#FDF2FA` | `#FCCEEE` | `Icons.sync_problem_outlined` | Needs review | Perlu ditinjau |
| Synced | Server confirmed | `#05603A` | `#ECFDF3` | `#ABEFC6` | `Icons.cloud_done_outlined` | Synced | Tersinkron |
| Sync failed | Retries exhausted / server error | `#B42318` | `#FEF3F2` | `#FECDCA` | `Icons.error_outline` | Failed · retrying | Gagal · mencoba lagi |
| Info / Demo | Neutral system information, simulated-data disclosure | `#1E429F` | `#EFF4FF` | `#B2CCFF` | `Icons.info_outline` | Demo data | Data demo |

Critical and Low sit in neighbouring hue families (red, amber). They are told apart by **icon and label first**. Hue is reinforcement, never the only cue. Conflict moved from orange to pink in the design refresh, so "needs review" can never be mistaken for the orange brand accent. The brand orange is never used as a status colour.

### 3.4 Contrast verification (computed, WCAG 2.x relative luminance)

Each ratio below was computed with the WCAG formula (Milestone 1, recomputed for the design refresh). It is not estimated. Text needs ≥ 4.5:1. UI boundaries, icons and chart lines need ≥ 3:1. **Result: 39 of 39 pairs pass.** The mobile test suite re-checks these pairs against the Flutter theme (`test/core/theme_contrast_test.dart`), including 21 sampled points along the brand gradient.

| Pair | Ratio | Min | Result |
|---|---|---|---|
| text-primary `#101828` on bg-primary / bg-secondary / bg-canvas | 17.75 / 16.98 / 16.11 | 4.5 | PASS |
| text-secondary `#475467` on bg-primary / bg-secondary / bg-canvas | 7.69 / 7.36 / 6.98 | 4.5 | PASS |
| text-tertiary `#667085` on bg-primary / bg-secondary / bg-tertiary | 4.97 / 4.76 / 4.51 | 4.5 | PASS (tertiary on tertiary or canvas is avoided) |
| white on brand-solid `#B93815` / brand-pressed `#932F19` | 5.77 / 7.89 | 4.5 | PASS |
| white on brand gradient, lowest of 21 sampled points (the `#CF4A0C` end) | 4.53 | 4.5 | PASS |
| brand text `#B93815` on white / bg-canvas / brand-subtle `#FEF6EE` | 5.77 / 5.24 / 5.39 | 4.5 | PASS (links, hero chip, "Count" button) |
| stepper icon `#B93815` on brand-subtle | 5.39 | 3.0 | PASS |
| brand-on-dark `#F7B27A` on snackbar `#101828` | 9.81 | 4.5 | PASS |
| info text `#1E429F` on `#EFF4FF` (info, demo disclosure) | 8.16 | 4.5 | PASS |
| white on danger-solid `#C4231A` | 5.83 | 4.5 | PASS |
| border-strong `#667085` on white / bg-secondary | 4.97 / 4.76 | 3.0 | PASS |
| focus ring `#B93815` on white | 5.77 | 3.0 | PASS |
| Critical text on fill / on white | 6.05 / 6.57 | 4.5 | PASS |
| Low text on fill / on white | 7.21 / 7.52 | 4.5 | PASS |
| Healthy text on fill / on white | 7.26 / 7.66 | 4.5 | PASS |
| Expiry text on fill / on white | 7.02 / 7.71 | 4.5 | PASS |
| Pending text on fill / on white | 9.49 / 10.46 | 4.5 | PASS |
| Conflict text `#C11574` on fill / on white | 5.31 / 5.79 | 4.5 | PASS |
| Offline banner: white on `#344054` | 10.46 | 4.5 | PASS |
| Chart: actual line `#344054` / p50 line `#257DE0` / reference line `#475467` on white | 10.46 / 4.13 / 7.69 | 3.0 | PASS |
| Chart axis labels `#475467` on white | 7.69 | 4.5 | PASS |

Not counted, by design: `border-default` `#D0D5DD` on white is 1.47:1. It outlines only controls whose text label identifies them (§2.2).

### 3.5 Typography

**Typeface:** Plus Jakarta Sans (bundled, §2.3; falls back to the platform sans). Headings use Bold (700) for a confident, modern hierarchy; body text stays Regular. **Numerals:** every quantity, price, date, percentage and table cell uses tabular figures (`FontFeature.tabularFigures()`), so digits don't jitter while a stepper changes and columns align. Hero numbers use them too.

| Token | Size / line (sp) | Weight | Use | Flutter `TextTheme` |
|---|---|---|---|---|
| `display-sm` | 30 / 38 | 700 | App name on the login header | `displaySmall` |
| `heading-lg` | 24 / 32 | 700 | Screen titles | `headlineSmall` |
| `heading-md` | 20 / 28 | 700 | Card / section titles | `titleLarge` |
| `heading-sm` | 17 / 24 | 700 | Sheet titles, app-bar greeting title | `titleMedium` (overridden) |
| `title-sm` | 15 / 22 | 600 | Item names in cards and rows, hero card titles | `titleSmall` (overridden) |
| `body-lg` | 16 / 24 | 400 | Default body (minimum body size on mobile) | `bodyLarge` |
| `body-md` | 14 / 20 | 400 | Secondary text, meta lines | `bodyMedium` |
| `label-lg` | 16 / 24 | 700 | Buttons | `labelLarge` |
| `label-md` | 14 / 20 | 600 | Badges, chips, segments, nav labels | `labelMedium` |
| `label-sm` | 12 / 16 | 500 | Captions, axis ticks (12 sp is the floor) | `labelSmall` |
| `numeric-hero` | 36 / 44 | 700, tnum, white | The one big number on a hero card | custom |
| `numeric-xl` | 40 / 48 | 700, tnum | Count-sheet quantity | custom |
| `numeric-lg` | 24 / 32 | 700, tnum | KPI tiles | custom |
| `numeric-md` | 16 / 24 | 700, tnum | Qty in rows, stat strips and tables | custom |

Sentence case everywhere. No all-caps labels: they hurt readability and translate badly.

### 3.6 Spacing, grid and layout

4 pt base, 8 pt rhythm.

| Token | `space-0` | `space-1` | `space-2` | `space-3` | `space-4` | `space-5` | `space-6` | `space-8` | `space-10` | `space-12` | `space-16` |
|---|---|---|---|---|---|---|---|---|---|---|---|
| dp | 0 | 4 | 8 | 12 | 16 | 20 | 24 | 32 | 40 | 48 | 64 |

- **Phone (360–430 dp):** 16 dp side margins, 12 dp gutters, 4-column grid. Sections separated by 24 dp. Card padding 16 dp (20 dp on hero cards). KPI tiles sit in a 2 × 2 grid and fall back to one column when a tile would be narrower than 140 dp.
- **Tablet (≥ 600 dp):** navigation rail, 24 dp margins, 8-column grid. The manager overview uses a two-pane layout (branch list | branch detail).
- **Component heights:** touch targets ≥ 48 dp. Item cards ≥ 72 dp. Filled and outlined buttons 52 dp. Search field 56 dp. Segments ≥ 48 dp. Bottom navigation ≥ 64 dp per item + safe area.

### 3.7 Radius

| Token | dp | Use |
|---|---|---|
| `radius-xs` | 4 | Checkboxes, chart tooltips, coverage bars |
| `radius-sm` | 8 | Small (32 dp) icon tiles, tooltips |
| `radius-md` | 12 | Buttons, inputs, icon tiles ≥ 40 dp, snackbars |
| `radius-lg` | 16 | Banners, item cards, tiles inside sheets |
| `radius-xl` | 20 | Cards and KPI tiles |
| `radius-xxl` | 28 | Hero cards; top corners of bottom sheets and the bottom action bar |
| `radius-full` | 999 | Status badges, chips, segments, avatar |

### 3.8 Elevation (Untitled-UI-style soft shadows; shadow colour `#101828`)

Cards are separated from the canvas by colour and a very soft shadow, not by borders.

| Token | Shadow (x y blur spread @ opacity) | Use |
|---|---|---|
| `shadow-none` | none | Content inside a card |
| `shadow-card` | 0 1 2 0 @ 4 % + 0 8 24 −6 @ 6 % | Cards, KPI tiles, item cards |
| `shadow-raised` | 0 −6 24 −4 @ 8 % | Bottom navigation and the sticky bottom action bar (cast upwards) |
| `shadow-brand` | 0 12 24 −8, brand `#B93815` @ 30 % | Under hero cards (a warm glow instead of gray) |
| Sheets, dialogs | Material default + `bg-scrim` | Bottom sheets and dialogs |

### 3.9 Motion

| Token | Duration | Easing | Use |
|---|---|---|---|
| `motion-fast` | 100 ms | standard `cubic(0.2, 0, 0, 1)` | Press feedback, badge swaps |
| `motion-base` | 200 ms | standard | Chip selection, banner in/out |
| `motion-slow` | 300 ms | emphasized-decelerate | Bottom sheets, page transitions |

When `MediaQuery.disableAnimations` is true, durations drop to 0. Skeletons are always static (no shimmer). Scan success uses haptic feedback (`HapticFeedback.mediumImpact`) plus a visual check, never sound alone.

### 3.10 Interaction states

| State | Treatment |
|---|---|
| Pressed | 8 % `text-primary` overlay (ink ripple) |
| Focused | 2 dp `focus-ring` with 2 dp offset, on every focusable element |
| Selected | Chip: `brand-solid` fill, white label and check icon. Segment: brand-gradient pill, white label (animated 200 ms, instant with reduce-motion). Nav: 3 dp top indicator, filled icon, `brand-solid` label. |
| Disabled | Only while an action is in flight, or when it is impossible offline. Always paired with a reason ("Connect to approve orders"). Otherwise buttons stay enabled and validate on tap (Polaris guidance: don't hide *why* something can't be done). |
| Loading (button) | Inline 20 dp spinner + present-participle label ("Saving…"). Width is locked to avoid layout shift. |
| Error (field) | 2 dp `#B42318` border + `Icons.error_outline` + error text below. Focus moves to the field and the error is announced. |

### 3.11 Token export (source of truth for `mobile/lib/core/theme/tokens.dart`)

```json
{
  "color": {
    "bg": { "primary": "#FFFFFF", "secondary": "#F9FAFB", "tertiary": "#F2F4F7", "canvas": "#F2F4F7" },
    "text": { "primary": "#101828", "secondary": "#475467", "tertiary": "#667085", "onBrand": "#FFFFFF" },
    "border": { "strong": "#667085", "default": "#D0D5DD", "subtle": "#EAECF0" },
    "brand": {
      "solid": "#B93815", "solidPressed": "#932F19", "subtle": "#FEF6EE", "onSubtle": "#B93815",
      "border": "#F9DBAF", "gradient": ["#B93815", "#CF4A0C"], "glow": "#F38744", "onDark": "#F7B27A"
    },
    "danger": { "solid": "#C4231A" },
    "status": {
      "critical":  { "fg": "#B42318", "bg": "#FEF3F2", "border": "#FECDCA" },
      "low":       { "fg": "#93370D", "bg": "#FFFAEB", "border": "#FEDF89" },
      "healthy":   { "fg": "#05603A", "bg": "#ECFDF3", "border": "#ABEFC6" },
      "expiry":    { "fg": "#5925DC", "bg": "#F4F3FF", "border": "#D9D6FE" },
      "pending":   { "fg": "#344054", "bg": "#F2F4F7", "border": "#D0D5DD" },
      "conflict":  { "fg": "#C11574", "bg": "#FDF2FA", "border": "#FCCEEE" },
      "info":      { "fg": "#1E429F", "bg": "#EFF4FF", "border": "#B2CCFF" }
    },
    "chart": { "series1": "#257DE0", "band": "#257DE0@12%", "actual": "#344054", "reference": "#475467", "grid": "#EAECF0" }
  },
  "space": [0, 4, 8, 12, 16, 20, 24, 32, 40, 48, 64],
  "radius": { "xs": 4, "sm": 8, "md": 12, "lg": 16, "xl": 20, "xxl": 28, "full": 999 },
  "shadow": { "card": "0 1 2 0 #101828@4%, 0 8 24 -6 #101828@6%", "raised": "0 -6 24 -4 #101828@8%", "brand": "0 12 24 -8 #B93815@30%" },
  "minTouchTarget": 48,
  "font": { "family": "Plus Jakarta Sans", "numeric": "tnum" }
}
```

---

## 4. Accessibility requirements

| # | Requirement | How it's verified |
|---|---|---|
| A1 | Text contrast ≥ 4.5:1; UI boundaries, icons and chart lines ≥ 3:1 | §3.4 computed; Flutter `theme_contrast_test.dart` |
| A2 | Touch targets ≥ 48 × 48 dp, ≥ 8 dp apart | Flutter `androidTapTargetGuideline` / `iOSTapTargetGuideline` in widget tests |
| A3 | Status = colour + icon + text | `StatusBadge` has no colour-only variant |
| A4 | Every icon button has a `Semantics`/`tooltip` label. Decorative icons are excluded from semantics. | `labeledTapTargetGuideline` in widget tests |
| A5 | Text scaling: **no clipping or overflow at 1.3×**; layout reflows (wraps, does not truncate critical numbers) up to 2.0× | Widget test at `TextScaler.linear(1.3)` on hero screens |
| A6 | Screen-reader order matches visual order. Sheets trap focus. Banners use live regions (`SemanticsService.announce`) when queue or sync state changes. | Manual TalkBack/VoiceOver pass `[TO_BE_MEASURED]` |
| A7 | Charts have a visible text summary + semantics label; data also available as a list | §10 |
| A8 | No time limits, no gesture-only actions (swipe actions duplicate visible buttons) | Design review |
| A9 | Errors: identify the field, say what happened, say how to fix it | Copy review (§5) |
| A10 | Respect reduce-motion and bold-text settings | §3.9 |

---

## 5. Content and localisation

### 5.1 Voice
Plain, calm, specific, in the style of Polaris content guidelines. Buttons are **verb + noun** ("Save count", "Approve order"). Errors say *what happened* and *what to do*. Never blame the user. Units are always shown (`12 pcs`). Uncertainty is phrased as a range: "likely 96–151".

### 5.2 Measured EN → ID expansion

Measured on the core UI glossary in Milestone 1 (character counts):

| EN | ID | EN chars | ID chars | Δ |
|---|---|---|---|---|
| Sync now | Sinkronkan sekarang | 8 | 19 | **+138 %** |
| Low | Menipis | 3 | 7 | **+133 %** |
| Synced | Tersinkron | 6 | 10 | **+67 %** |
| Expiry risk | Risiko kedaluwarsa | 11 | 18 | **+64 %** |
| Likely range | Rentang kemungkinan | 12 | 19 | **+58 %** |
| Save count | Simpan hitungan | 10 | 15 | **+50 %** |
| Keep my count | Pakai hitungan saya | 13 | 19 | **+46 %** |
| Overstock | Stok berlebih | 9 | 13 | **+44 %** |
| Pending sync | Menunggu sinkron | 12 | 16 | **+33 %** |
| Use server count | Pakai hitungan server | 16 | 21 | **+31 %** |
| Needs review | Perlu ditinjau | 12 | 14 | +17 % |
| Recommended order | Rekomendasi pesanan | 17 | 19 | +12 % |
| Why this number? | Mengapa angka ini? | 16 | 18 | +12 % |
| You're offline · 3 counts queued | Anda offline · 3 hitungan dalam antrean | 32 | 39 | +22 % |
| Critical / Healthy / Out of stock | Kritis / Aman / Stok habis | 8 / 7 / 12 | 6 / 4 / 10 | −25 % / −43 % / −17 % |

**Finding:** 10 of the 28 measured strings exceed +30 %, and the worst are the *shortest* labels (median +12 %, max +138 %). The usual "+30 % buffer" rule is therefore not enough for badges and buttons. Rules:
- No fixed-width buttons, badges or chips. Everything sizes to content and wraps to 2 lines before truncating.
- Bottom-bar buttons are full width and stack vertically when the content no longer fits side by side.
- Dense spots get an approved ID short form, e.g. "Sinkronkan" (+25 %) instead of "Sinkronkan sekarang" in the app bar. The long form stays in the outbox screen.
- Numbers and SKU names are never truncated. Meta text truncates first.

### 5.3 Glossary (selected)

| Concept | EN | ID |
|---|---|---|
| Stock count | Stock count | Hitung stok |
| Outbox | Outbox | Antrean kirim |
| Sync now | Sync now | Sinkronkan sekarang / Sinkronkan |
| On hand | On hand | Stok tersedia |
| Expiring within 48 hours | Expiring within 48 hours | Kedaluwarsa dalam 48 jam |
| Recommended order | Recommended order | Rekomendasi pesanan |
| Likely range (p10–p90) | Likely range | Rentang kemungkinan |
| Why this number? | Why this number? | Mengapa angka ini? |
| Reason for change | Reason for change | Alasan perubahan |
| Approve / Modify / Reject | Approve order / Modify / Reject order | Setujui pesanan / Ubah / Tolak pesanan |
| Demo disclosure | Demo data — simulated for a fictional chain, not real business results. | Data demo — simulasi untuk jaringan toko fiktif, bukan hasil bisnis nyata. |

### 5.4 Formats
- **Currency:** EN `IDR 1,250,000` / compact `IDR 1.3M`. ID `Rp 1.250.000` / compact `Rp 1,3 jt`. The full value always appears in tooltips and screen-reader labels.
- **Dates:** EN `Tue, 1 Dec` / ID `Sel, 1 Des`. Relative time for sync ("2 min ago" / "2 mnt lalu").
- **Decimals:** forecasts shown as whole units (`≈ 121 pcs`). Decimals only in the Model Accuracy panel.

---

## 6. Navigation and information architecture

```mermaid
flowchart TD
  L[S01 Login] -->|branch_staff| SH[Staff shell]
  L -->|area_manager| MH[Manager shell]
  subgraph SH[Staff bottom nav]
    H[S05 Home] --- I[S06 Inventory] --- SC[S07 Scan] --- O[S10 Outbox] --- ST[S02 Settings]
  end
  H --> E[S09 Expiry list]
  I --> C[S08 Count sheet]
  SC --> C
  O --> CR[S11 Conflict sheet]
  subgraph MH[Manager bottom nav]
    OV[S12 Overview] --- PL[S15 Orders] --- MA[S18 Accuracy] --- ST2[S02 Settings]
  end
  OV --> BD[S13 Branch detail] --> FD[S14 Forecast & Why]
  PL --> PR[S16 PO review] --> RS[S17 Reason sheet]
  ST --> SL[S03 Sync log]
  ST --> AB[S04 About & disclaimer]
```

- **Staff (5 destinations):** Home · Inventory · **Scan** (centre, emphasised as a gradient button) · Outbox (badge = entries not yet synced, conflicts included) · Settings.
- **Manager (4 destinations):** Overview · Orders (badge = drafts waiting for a decision) · Accuracy · Settings.
- **Bottom nav (`AppBottomNav`):** white bar with `shadow-raised`; the selected item gets a 3 dp top indicator, a filled icon and a `brand-solid` label. Badges cap at "99+" and are part of the item's semantics label ("Orders, 1 waiting").
- **App bar:** canvas-coloured, no elevation. On the first tab it shows a greeting (initials avatar, "Welcome back", branch name for staff or the manager's name); other tabs show a large left-aligned title. Trailing slot (both roles): `SyncStatusPill`. Simulated-data disclosure appears in the login card, Settings and About, and on the manager Overview.

---

## 7. Component library

### 7.0 Icon rules
24 dp icons in a 48 dp hit area, Material Icons *outlined* (neutral line style, Untitled UI-like). Icons pair with text for actions. Icon-only buttons need a tooltip and a semantics label.

| Component | Anatomy | Variants / states | References |
|---|---|---|---|
| `StatusBadge` | Pill: 16 dp icon + `label-md` text, 4/8 dp padding, `radius-full`, 1 dp status border | critical, low, healthy, expiry, overstock, pending, conflict, synced, failed, info | Polaris Badge tone; Untitled UI pill badge with icon |
| `OfflineBanner` | Rounded dark (`#344054`) pill under the app bar: cloud-off icon, "You're offline · {n} counts queued", trailing "Sync now" text button | offline-empty-queue, offline-with-queue, back-online-syncing (auto-dismiss after success) | Polaris Banner |
| `DisclosureBanner` | Info tone: icon + one sentence, optional "Learn more" → S04 | Login (not dismissible), Settings, About | Polaris Banner (info) |
| `SyncStatusPill` | Icon + short label in the app bar; tap → Outbox | synced, pending(n), syncing (animated icon; static when reduce-motion is on), conflict(n), failed(n) | Polaris Badge |
| `SearchField` | Label, leading search icon, input, trailing **scan** icon button (48 dp, brand colour) that turns into a clear button once something is typed. A separate 56 dp square sort button sits to its right. | default, focused, with value (clear button), no-results | Untitled UI input with leading icon + trailing action |
| `FilterChipRow` | Horizontally scrolling stadium chips: status icon + label + count ("Critical 3") | unselected (white, `border-default`), selected (brand fill, white label + check), zero-count (still tappable, shows the empty state) | Polaris IndexFilters tabs with counts |
| `InventoryRow` | An item card (`radius-lg`): neutral category `IconTile` (44 dp), name (`title-sm`) + meta (SKU · category · "exp. 2 Dec") + `StatusBadge`. Right: qty (`numeric-md`) + unit, and a tonal "Count" button (`brand-subtle`, ≥ 48 dp hit area). | default, pending-sync (pending badge + local qty), conflict | Polaris ResourceItem / IndexTable row |
| `QtyInput` | `numeric-xl` value centred. 56 dp **−** and **+** tonal buttons (`brand-subtle` fill, `brand-border` outline) at thumb height. Tapping the value opens the numeric keypad. Long-press accelerates. | valid, error (not a whole number, > 9,999), soft-warning (differs > 50 % from expected: "Much lower than expected (~24). Double-check?"), but saving is still allowed | Untitled UI input anatomy |
| `KpiTile` | White card (`radius-xl`, `shadow-card`): tone-tinted `IconTile`, chevron when it navigates, value (`numeric-lg`), label, optional divider + provenance footnote. No trend delta unless the data has a real series behind it. Tappable tiles keep their tap action in semantics. | default, tappable, unavailable ("—" + reason) | Untitled UI metric card |
| `AppCard` | White surface, `radius-xl`, `shadow-card`, 16 dp padding, optional ink tap | static, tappable | Untitled UI card |
| `HeroCard` | Brand-gradient surface (`radius-xxl`, `shadow-brand`) with a decorative glow in the top-right corner (never behind text). Header row (title + white date chip, wraps at large text sizes), one `numeric-hero` number, a caption, optional white progress bar or chips. All content is white. | per screen: Home, Overview, Forecast | Analytics-app hero card (§2.4) |
| `IconTile` | Rounded square (40 dp default) with a 55 % icon | brand, neutral (categories), tone (status) | Untitled UI featured icon |
| `PillSegmented` | `radius-full` track, segments ≥ 48 dp, the selected one a gradient pill with a white label; optional leading icon | 2–3 segments; announced as selectable buttons in a mutually exclusive group | Untitled UI button group |
| `AppBottomNav` | See §6 | staff (5 items, Scan emphasised), manager (4 items) | Material navigation bar, restyled |
| `SectionHeader` | `heading-md` title + optional text-button action ("See all"); header semantics | with / without action | Untitled UI section header |
| `ExplainabilityCard` | Title "Why this number?". Up to 3 reasons, each an icon + one sentence with bold tabular numbers. Expandable "How it's calculated". Footnote with the model's backtest p90 coverage, read from `metrics.json`. | waste-cap highlight, ON_HAND_COVERS ("No order needed") | — |
| `ForecastBandChart` | See §10.1 | daily, cumulative-cover | — |
| `ReasonSheet` | Bottom sheet: title, PO/item context, reason chips, multi-line field (required, 0/500 counter), destructive or primary CTA | modify, reject, validation error | Polaris Modal + InlineError |
| `ConflictCard` | Two stacked tiles: "Your count 12 · 07:40 on this phone" vs "Server 9 · updated by Demo Manager 07:35". Two full-width buttons: "Keep my count (12)" (primary) / "Use server count (9)" (secondary). | default, resolving (spinner), resolved | Polaris Banner (warning) content model |
| `EmptyState` | Brand icon in a 72 dp `brand-subtle` circle, `heading-md`, one sentence, one primary action | per screen (§9) | Polaris EmptyState |
| `ErrorState` | Icon, title ("Couldn't load inventory"), cause + fix sentence, "Try again" button, "Showing saved data from 07:42" if a cache exists | network, server (5xx), auth-expired (→ login) | Polaris Banner (critical) + content guidelines |
| `SkeletonList` | n white cards shaped like the target rows, with `border-subtle` blocks | static | Polaris Skeleton |
| `BottomActionBar` | Sticky white bar, `radius-xxl` top corners, `shadow-raised`, safe-area padded. One primary (full width, gradient), up to 2 secondary. | default, unsaved-changes ("2 changes · Discard"), loading | Polaris Page actions + Contextual save bar |
| `Snackbar` | One line + optional action ("Undo"), 5 s, above the bottom bar | info, success | Polaris Toast |

---

## 8. Screen inventory (18 screens)

| # | Screen | Role | Purpose | Primary data (API) |
|---|---|---|---|---|
| S01 | Login + demo role switcher | Shared | Sign in, or pick a demo role. Mock-mode toggle. Simulated-data disclosure. | `POST /auth/login` / fixtures |
| S02 | Settings | Shared | Language EN/ID (live), data mode (Live / Demo mock), links to Sync log and About, sign out | local |
| S03 | Sync log | Shared | Chronological sync attempts: time, sent, accepted, duplicate, conflict, failed, error text | local Drift |
| S04 | About & data disclaimer | Shared | What is simulated, data window, model provenance, open-source licences | `GET /analytics/kpis` → `provenance` |
| S05 | Home / Shift alerts | Staff | Today's critical/low/expiring counts, top urgent SKUs, conflict banner first | `GET /branches/{id}/inventory` (cached) |
| S06 | Inventory list | Staff | Search, status chips with counts, sort, barcode lookup, tap → count | `GET /branches/{id}/inventory` |
| S07 | Barcode scanner + manual fallback | Staff | Scan EAN-13 → count sheet. Permission rationale/denied → manual search. | `?barcode=` lookup / cache |
| S08 | Quick stock count sheet | Staff | One-handed qty entry, save to outbox | Drift `sync_outbox` |
| S09 | Expiry alert list | Staff | Units expiring ≤ 48 h, sorted by expiry then qty | inventory (cached) |
| S10 | Offline outbox | Staff | Queue with per-item state, "Sync now", retry info | Drift + `POST /stock-counts/batch` |
| S11 | Conflict resolution sheet | Staff | Keep mine vs. accept server | batch result `server_snapshot` |
| S12 | Multi-branch exception overview | Manager | Branches sorted by money at risk; per-status counts | `GET /branches` |
| S13 | Branch detail | Manager | Branch KPIs, exception list (critical first), "Create PO draft" | inventory + recommendations + `POST /purchase-orders` |
| S14 | Forecast & "Why this number?" | Manager | Band chart, recommended qty, costs, reasons | `GET /forecasts/recommendations?sku_id=&include_daily&include_history` |
| S15 | Purchase orders list | Manager | Drafts first, then decided; status badges | `GET /purchase-orders` |
| S16 | PO draft review | Manager | Line items with recommended qty + range, inline edit, approve/modify/reject | `GET /purchase-orders/{id}` |
| S17 | Modify / reject reason sheet | Manager | Mandatory reason with chips + free text | `POST /purchase-orders/{id}/decision` |
| S18 | Model accuracy & coverage panel | Manager | MASE, WAPE, pinball p90, coverage vs target, calibrated vs uncalibrated, backtest design | `GET /analytics/kpis` → `model_accuracy` |

### 8.1 Screen specifications

**S01 Login + demo role switcher.** Top: a brand-gradient header (rounded bottom corners) with the app mark, app name, a one-line tagline and the EN/ID switch as a white pill. A white form card overlaps the header: `heading-lg` "Sign in to ParLine", `DisclosureBanner` (not dismissible): "Demo accounts · simulated data for a fictional retail chain." `PillSegmented` **Demo role**: "Branch staff" / "Area manager". Selecting one fills the demo username, so a recruiter never needs credentials in mock mode. Username + password fields (Untitled UI anatomy). Switch **"Demo/Offline mock mode"** with helper text "Uses built-in sample data. No server needed." Full-width primary "Sign in" in a sticky `BottomActionBar`, so it stays in the thumb zone however tall the header and form are. Errors: invalid credentials (inline, field-agnostic text), server unreachable → "Can't reach the server. Turn on mock mode to explore with sample data." with a button that does exactly that.

**S02 Settings.** Profile card on top (initials avatar, name, role · branch, and a "Demo" badge for demo accounts), then grouped white cards: *Language* (`PillSegmented` English / Bahasa Indonesia, applies instantly; the semantics announcement is in the new language). *Data* (current mode + "Switch to demo mock data"). *Sync* (last sync time, → S03). *About* (→ S04). *Account* (name, role, branch, "Sign out"; warns if the outbox is not empty: "3 counts haven't synced. Sign out anyway? They stay on this phone.").

**S03 Sync log.** A reverse-chronological list. Each entry shows the time, trigger (auto / manual / reconnect), result counts with icons, and error text (expandable). Empty state: "No sync attempts yet."

**S04 About & data disclaimer.** Provenance card: dataset id, simulated window, seed, generator, business date (from `provenance`). Model card: model name, calibration window, "Metrics come from metrics.json generated by forecasting.py". Usability-research status: "Usability testing: [TO_BE_MEASURED]". Licences.

**S05 Home / Shift alerts.** App-bar greeting with the branch name. If conflicts exist, a conflict banner sits at the top ("2 counts need review"). A `HeroCard` "Needs attention" with the business date chip, the number of items whose status is not Healthy out of all items, and a white progress bar with the healthy share ("23 items healthy (46 %)"). Below it a 2 × 2 grid of `KpiTile`s: Critical · Low · Expiring ≤ 48 h · Overstock, each tappable to a pre-filtered list. "Most urgent now" (with "See all") shows the top 5 `InventoryRow`s; at 1.3× text it sits below the fold. Emphasised **Scan** in the bottom nav centre. Freshness line: "Updated 07:42 · from saved data" when offline.

**S06 Inventory list.** Sticky header: `SearchField` (trailing scan button) + `FilterChipRow` (All 50 · Critical 3 · Low 6 · Expiry risk 6 · Healthy 35) + sort button. Infinite list of `InventoryRow`s (page size 25). Rows with pending local counts show the local qty and a *Pending sync* badge.

**S07 Barcode scanner + manual fallback.** Full-bleed camera with a 280 × 160 dp scan window and a high-contrast corner frame. Instruction line: "Point at the barcode". Torch toggle (48 dp). On success: haptic, check animation, open S08. **The bottom half always holds "Search instead" (full width).** Unknown code: sheet "No item with barcode 2000000000992" + "Search by name" prefilled. Permission flow: rationale before the OS prompt. Denied → inline panel (see §9). No camera hardware → straight to search.

**S08 Quick stock count sheet.** Bottom sheet over S06/S07 (keeps context). Header: SKU name, SKU · unit, current *expected* qty ("System: 12 pcs · v4"). Centre: `QtyInput`. Below: optional note (collapsed). `BottomActionBar`: **"Save count"** (primary, full width). After saving: snackbar "Saved on this phone · will sync" + Undo (removes the outbox entry while it is still `pending`). With the keypad closed, all controls sit in the lower 50 % of the screen.

**S09 Expiry alert list.** Grouped by "Today" / "Tomorrow". Rows show units expiring, earliest expiry date and on-hand qty, with an expiry badge. Action: "Count" (re-verify). Empty: "Nothing expires in the next 48 hours."

**S10 Offline outbox.** Summary card: "3 pending · 1 needs review · last sync 07:38". Primary **"Sync now"** (full width; while offline it reads "Sync when online" and queues an automatic attempt). List of entries: SKU, counted qty, time, state badge (pending / syncing / synced / needs review / failed · retry in 30 s), retry count. Conflicted entries are pinned to the top and open S11.

**S11 Conflict resolution sheet.** Title "This item changed while you were offline". `ConflictCard`. Helper text: "Keep yours if you just counted it. Use the server count if someone recounted after you." Choosing resolves the entry and announces the result. Neither option is pre-selected.

**S12 Multi-branch exception overview.** A `HeroCard` "Money at risk" with the business date: the total (IDR compact, full value in the semantics label), "at risk across {n} branches today (simulated)", and white chips for open drafts and critical items. Branch cards are ordered by `max(stockout_risk_idr, expiry_risk_idr)`. Each branch card shows a store `IconTile`, the name, primary-risk badge (Stockout risk / Expiry risk), money at risk (`numeric-lg`, IDR compact), status counts (icon + number + label), open PO drafts, last count time. Tap → S13.

**S13 Branch detail.** A "Last 28 days" stat strip: one card with stockout rate, waste cost and est. lost sales in three columns split by hairlines; when the text scale makes the columns too narrow, it switches to stacked label/value rows so no number wraps. Then the exception list grouped Critical → Low → Expiry risk, each row with its recommended qty in a brand-tinted block. Primary CTA "Create PO draft". If a draft exists: "Review draft PO-1001".

**S14 Forecast & "Why this number?".** Header: SKU, branch, status badge. **Recommendation block:** a `HeroCard` "Recommended order" with "Order 108 pcs" (`numeric-hero`), "likely need 96–151 over 7 days" (range), and below a hairline the cost line "Est. stockout risk Rp 81 rb · waste risk Rp 54 rb". Chart card: visible text summary, `PillSegmented` *Daily demand* / *Stock cover*, "Show as list", legend, `ForecastBandChart`. `ExplainabilityCard`. Footnote: "Range = calibrated p10–p90. Backtest p90 coverage: {from metrics.json}".

**S15 Purchase orders list.** `PillSegmented`: Drafts (count) · Decided. Cards: receipt `IconTile`, PO number + branch, item count · created date, status badge, recommended value (IDR compact, full value in semantics), chevron.

**S16 PO draft review.** Header: branch, horizon, service level, created by and when. Line items: name, recommended qty (editable `QtyInput` in compact mode), range, waste-cap chip if applied. An edited line shows "Changed from 30" + a reason-needed marker. `BottomActionBar`: unchanged → "Approve order" primary + "Reject" tertiary-destructive. With changes → "Save changes (2)" primary, which opens S17 in modify mode, + "Discard". Offline: actions disabled with the explanation "Connect to decide on orders. Decisions aren't queued offline, so two managers can't approve the same order twice."

**S17 Modify / reject reason sheet.** Title "Why are you changing this order?" / "Why are you rejecting this order?". Reason chips (multi-select, they prefill the text): Planned promotion · Supplier shortage · Branch event or closure · Storage limit · Forecast looks wrong. Text field "Reason (required)" with a 0/500 counter. CTA: "Save changes" (primary) or "Reject order" (`danger-solid`). Validation: an empty or whitespace-only reason shows inline "Add a reason so the team knows why this changed." and the server's `OVERRIDE_REASON_REQUIRED` maps to the same message. Note: "This reason is saved to the audit log with your name."

**S18 Model accuracy & coverage panel.** Plain-language intro: "How often the real demand stayed under our p90 'safe' number in past tests. Target: 90 %." Coverage bar chart (§10.2) with a 90 % target line. Metrics table per method: MASE, WAPE, pinball p90, p90 coverage, p10–p90 coverage. Backtest design card: origins, horizon, calibration window, "evaluated on simulated data". "Why calibration matters" explainer comparing the uncalibrated buffer with conformal. Every number is read from `metrics.json`. If it is missing: "Model metrics aren't available yet. Run forecasting.py to generate them."

---

## 9. Mandatory edge-case states

Every core screen implements the applicable states below. "—" means the state cannot occur on that screen, with the reason given.

| Screen | Loading skeleton | Empty state | API error + retry | Offline banner + queued count | Camera permission denied | Sync conflict |
|---|---|---|---|---|---|---|
| S05 Home | 3 KPI skeletons + 5 row skeletons | "All stock looks healthy. Nothing urgent this shift." + "View inventory" | Cached data + error banner "Couldn't refresh. Showing data from 07:42." + "Try again" | Banner "You're offline · {n} counts queued" | — (no camera) | Conflict banner pinned on top → S10 |
| S06 Inventory | 8 row skeletons under the real header | No match: "No items match 'croisant'. Check the spelling or scan the barcode." + "Clear search". Zero-count filter: "No items are {status} right now." | Full-screen `ErrorState` if no cache; else banner over cached list | Banner + pending badges on affected rows | — | Row shows *Needs review* badge; tap → S11 |
| S07 Scanner | Camera warming: dark frame + "Starting camera…" | — (unknown code handled as not-found sheet) | Lookup fails online → falls back to cached barcode index silently **and says so**: "Matched from saved data" | Works offline against the cached barcode index; banner shown | **Panel:** "Camera access is off. You can still search by name or SKU." Primary "Search instead", secondary "Open settings" (when permanently denied) | — |
| S08 Count sheet | — (local) | — | Never blocks: saving is local-first | Snackbar after save: "Saved on this phone · will sync" | — | If this SKU already has a conflict: inline warning "An earlier count needs review" + link |
| S10 Outbox | Short skeleton while reading Drift | "Everything's synced. Counts you save offline will wait here." | Per-entry `failed` badge with `last_error`; "Retry now"; automatic exponential backoff (2 s, 4 s, 8 s … max 5 min) | Header "Offline · will sync automatically when you're back online" | — | Conflicted entries pinned to top with *Needs review* → S11 |
| S11 Conflict sheet | Spinner in the chosen button while resolving | — | Keep-mine retry fails → entry returns to *failed*; message explains and offers retry | Keep mine while offline → queued as a new pending event; sheet explains | — | *This screen is the resolution* |
| S12 Overview | 5 branch-card skeletons | "No exceptions across your branches today." | Cached overview + banner; full `ErrorState` without cache | Read-only banner: "Offline · showing data from 07:42" | — | — (manager view) |
| S13 Branch detail | KPI + list skeletons | "No exceptions in {branch}." + "View all items" | Same pattern as S12 | Read-only; "Create PO draft" disabled with reason | — | — |
| S14 Forecast detail | Chart-shaped skeleton + text skeleton | `ON_HAND_COVERS`: "No order needed. Current stock covers expected demand." | `FORECASTS_UNAVAILABLE`: "Forecasts aren't ready yet." + retry; generic error + retry | Cached forecast with its date; banner | — | — |
| S16 PO review | Line-item skeletons | Draft with 0 items can't exist (API `NOTHING_TO_ORDER`); list empty → "No drafts to review." | `PO_NOT_DRAFT` (409): "This order was already decided by {name}." + "View decision" | Decisions disabled with explanation; edits kept locally until online | — | — (server-side 409 handled as above) |
| S18 Accuracy | Table + chart skeletons | `model_accuracy_status = unavailable` → "Run forecasting.py to generate metrics." | Error + retry | Cached metrics with date | — | — |

---

## 10. Data visualisation

These rules apply to the Flutter charts (`fl_chart`) and the Streamlit dashboard. Colours come from the validated reference palette of the data-viz method. Only slot 1 (`#257DE0`) is used on mobile, and at most 3 categorical slots on the dashboard. **No dual axes, no pie charts.** Text always uses text tokens, never the series colour.

### 10.1 `ForecastBandChart` (S14; mobile only in this version)

**Never mix units on one axis.** A "current stock" level (units on hand) cannot honestly share a y-axis with *daily* demand (units per day). The chart therefore has two views behind one segmented control:

| View | X | Y (starts at 0) | Marks |
|---|---|---|---|
| **Daily demand** (default) | last 28 days + horizon | units per day | Actual sales: 2 dp line `#344054`. Sold-out days: hollow 8 dp markers + legend "Sold out — true demand was higher". p50: 2 dp line `#257DE0`. p10–p90: `#257DE0` at 12 % fill, no stroke. "Today": 1 dp vertical hairline `#475467` labelled "Today". |
| **Stock cover** | horizon days | cumulative units | Cumulative p50 line + cumulative p10–p90 band. **Current-stock reference line**: 1.5 dp dashed `#475467` (6 on / 4 off) ending in the label "On hand 12". Optional second dashed line "On hand + on order". The crossing point is annotated: "Runs out ~Wed". |

- Legend above the plot (≥ 2 series). The p50 and range are also labelled directly at the right edge.
- Gridlines: 1 dp solid `#EAECF0`, horizontal only. Axis labels: `label-sm` `#475467`, tabular.
- **Text alternative** (visible above the chart, also the semantics label): "Next 7 days: about 121 pcs expected, likely between 96 and 151. Current stock of 12 lasts about 0.7 days."
- Interaction: tap or drag to show a crosshair tooltip (date, actual, p50, range). The hit area is the full column (≥ 48 dp wide). "Show as list" toggles a plain data list.

### 10.2 Coverage chart (S18, dashboard tab 3)
One mark per method, **single hue** `#257DE0`, in a fixed logical order: Seasonal naive → AutoETS → LightGBM raw → LightGBM + error buffer → LightGBM + conformal. A dashed reference line at **90 %** ends in the label "Target 90 %". The full metrics table always sits below the chart.

- **Mobile (S18):** horizontal bars, ≤ 24 dp thick, on a light 0–100 % track (bars must start at zero). The value label sits just after the track, clear of the dashed 90 % target line, because every method lands close to that line.
- **Dashboard:** a dot plot (12 px markers with a 2 px surface ring and value labels). Coverage values sit in a narrow 87–91 % band; a dot plot can use a zoomed axis honestly, whereas a bar with a non-zero baseline would exaggerate the gaps.

### 10.3 Dashboard-only charts (as built)
Every chart is a single y-scale, uses at most two categorical slots, and has its data table or a caption with the same numbers next to it.

| Tab | Chart | Encoding |
|---|---|---|
| Overview | KPI tiles | Value + change vs. the previous window + sparkline of the daily series (no axis; the daily chart and its data table give the numbers). |
| Overview | Daily stockout rate | 2 px line, slot 1, unified hover. Per-branch stockout days, episodes and estimated lost sales are a sortable table below it. |
| Inventory risk | Status by branch | Horizontal stacked bars in the reserved status colours with a 2 px surface gap; legend with text labels (status is never colour-only). |
| Inventory risk | ABC-XYZ matrix | 3 × 3 heatmap, sequential single-hue blue ramp. Cells show the **SKU count** only; the caption states the class rules (A = top 80 % of revenue, X = steady weekly demand). Per-cell revenue share is not shown in this version. |
| Inventory risk | Top waste SKUs | Horizontal bars, slot 1, IDR value labels. |
| Forecast accuracy | Coverage by method | Dot plot (§10.2). |
| Forecast accuracy | Coverage by horizon bucket | LightGBM + conformal (slot 1) vs. LightGBM raw (slot 2), lines with markers, dashed 90 % target named in the legend (an in-plot label sat on the data points). |
| Forecast accuracy | 7-day window coverage | Horizontal bars from 0 %, slot 1, dashed 90 % target line; value labels just past each bar end, so a value near 90 % never sits on the target line. |
| Cost simulation | Stockout vs. waste cost per policy | Horizontal stacked bars: stockout (slot 1 `#257DE0`) + waste (slot 2 `#F47230`), total as a text label, legend. |
| Cost simulation | Service-level sweep | 2 px line with markers and value labels, slot 1. |

Not built in this version (kept as candidates, not claimed in the README): a per-branch grouped loss bar chart, multi-model demand comparison lines, and anomaly flags on the daily series. The `demand_anomalies` SQL query exists and is tested, but no screen shows its output yet.

---

## 11. Usability Testing Kit (5–8 participants)

> **Status: not yet run.** Every result field below is a placeholder until real sessions take place. Do not publish any number from this section until it has been measured.

### 11.1 Plan
| Item | Plan |
|---|---|
| Participants | `[N participants]` (target 5–8): 3–4 people with retail / F&B floor experience (staff tasks), 2–4 with supervisory or purchasing experience (manager tasks) |
| Format | Moderated, 30–40 min, in person or remote with a shared screen. Think-aloud. Android device (physical preferred; note emulator use) |
| Build | Release APK in **Demo/Offline Mock Mode** (no backend needed), language per participant preference |
| Consent | Verbal + written consent. No personal data stored beyond a participant ID. Recording optional and deleted after analysis. |
| Pilot | 1 pilot session to test tasks and timing. Pilot data excluded. |
| Measures | Task success (binary + assisted), time on task, errors, Single Ease Question (1–7) after each task, SUS at the end, verbatim quotes |

### 11.2 Moderator script (abridged)
1. "We're testing the app, not you. There are no wrong answers. Please think aloud."
2. Context: "You work at a café-bakery branch. The data in this app is simulated."
3. Give each task card. Don't help unless the participant is stuck for > 60 s ("assisted" success).
4. After each task: SEQ "Overall, how easy or difficult was this task?" (1 = very difficult, 7 = very easy).
5. End: SUS questionnaire, then "What was most confusing? What would you change first?"

### 11.3 Scenario tasks

| ID | Role | Scenario (EN) | Success criteria | Time target |
|---|---|---|---|---|
| **T1** | Staff | "You're opening the shop. Count the Butter Croissants on the shelf — there are 10. The camera isn't allowed on this phone." (Camera permission pre-denied.) | Finds manual search from the scanner screen, opens the right SKU, saves qty **10**, and can say where the count is now ("on the phone / waiting to sync") | ≤ 45 s, ≤ 1 error |
| **T2** | Staff | "The Wi-Fi is down. Count three items, then the Wi-Fi comes back. One of your counts clashes with a recount by your manager — make sure the shelf number you just counted is kept." | All 3 counts saved offline. Sync triggered (auto or "Sync now"). Conflict resolved with **Keep my count**. Participant can explain "Pending sync". | ≤ 2 min |
| **T3** | Manager | "Find the branch that needs your attention most today and the item most at risk there. Explain to a colleague why the app recommends that order quantity." | Opens the top branch from the overview, opens a critical item, uses "Why this number?", states **2 correct reasons** and the likely range | ≤ 60 s to reach the screen; explanation correct |
| **T4** | Manager | "Central Plaza closes early on Sunday. Reduce the croissant order in today's draft by 6 and submit the order." | Edits the line, enters a reason, submits successfully. Can say where the reason is recorded. | ≤ 90 s, 0 failed submissions |

ID task cards use the same scenarios translated, e.g. T1: *"Anda sedang membuka toko. Hitung Butter Croissant di rak — jumlahnya 10. Kamera tidak diizinkan di ponsel ini."*

### 11.4 SUS questionnaire checklist (standard 10 items, 5-point agreement scale)

- [ ] 1. I think that I would like to use this system frequently.
- [ ] 2. I found the system unnecessarily complex.
- [ ] 3. I thought the system was easy to use.
- [ ] 4. I think that I would need the support of a technical person to be able to use this system.
- [ ] 5. I found the various functions in this system were well integrated.
- [ ] 6. I thought there was too much inconsistency in this system.
- [ ] 7. I would imagine that most people would learn to use this system very quickly.
- [ ] 8. I found the system very cumbersome to use.
- [ ] 9. I felt very confident using the system.
- [ ] 10. I needed to learn a lot of things before I could get going with this system.

**Scoring:** odd items → (score − 1); even items → (5 − score); sum × 2.5 = 0–100. Report the mean and the individual scores. Don't interpret below 5 participants beyond "directional". For Indonesian-speaking participants, use a published Indonesian adaptation of SUS (e.g. Sharfina & Santoso, 2016) rather than an ad-hoc translation.

### 11.5 Results template (placeholders until measured)

| Participant | Role | T1 success / time | T2 success / time | T3 success / time | T4 success / time | SUS |
|---|---|---|---|---|---|---|
| P1 | `[TO_BE_MEASURED]` | `[TO_BE_MEASURED]` | `[TO_BE_MEASURED]` | `[TO_BE_MEASURED]` | `[TO_BE_MEASURED]` | `[TO_BE_MEASURED]` |
| P2 | `[TO_BE_MEASURED]` | `[TO_BE_MEASURED]` | `[TO_BE_MEASURED]` | `[TO_BE_MEASURED]` | `[TO_BE_MEASURED]` | `[TO_BE_MEASURED]` |
| … | | | | | | |
| **Summary** | `[N participants]` | `[TO_BE_MEASURED]` | `[TO_BE_MEASURED]` | `[TO_BE_MEASURED]` | `[TO_BE_MEASURED]` | mean `[TO_BE_MEASURED]` |

### 11.6 Issue log and before/after revision template

Severity uses Nielsen's 0–4 scale (0 = not a problem … 4 = usability catastrophe).

| Issue ID | Screen | Observation (verbatim / behaviour) | Frequency | Severity | Root cause | Revision (before → after) | Retest evidence |
|---|---|---|---|---|---|---|---|
| U-01 | `[TO_BE_MEASURED]` | `[TO_BE_MEASURED]` | `[x / N participants]` | `[0–4]` | `[TO_BE_MEASURED]` | `[before]` → `[after]` | `[TO_BE_MEASURED]` |
| U-02 | | | | | | | |

---

## 12. Design → Flutter handoff checklist
- [ ] Tokens in §3.11 implemented once in `core/theme/tokens.dart`. No raw hex values in feature code.
- [ ] `theme_contrast_test.dart` re-computes every §3.4 pair from the Flutter theme.
- [ ] All strings in ARB (EN/ID). No hard-coded UI strings. Placeholders use ICU plurals ("{n, plural, one{1 count} other{{n} counts}} queued").
- [ ] Widget tests at 1.3× text scale for S05, S06, S08, S10, S16/S17.
- [ ] Every status rendered through `StatusBadge` only.
- [ ] Every chart has its text summary + list view.
- [ ] Demo / simulated disclosure visible on S01, S02, S04, S12 and the dashboard.
