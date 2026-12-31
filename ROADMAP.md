# Product roadmap

The goal is not a notification demo, but an assistant people can comfortably keep running every day.

## v0.2 — Interaction foundation
- [x] Native card, inbox, orb, adjustable frequency and snooze
- [x] Stable local queue, help deduplication and private runtime data
- [x] Build, model tests, adapter tests, real native UI navigation
- [x] Public sanitized previews and documented integration protocol

## v0.3 — Everyday workflow
- [x] Create/edit/delete local reminders without a separate script (iteration 1/10, v0.3.0)
- [ ] Due and start scheduling, category filtering, search, priority
- [ ] Undo completion and accessible history
- [ ] Show queued / acknowledged / failed assistance state with clear feedback
- [ ] Show connector last successful sync and offline/stale status

## v0.4 — Native polish and reliability
- [ ] Configurable quiet hours and notification frequency
- [ ] Native light/dark appearance, reduced-motion and keyboard navigation
- [ ] Multi-display clamping and restore after sleep, exit or display change
- [ ] Optional login-at-start control, explicit user choice
- [ ] Better error recovery and isolated test suites

## v1.0 — Ready for daily use
- [ ] Reproducible install, uninstall, versioned builds and issue reporting
- [ ] Integration documentation for authorized companion agents, with honest limitations
- [ ] Privacy review, test coverage of critical paths and no duplicate or lost reminders
- [ ] Real multi-day usage with user feedback addressed
- [ ] Versioned stable release, compatibility and known limitations

## Iteration log
1. v0.3.0 — personal task creation, editing and deletion; independent storage and corruption protection. Model self-test, three adapter tests, and native synthetic UI workflow verified. Remaining: improved scheduling, search, history, help status and subsequent quality milestones.

2. v0.4.0 — Priorities, search and scheduling. Added searchable category filter, overdue/high-priority ordering, optional delayed reminder start, and compatible feed validation; model and adapter regression tests.

3. v0.5.0 — Completion history and undo. History retains completed snapshots after source removal, migrates existing completion IDs, and restores active-source tasks from a searchable native history panel; verified model persistence and undo.

4. v0.6.0 — Assistance request lifecycle. Queue and acknowledged state on cards and list, explicit retry after an acknowledgement, refresh on state changes, case-insensitive UUID compatibility and idempotent acknowledgement; tested pending/handled transitions.

5. v0.7.0 — Sync health and storage recovery. Displays actual producer check receipt separately from feed modification, flags stale/error states, retains last readable feed and protects corrupted local state; adds atomic record-sync adapter and regression tests.

6. v0.8.0 — Notification controls. Persistent active window including overnight schedules, automatic-popup toggle, 15–120 minute frequency, card duration and persisted temporary pause; tested window boundaries and preferences.

7. v0.9.0 — Display, wake and relaunch resilience. Nearest-screen placement handles negative coordinates, small displays and monitor changes; card scrolling on small displays, persisted next-popup time and wake grace window; geometry and boundary tests.

8. v0.10.0 — Adaptive appearance and accessibility. Dark/light/system appearance, native contrast palette, accessible orb title/count, labelled controls, application shortcuts, Escape and reduced-motion behavior; retained tested preferences and responsive layout.

9. v0.11.0 — Onboarding and install lifecycle. Native first-run guide, explicit optional macOS login-item control, original app icon, verified install/upgrade and recoverable uninstall scripts preserving private data.

Each release should solve a real user problem, pass regression tests, preserve existing runtime state and be visually reviewed. Avoid adding features simply to increase commit count.
