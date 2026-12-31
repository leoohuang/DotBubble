<div align="center">

# DotBubble

**A lightweight, native macOS desktop companion for the things that actually need your attention.**

[![Version](https://img.shields.io/badge/version-0.14.0-8DF0C0?style=flat-square)](CHANGELOG.md)
[![macOS](https://img.shields.io/badge/macOS-13%2B-222222?style=flat-square)](#quick-start)
[![Swift](https://img.shields.io/badge/Swift-AppKit%20%2B%20SwiftUI-F05138?style=flat-square)](#how-it-works)

<img src="docs/orb.png" alt="Small idle companion orb" width="60">
<img src="docs/speech.png" alt="Companion speaking one short sentence" width="320">
<br>
<img src="docs/card.png" alt="Expanded reminder detail, opened on demand" width="370">
<img src="docs/inbox.png" alt="DotBubble dark inbox using fictional data" width="370">
<img src="docs/inbox-light.png" alt="DotBubble light inbox using fictional data" width="370">

</div>

DotBubble lives in a tiny draggable 48-point companion orb. During everyday computer use, it occasionally speaks one short sentence in a small chat bubble that disappears automatically. Click the orb for the complete inbox or the speech for a detailed reminder. Your pending, snoozed and handled items stay hidden until you need them. The face sometimes blinks, glances or bobs gently in place, and the companion occasionally says a lighthearted line without pretending that it is an actual task. Both idle motion and chatter can be turned off in settings. Real reminders take priority and rotate among unattended tasks; marking complete or snoozing an item suppresses it. Chatter uses a small shuffled local phrase list, not live AI or a network API. A minimum 40-second gap prevents overlapping bubbles. It is an independent early-stage project, not an official ChatGPT plugin.

## Features in the current release candidate

- Create, edit and delete personal tasks, assign low/normal/high priority and a deadline, optionally delay the start of reminders.
- Search title, notes and categories; browse pending, deferred and completed tasks. Restore a completed task while its source is still available.
- Request assistant help, view pending/acknowledged status, and request again after a confirmed response.
- Configure 1–120 minute intervals, active hours (including overnight), popup duration, temporary pause, automatic popups and dark/light/system appearance.
- Native desktop orb and menu bar, display-aware placement, persisted cooldown and wake grace period, reduced-motion and accessible controls.
- On-demand welcome guide, independent local storage and safe install/upgrade/uninstall. Optional macOS login item is not enabled by default.

## Why DotBubble?

- **One small signal, not another wall of notifications.** Open a reminder, see why it matters, act or snooze.
- **An inbox that stays out of the way.** Browse pending and deferred items without switching to another full-size app.
- **Local by default.** No network requests, telemetry, stored API keys, or automatic outgoing email in the desktop app.
- **Agent-friendly.** A stable, simple JSON feed and a local help-request queue let a companion assistant or script supply reminders and process user requests.

## Quick start

Requirements: macOS 13 or later, Apple Swift toolchain (Xcode or Command Line Tools), Python 3 for the adapter.

```sh
git clone https://github.com/leoohuang/DotBubble.git
cd DotBubble
./scripts/build.sh
python3 tests/test_feed.py
./scripts/install.sh
```

The build produces an ad-hoc-signed local application, not a notarized distribution. For everyday use, the installer places the built app in your Applications directory, keeps previous versions in a local backup folder and preserves runtime files. The menu-bar sparkle opens the inbox, pauses reminders, resumes, opens ChatGPT, or quits. Click the orb to open or hide the inbox; when a speech bubble is visible, clicking the orb opens the inbox, while clicking its text opens just that reminder. Drag the orb to reposition (position persists). Choose a 1-, 3-, 5-, 10-, 15-, 30-, 60- or 120-minute cadence (new default: 3 minutes) and a 10-, 15- or 30-second speech bubble. The default speech duration is 15 seconds; old 70/120-second card settings migrate to 15. Use the menu item **预览一句话提醒** to preview a harmless example without marking a real item as shown. The default automatic popup window is 08:00–22:00 local time. The settings panel allows you to manage a login item; macOS may require approval or a differently signed app, and nothing is enabled automatically. To remove the app, first disable the login item, then use `./scripts/uninstall.sh`; it moves the app to Trash and leaves private task data and preferences intact.

### Personal reminders

Click **新建** (New) in the inbox or **新建个人待办** in the menu bar. Enter a title, optional notes, a category and optional planned date/time, then save. A personal reminder has a pencil button in its detail card for editing. Deletion requires a second click and is blocked while an associated help request remains pending. Your local reminders join the inbox and use the same snooze and completion actions as producer-supplied items. Priority and overdue deadlines determine ordering. A delayed start prevents automatic reminders until that time; a deadline does not guarantee an exact alarm, since the popup cadence and active hours still apply.

Manual reminders use a separate private, atomically written `manual-reminders.json` file. Replacing the producer feed never removes personal tasks. An unreadable manual file is preserved rather than silently overwritten. Local task IDs use the reserved `manual:` prefix; producers should use a different namespace. The file stays local unless you explicitly request help or choose to share it.

## Connect a reminder producer

An external assistant or script writes a UTF-8 JSON array using the adapter. The app reloads the feed every 15 seconds without restart.

```sh
python3 scripts/feed.py replace <<'JSON'
[
  {
    "id": "sample-task",
    "category": "Task",
    "title": "Did you finish the practice test?",
    "body": "Take 20 minutes to finish it, or ask your assistant for help.",
    "due": "2027-01-05T12:00:00Z",
    "source": "task:sample"
  }
]
JSON
```

Use stable IDs to preserve completion and snooze across refreshes. `due` is optional and sorts pending reminders by urgency; `startsAt` optionally delays eligibility, and `priority` is an optional integer (0 low, 1 normal, 2 high). Use UTC timestamps. Producer IDs must not start with the reserved `manual:` prefix. Categories, source references and titles are plain text. The adapter rejects duplicate IDs and writes atomically.

| Command | Purpose |
| --- | --- |
| `python3 scripts/feed.py show` | Read current feed, local status and manual reminders (private; do not commit) |
| `python3 scripts/feed.py record-sync ok\|error` | Record a successful or failed producer check, even when no data changes |
| `python3 scripts/feed.py pending-requests` | Read explicit local help requests |
| `python3 scripts/feed.py ack <UUID>` | Acknowledge a request after verified handling |

When a user taps **协助**, the app records a local help request. The companion agent must be connected and polling the queue. The app itself does not send an email, perform the task, or directly invoke ChatGPT. Repeated clicks do not create duplicate pending requests. After the producer has actually sent a response, acknowledge the request; this updates the card to show that a response was provided. The app does not directly invoke an AI API, read email, or imply that an external action has happened. A producer check writes a heartbeat so the UI distinguishes stale data from actual checks.

## How it works

```mermaid
flowchart LR
  A[Authorized assistant or task producer] -->|local JSON feed| B[DotBubble]
  B --> C[Card and inbox]
  C -->|explicit Help action| D[Local request queue]
  D --> A
  C --> E[Local completion and snooze state]
```

All runtime files live outside the repo in `~/Library/Application Support/DotBubble/`, with restrictive local permissions. Set `DOTBUBBLE_HOME` to an isolated directory for tests. Never place private reminders, mail IDs, credentials or account links in a Git repository. The public previews above use synthetic data rendered directly from the app's SwiftUI views.

## Development

```sh
./scripts/build.sh
python3 tests/test_feed.py
.build/DotBubble.app/Contents/MacOS/DotBubble --render-demo "$PWD/docs"
```

See [roadmap](ROADMAP.md), [changelog](CHANGELOG.md), and the [release QA record](docs/QA.md). The app cannot guarantee delivery when the computer is asleep, disconnected, or the producer is unavailable; don't use it as an emergency alarm or your only deadline notification.

## 中文

DotBubble 是独立的 Mac 桌面悬浮提示工具：可拖动、点击查看待办清单、新建与编辑删除个人待办（含分类、备注、计划日期）、选择提醒频率、延后、标记处理或请求助手协助。通知文字与处理状态存在本地。应用本身不读取邮箱、不发送邮件，也不自称 ChatGPT 官方插件。需要外部助手定期同步真实事项并消费协助请求。当前为早期测试版，欢迎提出可复现的问题。
