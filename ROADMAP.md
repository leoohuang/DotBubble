# Product roadmap

The goal is not a notification demo, but an assistant people can comfortably keep running every day.

## v0.2 — Interaction foundation
- [x] Native card, inbox, orb, adjustable frequency and snooze
- [x] Stable local queue, help deduplication and private runtime data
- [x] Build, model tests, adapter tests, real native UI navigation
- [x] Public sanitized previews and documented integration protocol

## v0.3 — Everyday workflow
- [ ] Create/edit/delete local reminders without a separate script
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

Each release should solve a real user problem, pass regression tests, preserve existing runtime state and be visually reviewed. Avoid adding features simply to increase commit count.
