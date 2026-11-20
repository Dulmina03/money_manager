# Money Manager — Reminder Recurrence Addendum

**This is an approved requirement update to `ANTIGRAVITY_MASTER_BUILD_GUIDE.md`.** Antigravity must merge this addendum into the master guide before implementing the Reminders milestone. Do not treat this as a separate feature or replace any existing requirements.

## User requirement

The user must be able to customize how often each notification reminder repeats. Recurrence is configured independently for every reminder and can be changed later when editing it.

## Required recurrence choices

1. **Does not repeat / One time** — send once at the selected date and time.
2. **Daily** — send every day at the selected local time.
3. **Weekly** — let the user select one or more weekdays (Monday through Sunday); send only on selected days at the chosen local time.
4. **Monthly** — let the user select a day of the month (1–31); send on that day at the selected local time.
5. **Custom** — provide a flexible schedule. At minimum, support selecting specific weekdays; if a reliable interval editor is implemented, also support every N days/weeks/months. Show a readable preview of the next occurrence before saving.

## UX requirements

- Present recurrence as a clear selector on both Create Reminder and Edit Reminder screens.
- Reveal only the relevant controls: weekday selection for Weekly, day-of-month selection for Monthly, and custom schedule controls for Custom.
- Preserve the reminder's time, message, category and enabled state when recurrence is changed.
- Show a plain-language summary in the reminder list and details, e.g. “One time”, “Every day”, “Every Monday and Friday”, “Monthly on the 15th”.
- Example default reminder: **Breakfast · 9:00 AM · Daily · “How much did you spend on breakfast?”**

## Scheduling rules

- Monthly reminders selecting a date that does not exist in a particular month (for example, the 31st in February) must **skip that month**. Do not silently move it to the last day or another date.
- Calculate upcoming occurrences using local calendar dates and the user's local time zone; handle month/year boundaries, leap years and daylight-saving transitions where applicable.
- Editing, disabling, re-enabling, rebooting or changing time zone must reschedule correctly without duplicate occurrences.
- One-time reminders must not repeat after being delivered.
- Follow Android exact-alarm and notification permission rules; provide an inexact fallback and clearly communicate that delivery time can be affected by OS power-management policies.
- Keep iOS scheduling behind a native Swift/UserNotifications adapter for the later iOS milestone; validate actual iOS capabilities separately.

## Acceptance tests

- One-time reminder fires once and does not recur.
- Daily reminder fires each day at the configured local time.
- Weekly reminder fires only on the selected weekdays.
- Monthly reminders work for days 1–30; day 31 skips months without a 31st; leap-year February is handled correctly for day 29.
- Custom recurrence preview matches actual next scheduled occurrences.
- Changing recurrence/time, disabling/re-enabling, rebooting and timezone changes do not produce missed or duplicate scheduled occurrences beyond documented OS limitations.
- Reminder list and edit screen display the correct human-readable recurrence summary.

## Antigravity instruction

Update the master build guide's functional requirements, Reminders milestone, test plan, UI fidelity checklist and `AGENT_PROGRESS.md` to include this recurrence feature. Keep the approved Purple & Mint design and all existing project decisions unchanged. Implement this as part of the existing Reminders milestone, not as a separate unrelated module.
