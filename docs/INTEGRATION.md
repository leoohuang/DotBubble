# Local integration protocol

DotBubble does not access a mailbox, calendar or generative AI service itself. An authorized assistant or script may write the local reminder feed and handle explicit user help requests. The app checks its local files approximately every five seconds when running.

## Feed

```sh
python3 scripts/feed.py replace <<'JSON'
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

Timestamps must be ISO 8601 UTC strings such as `2027-01-05T12:00:00Z`. The adapter rejects duplicate IDs, reversed start/deadline and invalid priorities. It replaces the feed atomically. An external refresh does not overwrite manual tasks or local state.

## Commands

| Command | Purpose |
| --- | --- |
| `python3 scripts/feed.py replace` | Replace the producer feed using a JSON array from stdin. |
| `python3 scripts/feed.py show` | Read current producer feed, local completion/snooze state and manual reminders. Private output. |
| `python3 scripts/feed.py record-sync ok` | Record a successful source check even if no feed items change. |
| `python3 scripts/feed.py record-sync error` | Record a failed producer check, without inventing unseen items. |
| `python3 scripts/feed.py pending-requests` | Read explicit local help requests. |
| `python3 scripts/feed.py ack <UUID>` | Acknowledge one request after the actual response was provided. |

## Assistance lifecycle

A user explicitly selects **协助** (Help) on a detail card. DotBubble writes a unique local request with the reminder reference and timestamp. Pending clicks are deduplicated.

The connected producer should verify the task/source, handle only the user's explicit request and respond in its authorized channel. Acknowledge the exact UUID only after verified handling:

```sh
python3 scripts/feed.py ack <UUID>
```

The card then displays an acknowledged state. DotBubble cannot itself confirm email was sent, a job application was submitted, or an external task was completed.

## Private local storage

The default directory is `~/Library/Application Support/DotBubble/`. Feed, state, manual tasks, pending and handled assistance records and sync heartbeat are stored separately. Set `DOTBUBBLE_HOME` to an isolated directory for tests. Keep all runtime files and sensitive data outside the public repository.

The producer should update sync status after each actual successful/failed check. If a mail or task service fails temporarily, retain known unresolved items rather than inventing new records or erasing history.
