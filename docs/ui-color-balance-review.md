# UI Color Balance Review & Recommendations

## 1. Context & Objectives
User feedback noted that the current application interface feels **too purple-heavy**.
Per the approved design references (`design-references/01-approved-purple-mint-design.png` through `03-reminder-ui-reference.png`) and `project.mdc`, the palette is intended to be a balanced **Light Purple & Mint** system with light backgrounds, crisp white rounded surfaces, and pastel accents.

## 2. Current Implementation Audit
- **Primary Purple (`#7845EC`)**: Used for all active icon highlights, primary buttons, bottom navigation active indicators, selected calendar days, filter pill active fills, and default category icons. It appears 26+ times directly in presentation code.
- **Mint Green (`#40DFB4`)**: Used almost exclusively for positive income labels and positive balance highlights. It appears 16 times in code, but with small visual footprint compared to purple surfaces.
- **Light Lavender (`#DDD0F7`)**: Used sparingly (12 times), mostly as badge backgrounds or progress bar background tracks.
- **Background (`#F5F5F8`) & Cards (`#FFFFFF`)**: Form the structural foundation, but cards lack subtle border definition or soft tinting to break up large monochromatic regions.

## 3. Imbalance Observations by Screen
1. **Dashboard**:
   - Purple dominates the balance card, quick actions, and transaction category icons.
   - Recommended: Introduce subtle Lavender container backgrounds for secondary action tiles, keep Primary Purple strictly for the primary Call to Action ("Add Expense/Income"), and give Mint a stronger presence on budget goal progress meters.
2. **Transactions Screen & Filter Pills**:
   - Filter chips currently turn solid purple when selected.
   - Recommended: Use lavender (`#DDD0F7`) or subtle mint outlines for neutral filter chips, reserving solid purple for active view modes.
3. **Calendar View**:
   - Selected dates and event dots lean heavily toward purple.
   - Recommended: Use mint indicators for income days, soft rose (`#E879A0`) for expense days, and neutral soft rings for today's date rather than solid purple fills.
4. **Reminders List & Form**:
   - Toggle switches and time pickers default to purple tints.
   - Recommended: Use mint to indicate active reminder state and lavender for recurring schedule chips.

## 4. Implemented Color Balance Refinements
The UI Color Balance & Visual Refinement milestone applied the following enhancements across the application:
1. **Global Theme (`AppTheme`)**:
   - `SwitchTheme`: Active toggles now use `AppColors.mint` for `trackColor` and white `thumbColor`, matching the approved reminder UI design reference.
   - `SegmentedButtonTheme`: Standardized across all views (Add Transaction, List/Calendar, Reports, Categories) with crisp white cards, neutral borders (`#E6E5F0`), and clean primary purple for selected segments.
   - `ChipTheme`: Standardized with white card background, subtle neutral border, and soft lavender/mint active states.
2. **Dashboard (`DashboardScreen`)**:
   - Income and Expense summary tiles feature soft circular icon badges (`#40DFB4` and `#E879A0`).
   - Quick action buttons styled with soft pastel container fills (`#DDD0F7`, `#40DFB4`, and subtle lavender) with high-contrast icons.
   - Forecast card elevated with soft lavender container (`AppColors.lavender.withValues(alpha: 0.35)`).
3. **Transactions Screen (`TransactionsScreen`)**:
   - Monthly Net summary stat dynamically reflects financial health: positive or zero net displays in Mint (`#40DFB4` / `#0D9488`), and negative net in Expense Rose (`#E879A0`).
   - Filter chips styled with distinct soft pastels: 'All' in soft lavender, 'Expense' in soft rose tint, 'Income' in soft mint tint.
4. **Calendar View (`CalendarView`)**:
   - Selected dates highlighted with soft lavender fill, crisp primary border, and bold primary text.
   - Today's date highlighted with a subtle Mint indicator ring.
   - Dual-event days (both expense and income) display side-by-side Rose and Mint indicator dots rather than single amber warning dots.
5. **Reminders Screen (`RemindersScreen`)**:
   - Reminder cards feature custom circular icon badges indicating active state (Mint tint when enabled, soft lavender when disabled).
   - Active reminder toggle switches display in Mint.
6. **Reports Screen (`ReportsScreen`)**:
   - Net monthly balance displays in Mint for positive amounts and Rose for negative amounts.
