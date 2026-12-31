<div align="center">

# DotBubble

**A lightweight, native macOS desktop companion for the things that actually need your attention.**

[![Version](https://img.shields.io/badge/version-0.11.0-8DF0C0?style=flat-square)](CHANGELOG.md)
[![macOS](https://img.shields.io/badge/macOS-13%2B-222222?style=flat-square)](#quick-start)
[![Swift](https://img.shields.io/badge/Swift-AppKit%20%2B%20SwiftUI-F05138?style=flat-square)](#how-it-works)

<img src="docs/card.png" alt="DotBubble reminder card rendered using fictional data" width="370">
<img src="docs/inbox.png" alt="DotBubble inbox using fictional data" width="370">

</div>

DotBubble lives in a draggable desktop orb, shows one actionable card at a time, and gives you a compact inbox with your pending, snoozed and handled items, including tasks you create yourself. It is an independent early-stage project, not an official ChatGPT plugin.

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
open .build/DotBubble.app
```

The build produces an ad-hoc-signed local application, not a notarized distribution. For everyday use, copy the built app to your own Applications directory. The menu-bar sparkle opens the inbox, pauses reminders, resumes, opens ChatGPT, or quits. Click the orb to toggle the inbox; drag it to reposition (position persists). Choose a 15-, 30-, or 60-minute reminder cadence and snooze individual items. The default automatic popup window is 08:00–22:00 local time. No login launch is enabled by default.

### Personal reminders

Click **新建** (New) in the inbox or **新建个人待办** in the menu bar. Enter a title, optional notes, a category and optional planned date/time, then save. A personal reminder has a pencil button in its detail card for editing. Deletion requires a second click and is blocked while an associated help request remains pending. Your local reminders join the inbox and use the same snooze and completion actions as producer-supplied items. The planned date controls priority, not the exact popup time.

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

Use stable IDs to preserve completion and snooze across refreshes. `due` is optional and sorts pending reminders by urgency; it is not a delayed start time. Categories, source references and titles are plain text. The adapter rejects duplicate IDs and writes atomically.

| Command | Purpose |
| --- | --- |
| `python3 scripts/feed.py show` | Read current reminders and local status |
| `python3 scripts/feed.py pending-requests` | Read explicit local help requests |
| `python3 scripts/feed.py ack <UUID>` | Acknowledge a request after verified handling |

When a user taps **协助**, the app records a local help request. The companion agent must be connected and polling the queue. The app itself does not send an email, perform the task, or directly invoke ChatGPT. Repeated clicks do not create duplicate pending requests.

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

See [roadmap](ROADMAP.md) and [changelog](CHANGELOG.md). The app cannot guarantee delivery when the computer is asleep, disconnected, or the producer is unavailable; don't use it as an emergency alarm or your only deadline notification.

## 中文

DotBubble 是独立的 Mac 桌面悬浮提示工具：可拖动、点击查看待办清单、新建与编辑删除个人待办（含分类、备注、计划日期）、选择提醒频率、延后、标记处理或请求助手协助。通知文字与处理状态存在本地。应用本身不读取邮箱、不发送邮件，也不自称 ChatGPT 官方插件。需要外部助手定期同步真实事项并消费协助请求。当前为早期测试版，欢迎提出可复现的问题。
