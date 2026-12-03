# Live Streaming API

Real-time live streaming. Media runs on **Agora RTC** (host = publisher, viewers = audience). This API handles the stream lifecycle, viewer presence, comments, reactions, gifts and reports, and issues short-lived Agora tokens.
**Never** put `AGORA_APP_CERTIFICATE` in the app. Uses the same `AGORA_APP_ID` / `AGORA_APP_CERTIFICATE` as calls. In the Flutter app use Agora channel profile **Live Broadcasting**, with `ClientRole.Broadcaster` for the host and `ClientRole.Audience` for viewers.

Base URL: `/api/v1/live`. All routes need `Authorization: Bearer <accessToken>`. Responses use the standard envelope `{ success, data, meta }` / `{ success: false, error: { code, message, details } }`.

## REST

| Method | Path | Purpose |
|---|---|---|
| GET | `/streams?page=&limit=&category=&search=` | Running streams (busiest first). Hosts you blocked, or who blocked you, are hidden. Returns `{ items, page, limit, total }`. |
| POST | `/streams` | Start a stream. Body `{ title, category?, thumbnailUrl?, allowComments?, allowGifts? }`. Returns stream info + `channelName` + host `agora` credentials. One live stream per host (`409 ALREADY_LIVE`). |
| GET | `/streams/:streamId` | Details/status (also for ended streams). |
| POST | `/streams/:streamId/join` | Join as viewer. Returns `agora` (audience) + `viewerCount`. Safe to repeat: a member is counted once and keeps the same `uid`. |
| POST | `/streams/:streamId/leave` | Leave (idempotent). |
| POST | `/streams/:streamId/end` | Host only. Returns `{ streamId, status: "ended", endedAt, viewerCount, peakViewerCount, endReason }`. Repeating returns the same result. |
| POST | `/streams/:streamId/heartbeat` | Keeps a viewer counted / keeps the host's stream alive. **Send every ~15 s** (REST or socket `live:heartbeat`). |
| POST | `/streams/:streamId/token` | Renew Agora credentials (tokens last 1 hour; renew when Agora fires `onTokenPrivilegeWillExpire`). |
| GET | `/streams/:streamId/comments?limit=` | Recent visible comments, oldest first. |
| POST | `/streams/:streamId/comments` | `{ text }` (1–300 chars). REST fallback; the socket is preferred. |
| POST | `/streams/:streamId/comments/:commentId/remove` | Host hides a comment for everyone. |
| POST | `/streams/:streamId/viewers/:userId/remove` | Host removes a viewer; they cannot rejoin. |
| POST | `/streams/:streamId/likes` | `{ reaction? }` — `LIKE` (default), `HEART`, `FIRE`, `CLAP`, `LAUGH`. |
| POST | `/streams/:streamId/gifts` | `{ giftId, quantity? (1–10), recipientUserId?, idempotencyKey }`. Uses the existing store catalog/wallet; price is always taken from the server. A repeated `idempotencyKey` returns the original transaction with `replayed: true` and does not charge again. Returns `{ transaction, gift, remainingBalance, wallet, replayed }`. |
| POST | `/streams/:streamId/report` | `{ reason, details?, alsoBlock? }` (same as message reports). Filed as `targetType: LIVE_STREAM` against the host. With `alsoBlock` (default) the reporter also leaves the stream. |

## Errors

Standard codes; the app switches on `details[0].reason` where `field` is `stream`:

| Situation | HTTP / code | reason |
|---|---|---|
| Stream ended | 409 `CONFLICT` | `STREAM_ENDED` |
| Not joined (or removed by the sweep) | 409 `CONFLICT` | `NOT_JOINED` (call `/join` again) |
| Already hosting | 409 `CONFLICT` | `ALREADY_LIVE` |
| Host tries to join own stream | 409 `CONFLICT` | `HOST_CANNOT_JOIN` |
| Blocked either way | 403 `USER_BLOCKED` | `USER_BLOCKED` |
| Removed by host | 403 `FORBIDDEN` | `REMOVED_FROM_STREAM` |
| Comments / gifts off | 403 `FORBIDDEN` | `COMMENTS_DISABLED` / `GIFTS_DISABLED` |
| Not enough coins | 403 `FORBIDDEN` | `coinBalance` / `INSUFFICIENT_COINS` |
| Not the host | 403 `FORBIDDEN` | — |
| Rate limited | 429 `RATE_LIMITED` | `Retry-After` header |
| Bad comment | 400 `VALIDATION_ERROR` | `MAX_300`, `LINKS_NOT_ALLOWED`, `DUPLICATE` |
| Agora not configured | 501 `FEATURE_NOT_CONFIGURED` | — |

Limits: 5 stream starts/min, 5 comments per 10 s per stream, 10 reactions per 2 s, 30 gifts/min, 20 heartbeats/min (all per member; in-memory, per server process).

## Socket.IO (`/v1`, same JWT handshake)

Rooms: each stream has a room joined with `live:join`; a lobby room (joined with `live:subscribe`) receives start/end events for the browse screen. After a reconnect the socket loses its rooms, so **re-send `live:join` (and `live:subscribe`)**. Every client event takes an optional ack and answers `{ ok: true, data? }` or `{ ok: false, error: { code, message } }`; failures are also sent as `live:error`.

| Event | Direction | Payload |
|---|---|---|
| `live:subscribe` / `live:unsubscribe` | client → server | — |
| `live:join` | client → server | `{ streamId }` — host or a viewer who already called REST `/join`. Ack data: `{ streamId, isHost, viewerCount }` |
| `live:leave` | client → server | `{ streamId }` |
| `live:heartbeat` | client → server | `{ streamId }` |
| `live:comment` | client → server | `{ streamId, text }` — ack data is the comment |
| `live:reaction` | client → server | `{ streamId, reaction? }` |
| `live:comment` | server → room | `{ streamId, commentId, user: { id, name, profileImage }, text, timestamp, moderationStatus }` |
| `live:comment_removed` | server → room | `{ streamId, commentId }` |
| `live:reaction` | server → room | `{ streamId, userId, reaction, timestamp }` |
| `live:viewer_count` | server → room | `{ streamId, viewerCount, timestamp }` |
| `live:gift` | server → room | `{ streamId, transactionId, sender, gift, quantity, timestamp }` |
| `live:ended` | server → room + lobby | `{ streamId, endedAt, reason }` — `HOST_ENDED`, `HOST_DISCONNECTED` |
| `live:started` | server → lobby | `{ streamId, host, title, startedAt }` |
| `live:kicked` | server → member | `{ streamId }` |
| `live:error` | server → member | `{ code, message, streamId? }` |

## Presence and cleanup

* Viewer count = viewers with `active: true`, recounted on every join/leave/removal (never trusted from clients). One row per member per stream, so rejoins never double-count.
* A sweep runs every 10 s: viewers silent for **45 s** are removed from the count; a host silent for **60 s** loses the stream (`endReason: HOST_DISCONNECTED`, `live:ended` sent). This also cleans up streams left running by a crashed server.
* Statuses: `live`, `ending`, `ended`, `failed` (only `live` and `ended` are produced today).

## Not included yet

* **Follow host / push notifications:** the app has no follow API and FCM is not configured (`push.service.js`), so there is no "host went live" push. Online clients get `live:started` on the lobby room.
* **Host earnings:** gifts are charged to the sender and totalled on the stream (`giftCoinTotal`); the host's wallet is not credited, matching call gifts.
* Comment retention is 30 days (TTL). Reports and gift transactions are kept.
