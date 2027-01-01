# Changelog

## 0.15.2 — Match manual chat assistance to the original request
- Explicitly copied help text includes the exact queued request UUID; copying never acknowledges, sends or completes a task. A later request gets a different UUID.
- Documented producer-side verified-response reconciliation, preserving the manual handoff and local-only design.
- Adapter rejects mismatched event IDs; exact acknowledgement is idempotent and leaves unrelated requests and completion history intact.
- Swift model tests and isolated adapter lifecycle tests cover copy, acknowledgement, retry and mismatched records. Live manual chat routing still depends on the connected assistant.

## 0.15.1 — Clear help-request feedback
- Show a prominent queued panel explaining that local help requests wait for the next producer sync, not real-time delivery.
- Explicit copy-to-chat shortcut and visible copied confirmation; the user controls when and where to send. No automatic chat, external API or false acknowledgement.
- Larger detail card only while opened on a queued task; normal pet and one-sentence bubbles remain unchanged.

## 0.15.0 — Custom desktop pets
- Import a local PNG, JPEG or animated GIF, including transparent stickers, with an immediate native preview.
- Choose 48/64/80/96 point custom size, switch to the default robot, restore the imported image or remove it. Direct drag and speech behavior remain intact.
- Animated GIF uses native playback, pauses while dragging and honors idle-motion and Reduce Motion preferences; static image pets can bob gently.
- Private atomic skin storage, image validation and resource limits; no network uploads or bundled third-party character assets.

## 0.14.0 — Livelier tiny companion
- Added subtle randomized idle blink, glance and bob poses; respects Reduce Motion, avoids interrupting a drag and keeps the orb in place.
- A shuffled local phrase list gives the robot occasional small talk about every 1–2 minutes; it never creates or marks a real reminder or claims a real event.
- Added 1/3/5/10 minute reminder options, new 3-minute default, fair least-recently-shown rotation, repeat cooldown based on cadence and 40-second minimum speech gap. Existing quiet hours and pause remain.
- Separate idle motion and chatter switches; all regression tests and cadence tests pass.

## 0.13.1 — Direct orb mouse handling
- Draw the compact robot face directly in its native mouse-receiving view; explicitly accept the first mouse click when another app is active.
- Distinguish tap from drag, show hand cursor, update the window position through mouse-up and persist the final clamped location. Added drag-coordinate tests.

## 0.13.0 — Quiet desktop companion
- In response to real user feedback, normal mode is now a 48-point floating robot face with no counter or panel.
- Automatic reminders show one short sentence inside a small chat bubble pointing toward the orb, without activating or opening the full inbox. The default duration is 15 seconds; choose 10/15/30 seconds.
- Click the speech to expand that reminder, click the orb to open the inbox. The detailed panel and settings remain available only on demand.
- Added non-task-changing speech preview, left/right/vertical placement regression tests, and generated native-view previews. Existing local task and feed data are unaffected.

## 0.12.0 — Iteration 10/10: Integrated release candidate QA
- Legacy feed compatibility, linear-time assistance refresh, robust request parsing, scrollable detail, reserved local namespace, secure install and macOS 13 deployment target; full model/adapter and native smoke tests before release.

## 0.11.0 — Iteration 9/10: Onboarding and install lifecycle
- Native first-run guide, explicit optional macOS login-item control, original app icon, verified install/upgrade and recoverable uninstall scripts preserving private data.

## 0.10.0 — Iteration 8/10: Adaptive appearance and accessibility
- Dark/light/system appearance, native contrast palette, accessible orb title/count, labelled controls, application shortcuts, Escape and reduced-motion behavior; retained tested preferences and responsive layout.

## 0.9.0 — Iteration 7/10: Display, wake and relaunch resilience
- Nearest-screen placement handles negative coordinates, small displays and monitor changes; card scrolling on small displays, persisted next-popup time and wake grace window; geometry and boundary tests.

## 0.8.0 — Iteration 6/10: Notification controls
- Persistent active window including overnight schedules, automatic-popup toggle, 15–120 minute frequency, card duration and persisted temporary pause; tested window boundaries and preferences.

## 0.7.0 — Iteration 5/10: Sync health and storage recovery
- Displays actual producer check receipt separately from feed modification, flags stale/error states, retains last readable feed and protects corrupted local state; adds atomic record-sync adapter and regression tests.

## 0.6.0 — Iteration 4/10: Assistance request lifecycle
- Queue and acknowledged state on cards and list, explicit retry after an acknowledgement, refresh on state changes, case-insensitive UUID compatibility and idempotent acknowledgement; tested pending/handled transitions.

## 0.5.0 — Iteration 3/10: Completion history and undo
- History retains completed snapshots after source removal, migrates existing completion IDs, and restores active-source tasks from a searchable native history panel; verified model persistence and undo.

## 0.4.0 — Iteration 2/10: Priorities, search and scheduling
- Added searchable category filter, overdue/high-priority ordering, optional delayed reminder start, and compatible feed validation; model and adapter regression tests.

## 0.3.0 — Iteration 1/10: personal task management
- Native create/edit form with title, notes, category and optional planned date/time; direct entry from the inbox and menu bar.
- Personal tasks appear alongside synced reminders, with an editable detail card and explicit deletion confirmation.
- Atomic private local storage separate from the producer feed; feed reloading preserves local tasks and invalid storage is not silently overwritten.
- Verified native create, edit, date selection and delete in a test instance using synthetic data; expanded model self-tests for persistence, sync isolation and corruption protection, plus all three adapter tests.
- Next: priority, filtering/search and scheduling semantics.

## 0.2.0
- Redesigned native SwiftUI reminder card and a compact inbox dashboard with dark mint palette.
- Browse pending and deferred items; cycle through cards and return to inbox.
- Choose 15/30/60-minute popup frequency; snooze for 15/30/60 minutes or 24 hours.
- Persist orb position; pause/resume from the menu bar.
- Preserve and deduplicate pending help requests across app restarts.
- Fixed panel-replacement race during navigation and automatic-dismiss interactions.
- Added deterministic adapter tests and synthetic native-view previews.
- Verified build, actual native inbox-to-card navigation, next-card and return-to-inbox on macOS.

## 0.1.0
- First native AppKit orb and local reminder queue prototype.
