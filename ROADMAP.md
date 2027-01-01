# Product roadmap

The goal is not a notification demo, but an assistant people can comfortably keep running every day.

## v0.2 — Interaction foundation
- [x] Native card, inbox, orb, adjustable frequency and snooze
- [x] Stable local queue, help deduplication and private runtime data
- [x] Build, model tests, adapter tests, real native UI navigation
- [x] Public sanitized previews and documented integration protocol

## v0.3 — Everyday workflow
- [x] Create/edit/delete local reminders without a separate script (iteration 1/10, v0.3.0)
- [x] Due and start scheduling, category filtering, search, priority
- [x] Undo completion and accessible history
- [x] Show queued / acknowledged assistance state with clear feedback (failed assistance results remain planned)
- [x] Show connector last successful sync and offline/stale status

## v0.4 — Native polish and reliability
- [x] Configurable quiet hours and notification frequency
- [x] Native light/dark appearance, reduced-motion and accessible labels/keyboard controls
- [x] Multi-display clamping and wake/relaunch handling (geometry tested; physical multi-monitor/sleep field test remains)
- [x] Optional login-at-start control, explicit user choice (registration not enabled during tests)
- [x] Better error recovery and isolated test suites

## v0.15 — Personal companion
- [x] Local custom PNG/JPG/GIF pet, adjustable size and original robot fallback.
- [x] Copied assistance carries the original request UUID; verified response can reconcile the exact pending event, without completing the task (v0.15.2).
- [ ] Optional multiple local pet profiles or state-specific animation packs (future feedback).

## v1.0 — Ready for daily use
- [x] Reproducible install, uninstall, versioned builds and issue reporting
- [x] Integration documentation for authorized companion agents, with honest limitations
- [x] Privacy review and regression tests of critical paths
- [ ] Real multi-day usage with user feedback addressed
- [ ] Stable release after extended field use; v0.12.0 is a release candidate, not a fully validated v1.0.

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

10. v0.12.0 — Integrated release candidate QA. Legacy feed compatibility, linear-time assistance refresh, robust request parsing, scrollable detail, reserved local namespace, secure install and macOS 13 deployment target; full model/adapter and native smoke tests before release.

11. v0.13.0 — quiet companion mode in response to user feedback; small idle face and transient one-line speech.

12. v0.14.0 — livelier quiet companion with idle motion, occasional non-task chatter, and frequent task rotation per user feedback.

Each release should solve a real user problem, pass regression tests, preserve existing runtime state and be visually reviewed. Avoid adding features simply to increase commit count.
