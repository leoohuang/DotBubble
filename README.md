<div align="center">
  <img src="docs/readme/hero.png" alt="DotBubble — a little company for your desktop. A tiny green robot presents a short speech bubble over an illustrative desktop." width="100%">
  <br><br>
  <a href="CHANGELOG.md"><img src="https://img.shields.io/badge/version-v0.15.2-8DF0C0?style=flat-square&labelColor=26372F" alt="Version v0.15.2"></a>
  <a href="#quick-start"><img src="https://img.shields.io/badge/macOS-13+-242B28?style=flat-square&logo=apple&logoColor=white" alt="macOS 13 or later"></a>
  <a href="#built-for-macos"><img src="https://img.shields.io/badge/Swift-native-F05138?style=flat-square&logo=swift&logoColor=white" alt="Native Swift"></a>
  <a href="#privacy"><img src="https://img.shields.io/badge/data-local%20first-2F8063?style=flat-square" alt="Local-first data"></a>
  <br><br>
  <b><a href="#quick-start">Install</a> · <a href="#the-experience">See it in action</a> · <a href="#connect-an-assistant">Connect an assistant</a> · <a href="README.zh-CN.md">简体中文</a></b>
</div>

<br>

# Meet DotBubble

Most reminders demand that you stop what you're doing. DotBubble is a tiny, expressive macOS companion that lives in a draggable 48-point orb. It occasionally says one short sentence, then slips quietly back into the background. When you need the details, they're a click away.

It brings together personal tasks and reminders from an optional external assistant, without opening a permanent productivity dashboard.

> **Current release:** v0.15.2 is a usable development preview. The desktop interface currently uses Chinese labels. DotBubble is an independent project, not an official ChatGPT plugin.

## The experience

<div align="center">
  <img src="docs/readme/desktop-demo.gif" width="900" alt="Illustrative desktop demonstration: idle orb, a short reminder appears, then clicking opens a detailed card.">
  <br>
  <sub>Illustrative loop created from the app's native, fictional preview UI. <a href="docs/readme/desktop-demo-still.png">View still image</a>.</sub>
</div>

<table>
  <tr>
    <td width="33%" align="center"><h3>01 · Stay nearby</h3><img src="docs/orb.png" width="80" alt="Idle, smiling companion orb"><p>A quiet little face. Drag it to any comfortable spot on your desktop.</p></td>
    <td width="33%" align="center"><h3>02 · Say one thing</h3><img src="docs/speech-en.png" width="305" alt="Small speech bubble from the companion"><p>A short, transient chat bubble. Subtle blinks and occasional small talk make it feel alive.</p></td>
    <td width="33%" align="center"><h3>03 · Expand on demand</h3><img src="docs/card.png" width="205" alt="Detailed reminder card"><p>Click a bubble for details, or the orb for the full inbox. Act, snooze or ask for help.</p></td>
  </tr>
</table>

## What it can do

| | Feature | How it helps |
| :---: | :--- | :--- |
| 🫧 | **A living desktop companion** | A draggable orb, idle gestures, one-sentence speech and optional local small talk. |
| 🐾 | **Make it your own** | Import your own transparent PNG, JPG or animated GIF, choose the size, or switch back to the original robot. |
| ⏱️ | **Reminders on your terms** | 1–120 minute cadence, 10–30 second bubbles, active hours, temporary pause and smart rotation. |
| ✅ | **Your tasks, organized** | Create, edit and delete personal tasks; start times, deadlines, priority, search, categories and snooze. |
| ↩️ | **History and restore** | Review completed items and undo an accidental completion when its source is still available. |
| ✨ | **Ask an assistant** | Queue help with a prominent waiting state; copy the request with its stable ID to ask in your chat, or wait for the connected producer. |
| 🎨 | **Native and adaptable** | Dark, light or system appearance; accessible controls, reduced motion and display-aware placement. |
| 🔒 | **Local-first by design** | Separate private task files and sync state, atomic writes and no built-in telemetry or network dependency. |

### A full inbox, hidden until you need it

<div align="center">
<table>
  <tr>
    <td align="center"><img src="docs/inbox.png" width="300" alt="DotBubble dark inbox with pending, deferred and completed counts, search and categories"><br><b>Dark</b></td>
    <td align="center"><img src="docs/inbox-light.png" width="300" alt="DotBubble light inbox with the same functionality"><br><b>Light</b></td>
  </tr>
</table>
<sub>Real SwiftUI views with fictional demonstration data.</sub>
</div>

## Quick start

**Requires:** macOS 13+, Xcode or the Xcode Command Line Tools (including Swift). Python 3 is needed only for the optional feed adapter and its tests.

Build and install locally:

```bash
git clone https://github.com/leoohuang/DotBubble.git
cd DotBubble
./scripts/build.sh
./scripts/install.sh
```

The installer puts the app in `~/Applications/DotBubble.app` and launches it. No API key, account or paid service is required for local reminders and small talk.

**Try it first:** choose **预览一句话提醒** (Preview a bubble) in the menu bar, then create your own first reminder with **新建** (New) in the inbox. Neither step requires an external assistant.

> This is a local, ad-hoc-signed build, not a notarized download. The repository does not yet ship a signed public installer.

| Interaction | What to do |
| :--- | :--- |
| Move the orb | Press and drag the little robot. Its position persists. |
| Open your inbox | Click the idle orb; click again to hide it. |
| Read a reminder | Click the speech bubble before it disappears. |
| Create a task | Choose **新建** (New) in the inbox or from the menu bar. |
| Configure the companion | Open **提醒设置** (Reminder Settings) to choose the cadence, appearance and idle behavior. |
| Customize your pet | Choose **自定义桌宠形象** in the menu bar or reminder settings. Import PNG/JPG/GIF (up to 10 MB), resize, or return to the default robot. |
| Preview a bubble | Select **预览一句话提醒** in the menu bar. It does not mark a real task as shown. |
| Start on login | Optional; choose the login item in settings if supported. Nothing is enabled automatically. |

Default behavior: reminders eligible every **3 minutes**, a **15-second** speech bubble, and active hours **08:00–22:00** local time. Real reminders take priority over automatically selected lighthearted phrases. Existing settings are preserved when upgrading.

To update:

```bash
git pull
./scripts/build.sh
./scripts/install.sh
```

To remove the app, disable the optional login item first, then run `./scripts/uninstall.sh`. The app bundle is moved to Trash; your local reminders and preferences are preserved.

## Connect an assistant

DotBubble stands on its own as a personal task companion. An optional external producer can provide real tasks, calendar events, inbox items or other reminders through a small local JSON feed. The producer owns access to those services; DotBubble itself does not read email or call an AI API.

```mermaid
flowchart LR
    A["Authorized producer"] -->|"Local JSON feed"| B["DotBubble"]
    B --> C["Speech bubble + inbox"]
    C -->|"User clicks Help"| D["Local request queue"]
    D -->|"Verified response + acknowledgement"| A
    B <--> E["Private task and reminder state"]
```

Try the adapter in a disposable directory first. This is a **CLI-only sandbox**; the running desktop app will not display this fictional reminder.

```bash
(
set -e
demo_dir="$(mktemp -d)"
DOTBUBBLE_HOME="$demo_dir" python3 scripts/feed.py replace <<'JSON'
[
  {
    "id": "sample-task",
    "category": "Study",
    "title": "Did you finish your practice?",
    "body": "Take 20 minutes to finish it, or ask your assistant for help.",
    "priority": 2
  }
]
JSON
DOTBUBBLE_HOME="$demo_dir" python3 scripts/feed.py show
)
```

For a real integration, the producer must send its **complete current reminder snapshot**. Without `DOTBUBBLE_HOME`, `replace` overwrites the entire synced feed in the live app directory, not just one item. Do not send toy JSON to a connected app. Manual tasks and local state are stored separately. Use stable IDs to preserve completion and snooze across refreshes.

**[Read the complete integration guide →](docs/INTEGRATION.md)** for the JSON schema, sync receipts and safe request acknowledgement.

## Privacy

- Imported pet art stays in the app's local private data directory; it is not uploaded or bundled with the app.
- Runtime data lives outside the repository in `~/Library/Application Support/DotBubble/`.
- Manual reminders have a separate private file, so external sync cannot overwrite them.
- No network calls, telemetry, stored API key or automatic outgoing email in the desktop app.
- Clicking Help creates a local request. An authorized external assistant must actually handle it before acknowledging it.
- Small talk uses a shuffled local phrase list, not a live generative model.

**Please never commit** your runtime files, email content, private identifiers, credentials or sensitive screenshots.

## Built for macOS

Native **SwiftUI + AppKit**, with a lightweight Python adapter for external producers. DotBubble uses macOS panels instead of a browser-based runtime.

```text
Sources/          Native application
scripts/          Build, install, uninstall, feed adapter
tests/            Python adapter regression tests
docs/             Integration guide, visual previews, release QA
```

Run the checks:

```bash
./scripts/build.sh
python3 tests/test_feed.py
```

Generate the native fictional previews and README illustrations:

```bash
.build/DotBubble.app/Contents/MacOS/DotBubble --render-demo "$PWD/docs"
python3 scripts/render-readme.py  # optional Pillow dependency
```

## Where it's going

DotBubble has already gone through ten principal product iterations, followed by feedback-driven refinements to its companion experience. The next step is real daily-use feedback and stability work, rather than claiming that a preview is a finished product.

- [Product roadmap](ROADMAP.md)
- [Changelog](CHANGELOG.md)
- [Release QA and known limits](docs/QA.md)
- [Report an issue](https://github.com/leoohuang/DotBubble/issues)

DotBubble cannot guarantee an exact-time alert when your computer is sleeping, disconnected or its optional producer is unavailable. Use it as a friendly reminder, not your only alarm for critical deadlines.

<div align="center">
  <br>
  <img src="docs/orb.png" width="62" alt="Smiling DotBubble companion">
  <br>
  <b>Less interruption. A little more company.</b>
  <br><sub>Public source, built for everyday desktop life.</sub>
</div>
