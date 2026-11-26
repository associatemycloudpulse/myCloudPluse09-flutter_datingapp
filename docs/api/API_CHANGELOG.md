# API changelog

## 2026-11-19 — Support Idempotency-Key + atomic daily ticket quota

### `POST /api/v1/support/tickets` — **MODIFIED**

| Aspect | Before | After |
|--------|--------|--------|
| Header `Idempotency-Key` | Not required | **Required** UUID |
| Daily limit | In-memory express-rate-limit (race-prone) | **MongoDB atomic** `SupportTicketQuota` (5 / rolling 24h per user or guest IP) |
| Duplicate submit | Created another ticket | Same key + same body → **replay original 201**; same key + different body → **409** `Idempotency-Key REUSED` |
| Schema | — | Stores `idempotencyKey` on ticket (unique partial index) |

Auth unchanged (optional). Idempotent retries **do not** consume another quota slot.

---

### `POST /api/v1/support/tickets/:ticketId/messages` — **MODIFIED**

| Aspect | Before | After |
|--------|--------|--------|
| Header `Idempotency-Key` | Not required | **Required** UUID |
| Duplicate reply | Could insert twice | Same key + same body → replay; different body → **409**; concurrent same key → one message |
| Schema | — | Message may store `idempotencyKey` |
| Soft limit | 30/hour memory | Unchanged (in addition to idempotency) |

Ownership + CLOSED → 409 unchanged.

---

## 2026-11-19 — Notifications enrichment + two-way support + unread helpers

### `GET /api/v1/support/tickets` — **ADDED**

| Aspect | Value |
|--------|--------|
| Auth | Required (`requireAuth`) |
| Permissions | Owner tickets only (`userId` = caller) |
| Query | Cursor pagination `?cursor=&limit=` (default/max same as other lists) |
| Response | `{ items: TicketSummary[], nextCursor }` |

`TicketSummary` includes `id`, `category`, `subject`, `status`, contact fields, `messageCount`, `lastMessageAt`, `lastMessageAuthor`, `lastMessagePreview`, timestamps. Full message history remains on `GET /support/tickets/:ticketId`.

Guests cannot call this endpoint.

---

### `POST /api/v1/support/tickets/:ticketId/messages` — **ADDED**

| Aspect | Value |
|--------|--------|
| Auth | Required |
| Rate limit | **30 / hour / user** |
| Body | `{ "body": "…" }` (1–5000 chars) |
| Ownership | Ticket `userId` must match caller → else `404` |
| Closed | `status === CLOSED` → `409` |
| Status | `OPEN` or `RESOLVED` → set to `IN_PROGRESS` |
| Response | `201` full ticket as member view (messages include new USER row) |

Backward compatible: existing create/get ticket endpoints unchanged.

---

### `GET /api/v1/notifications` — **MODIFIED (response additive)**

Auth unchanged. Items may now include richer `title`/`body` and `data` keys (all string map values):

| Type | Notable `data` fields |
|------|------------------------|
| `NEW_MESSAGE` | `senderDisplayName`, `senderPhotoUrl?`, `preview`, `messageKind`, gift/emoji fields when applicable |
| `NEW_MATCH` | `otherUserId`, `otherDisplayName`, `otherPhotoUrl?`, `conversationId` |
| `NEW_LIKE` | `destination=matches_received` (liker remains anonymous) |
| `VERIFICATION_RESULT` | `status`, `reason?`, `destination=profile_verify` |
| `SYSTEM` | `kind` = `SUPPORT_REPLY` \| `ADMIN_WARNING` \| `ADMIN_ANNOUNCEMENT` (+ ticket/campaign fields) |

Enum types unchanged: `NEW_MATCH`, `NEW_MESSAGE`, `NEW_LIKE`, `VERIFICATION_RESULT`, `SYSTEM`.

---

### `GET /api/v1/notifications/unread-count` — **ADDED**

| Aspect | Value |
|--------|--------|
| Auth | Required |
| Response | `{ "count": number }` — own unread only |

---

### `POST /api/v1/notifications/read-all` — **ADDED**

| Aspect | Value |
|--------|--------|
| Auth | Required |
| Effect | Sets `readAt` on all of the caller's unread notifications |
| Response | `{ "updated": number }` |

---

### `POST /api/v1/admin/support/tickets/:ticketId/messages` — **MODIFIED (notify payload)**

Auth/permissions/body unchanged. Member notify now includes:

- `data.kind=SUPPORT_REPLY`
- `ticketId`, `ticketSubject`, `preview`
- `body` = short reply preview (guests still skip notify)

---

### Socket — `notification:new` — **ADDED**

Emitted to the recipient's authenticated user room after a successful `notifyUser` create.

Payload: `{ notification: <inbox item> }`.

**Not** emitted for mass admin campaigns (`insertMany` inbox only; clients recover via `GET /notifications` / unread-count).

---

## 2026-11-19 — Support tickets: contact fields + guest submissions

### `POST /api/v1/support/tickets` — **MODIFIED**

| Aspect | Before | After |
|--------|--------|--------|
| Auth | Required (`requireAuth`) | **Optional** (`optionalAuth`). Missing Bearer = guest. Invalid Bearer still `401`. |
| Rate limit | 5 / day / user | Auth: **5 / day / user**. Guest: **5 / day / IP**. |
| Stored identity | `userId` required | Auth: `userId` set. Guest: `userId` **null**. |
| Contact | Not stored | Always stores `contactName`, `contactEmail`. |

#### Request body

| Field | Before | After |
|-------|--------|--------|
| `category` | Required (`ACCOUNT`, `BILLING`, `SAFETY`, `BUG`, `OTHER`) | Unchanged |
| `subject` | Required, 3–120 | Unchanged |
| `message` | Required, 10–5000 | Unchanged |
| `name` | — | Guest: **required**, 1–80. Auth: **optional** (backfill `Profile.displayName`). |
| `email` | — | Guest: **required**, valid email ≤254 (lower-cased). Auth: **optional** (backfill `User.email`). |

Example (guest):

```json
{
  "name": "Alex Kumar",
  "email": "alex@example.com",
  "category": "ACCOUNT",
  "subject": "Cannot sign in",
  "message": "Detailed description of the issue..."
}
```

Example (authenticated, backward compatible):

```json
{
  "category": "BUG",
  "subject": "App crashes",
  "message": "The app closes when I open chat."
}
```

#### Response `201` — additive fields

```json
{
  "id": "tkt_…",
  "category": "BUG",
  "subject": "App crashes",
  "status": "OPEN",
  "contactName": "Alex Kumar",
  "contactEmail": "alex@example.com",
  "createdAt": "…",
  "messages": [
    { "id": "tkm_…", "author": "USER", "body": "…", "createdAt": "…" }
  ]
}
```

#### Errors

- Guest missing/invalid `name` / `email` → `400 VALIDATION_ERROR` with field details.
- Auth with no account email and omitted `email` → `400` on `email`.
- Over limit → `429 RATE_LIMITED`.

---

### `GET /api/v1/support/tickets/:ticketId` — **MODIFIED (response only)**

| Aspect | Change |
|--------|--------|
| Auth | Unchanged — still required; ownership by `userId`. Guests cannot fetch. |
| Response | Additive: `contactName`, `contactEmail`. |

---

### `GET /api/v1/admin/support/tickets` — **MODIFIED (response + search)**

| Aspect | Change |
|--------|--------|
| Auth / permissions | Unchanged (`SUPPORT.VIEW`) |
| Query `q` | Also matches `contactName`, `contactEmail` (plus subject, ticket id, user id) |
| Item fields | Additive: `contactName`, `contactEmail`. Guest tickets: `user: null`. |

---

### `GET /api/v1/admin/support/tickets/:ticketId` — **MODIFIED (response)**

| Aspect | Change |
|--------|--------|
| Auth / permissions | Unchanged (`SUPPORT.VIEW`) |
| Response | Additive: `contactName`, `contactEmail`. Guest: `user: null`. |

---

### `PATCH /api/v1/admin/support/tickets/:ticketId` — **UNCHANGED behavior**

Permissions, body `{ status }`, and audit `TICKET_STATUS_CHANGED` unchanged. Works for guest tickets.

---

### `POST /api/v1/admin/support/tickets/:ticketId/messages` — **MODIFIED (notify only)**

| Aspect | Change |
|--------|--------|
| Auth / permissions | Unchanged (`SUPPORT.EDIT`) |
| Body | Unchanged `{ body }` |
| Reply / status / audit | Unchanged |
| Notification | **Skip** `notifyUser` when ticket has no `userId` (guest). Member tickets still notified. |

---

### Endpoints **not** added

No new ticket APIs or models. Same `SupportTicket` collection and same paths.
