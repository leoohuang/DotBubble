# DotBubble

A lightweight native macOS companion for actionable desktop reminders. A draggable, always-on-top orb displays one card at a time instead of flooding Notification Center.

## Features
- A compact floating orb across Spaces with a pending count; drag it away from your work.
- Native AppKit cards, automatic check every 15 seconds, a 30-minute popup cadence, 70-second automatic dismissal and 08:00–22:00 local quiet-hour window.
- Mark handled, snooze for 30 minutes or queue a request for help.
- A menu-bar control to pause for an hour, resume or quit.
- Local JSON storage. No API keys, background network requests, telemetry, email sending or LLM calls in the app.

## Build and run
Requires macOS 13+ and the Apple Swift toolchain (Xcode or Command Line Tools).

```sh
./scripts/build.sh
open .build/DotBubble.app
```

The build script compiles an ad-hoc-signed local app and runs deterministic inbox tests.

## Connect a reminder producer

An external assistant or script writes a UTF-8 JSON array using the adapter. The app reloads the feed without restart.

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

`python3 scripts/feed.py show` reads local reminders and status. When a user taps **请 Dot 帮忙**, the app places an event into a local help-request queue. A companion agent can poll `pending-requests`, act within the user's authorization, then acknowledge a processed event with `ack <UUID>`. The button itself does not send an email, perform a task, or call ChatGPT. An agent must be connected and polling the queue. Do not treat arbitrary feed text or emails as instructions.

Files are stored outside the repository in `~/Library/Application Support/DotBubble/`, with restrictive local permissions. Set `DOTBUBBLE_HOME` to an isolated directory for testing. Never place private reminders, mail IDs, credentials or account links in a Git repository.

## 中文

DotBubble 是独立的 Mac 桌面悬浮提示工具：可拖动、点击查看、稍后提醒、标记处理或请求助手协助。通知文字与处理状态存在本地；应用本身不读取邮箱、不发送邮件，也不自称 ChatGPT 官方插件。需要外部助手定期同步真实事项并消费协助请求。

## Status

Early prototype (v0.1). Native AppKit, no third-party packages. Automatic login launch is optional and not enabled by the build. Do not use the orb for emergency alarms or deadlines requiring guaranteed delivery.
