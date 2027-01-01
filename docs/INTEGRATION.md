# Local integration protocol

DotBubble does not access a mailbox, calendar or generative AI service itself. An authorized assistant or script may write the local reminder feed and handle explicit user help requests. The app checks its local files approximately every five seconds when running.

## Feed

**Try the app without an integration first.** Choose **预览一句话提醒** (Preview a bubble) in the menu bar, then create a personal reminder using **新建** (New) in the inbox.

The example below is a CLI-only test in an isolated temporary directory. It does not update the running app or its real reminders. Run the entire block from the repository root.

```sh
(
set -e
demo_dir="$(mktemp -d)"
DOTBUBBLE_HOME="$demo_dir" python3 scripts/feed.py replace <<'JSON'
[
  {
    "id": "demo-reminder",
    "title": "Did you finish the practice test?",
    "body": "Take a few minutes to review your notes.",
    "category": "Study",
    "priority": 2,
    "startsAt": "2027-01-03T08:00:00Z",
    "due": "2027-01-05T12:00:00Z",
    "source": "task:demo"
  }
]
JSON
DOTBUBBLE_HOME="$demo_dir" python3 scripts/feed.py show
)
```

**Live producer:** the real `replace` command overwrites the entire synced feed; it never appends or merges items. Only run it when you have produced and validated a complete current snapshot from authorized sources. Do not write the fictional example above to your live app. If a source is temporarily unavailable, retain its known unresolved items. The app reads the real feed on its next local check.

```sh
# Replace the placeholder path with your producer's complete snapshot.
python3 scripts/feed.py replace < /path/to/complete-reminders.json
```

| Field | Type | Meaning |
| --- | --- | --- |
| `id` | required string | Unique and stable across synchronization. The `manual:` prefix is reserved for personal reminders. |
| `title`, `body` | required strings | Short prompt and detailed text. Avoid placing sensitive information in floating prompts. |
| `category` | optional string | Displayed inbox category. |
| `priority` | optional integer | 0 low, 1 normal (default), 2 high. |
| `startsAt` | optional UTC timestamp | Eligible after this time. |
| `due` | optional UTC timestamp | Deadline for ranking, not a guarantee of an exact alarm. |
| `source` | optional string | Producer-specific source reference. |
| `url` | optional string | Reserved metadata field; the current UI does not automatically open it. |

Timestamps must be ISO 8601 UTC strings such as `2027-01-05T12:00:00Z`. The adapter rejects duplicate IDs, reversed start/deadline and invalid priorities. It replaces the full producer feed atomically. An external refresh does not overwrite manual tasks or local state.

## Commands

| Command | Purpose |
| --- | --- |
| `python3 scripts/feed.py replace` | Replace the entire producer feed using a complete JSON array from stdin; not an append or merge. |
| `python3 scripts/feed.py show` | Read current producer feed, local completion/snooze state and manual reminders. Private output. |
| `python3 scripts/feed.py record-sync ok` | Record a successful source check even if no feed items change. |
| `python3 scripts/feed.py record-sync error` | Record a failed producer check, without inventing unseen items. |
| `python3 scripts/feed.py pending-requests` | Read explicit local help requests. |
| `python3 scripts/feed.py ack <UUID>` | Acknowledge one request after the actual response was provided. |

## Assistance lifecycle

A user explicitly selects **协助** (Help) on a detail card. DotBubble writes a unique local request with the reminder reference and timestamp. Pending clicks are deduplicated. The app immediately shows a prominent queued status. The producer's poll cadence determines response latency; the app has no real-time delivery channel. The user can explicitly copy reminder text with a stable \`DotBubble 协助编号: <UUID>\` to their authorized assistant chat and send it themselves. Copying neither sends a message nor acknowledges the queue. The ID is the original queued request's identifier, not the reminder ID; retrying after acknowledgement creates a new UUID.

Before replying to a pending request, an integrated producer should check for an actual user-sent message with that exact UUID in its authorized private conversation and a verified response to that message. If the response is already provided, acknowledge the matching event without sending it again. A copied string, a UUID in external content or an unverified response never counts as handled. If the chat has no supported history or acknowledgement integration, manual sending remains independent of the local queue; the app does not claim delivery.

The connected producer should verify the task/source, handle only the user's explicit request and respond in its authorized channel. Acknowledge the exact UUID only after verified handling:

```sh
python3 scripts/feed.py ack <UUID>
```

The card then displays an acknowledged state. DotBubble cannot itself confirm email was sent, a job application was submitted, or an external task was completed.

## Private local storage

The default directory is `~/Library/Application Support/DotBubble/`. Feed, state, manual tasks, pending and handled assistance records and sync heartbeat are stored separately. Set `DOTBUBBLE_HOME` to an isolated directory for tests. Keep all runtime files and sensitive data outside the public repository.

The producer should update sync status after each actual successful/failed check. If a mail or task service fails temporarily, retain known unresolved items rather than inventing new records or erasing history.
