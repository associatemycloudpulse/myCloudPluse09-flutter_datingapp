# Dating Cloud — Backend team requirements

**Share this file with the backend team.**  
Date: 2026-11-28  
App: Flutter member app (`Dating_Cloud`)  
API base (current): `https://dating-backend-k53l.onrender.com/api/v1`

---

## 1. Incoming call when app is killed — why it fails

### Simple explanation (Hindi + English)

App **foreground / background** mein call socket se aa sakti hai (`call:incoming`).  
Lekin jab user app **force-close / kill** karta hai:

- Socket connection **band** ho jati hai.
- Sirf **FCM push** phone ko jaga sakta hai.
- Hamari app mein Firebase **configure nahi** hai (`google-services.json` missing, `.env` mein `FIREBASE_*` empty).
- `CALLS_API.md` mein **FCM call payload** document nahi hai — backend ko yeh clearly bhejna hoga.

**Isliye killed state pe incoming call notification nahi aati.** Ye Flutter bug nahi; push pipeline incomplete hai.

### What already works in the app

| Piece | Status |
| --- | --- |
| `POST /calls`, accept/reject/cancel/end | Client wired |
| `GET /calls/active` | Client wired (restore after tap / reconnect) |
| Socket `call:incoming` / `call:accepted` / … | Client wired (app open) |
| Local notification UI for call | Client wired |
| Deep link `call:{callId}` → open call screen | Client wired |
| `POST /devices` with FCM token | Client wired **but never gets a real token** without Firebase |

### What we verified against live API (2026-11-28)

| Request | Result | Meaning |
| --- | --- | --- |
| `GET /api/v1/calls/active` | **401** | Route **exists** (auth required) |
| `GET /api/v1/devices` | **404** | GET list may not exist; app uses **POST** `/devices` |
| `GET /api/v1/support/faqs` | **200** | Backend reachable |
| `android/app/google-services.json` | **Missing** | FCM cannot start |
| Firebase dart-defines | **Empty** | FCM disabled at runtime |

### Ask backend (checklist)

Please confirm / implement:

1. **On `POST /calls` (callee side):** send high-priority **FCM data message** to callee’s registered devices.
2. **Payload must include at least:**

```json
{
  "type": "CALL_INCOMING",
  "callId": "665f...",
  "callType": "VIDEO",
  "conversationId": "cnv_...",
  "callerId": "usr_...",
  "callerName": "Alex",
  "callerPhotoUrl": "https://..."
}
```

3. Prefer **data-only** (or data + notification) so the app can show a full-screen / high-importance call notification.
4. Android: priority **high**; TTL short (~30–45s matching ring timeout).
5. Also send FCM for: `CALL_MISSED`, `CALL_CANCELLED`, `CALL_ENDED` so UI/notifications stay consistent.
6. Confirm `POST /devices` accepts Android FCM registration tokens and stores them per user.
7. Document the exact FCM payload in `CALLS_API.md` (currently missing).
8. Confirm Agora is configured on server (`FEATURE_NOT_CONFIGURED` must not return on start/accept in staging).

### Ask app owner (Flutter / Firebase)

1. Create Firebase project → download `android/app/google-services.json`.
2. Fill `.env` / `config/api.local.json`:

```text
FIREBASE_API_KEY=...
FIREBASE_APP_ID=...
FIREBASE_MESSAGING_SENDER_ID=...
FIREBASE_PROJECT_ID=...
FIREBASE_STORAGE_BUCKET=...
```

3. Rebuild app with `--dart-define-from-file=...` so FCM enables.
4. After login, verify backend received `POST /devices` with a non-empty `pushToken`.

**Until both sides are done, killed-state incoming calls will not work.**

---

## 2. Call REST APIs (already expected by the app)

Base: `{HOST}/api/v1` · Auth: `Authorization: Bearer <accessToken>`

| Method | Path | Purpose |
| --- | --- | --- |
| POST | `/calls` | Start AUDIO/VIDEO — body `{ conversationId, type }` → call + Agora credentials |
| GET | `/calls/active` | Restore ringing/accepted call |
| GET | `/calls` | History |
| POST | `/calls/:callId/accept` | Callee → credentials |
| POST | `/calls/:callId/reject` | Callee |
| POST | `/calls/:callId/cancel` | Caller |
| POST | `/calls/:callId/end` | Hang up |
| POST | `/calls/:callId/gifts` | Gift during call |
| POST | `/devices` | Register FCM token |
| DELETE | `/devices/:deviceId` | Unregister |

Socket namespace `/v1` events already used by app: `call:incoming`, `call:accepted`, `call:rejected`, `call:cancelled`, `call:ended`, `call:missed`, `call:busy`.

---

## 3. Live Streaming — client wired to `docs/api/LIVE_API.md`

Flutter **Live** tab uses mock fixtures only when `DATA_MODE=mock` (or hybrid with `live` mocked).  
In **api** mode it calls the Live REST + socket surface documented in `docs/api/LIVE_API.md`.

### Client ↔ API mapping

| # | Method | Path | Client |
| --- | --- | --- | --- |
| 1 | GET | `/live/streams?page=&limit=` | Feed list |
| 2 | POST | `/live/streams` | Host start (ready; UI host-go-live optional) |
| 3 | GET | `/live/streams/:id` | Room details |
| 4 | POST | `/live/streams/:id/join` | Viewer join + Agora audience creds |
| 5 | POST | `/live/streams/:id/leave` | Viewer leave |
| 6 | POST | `/live/streams/:id/end` | Host end |
| 7 | POST | `/live/streams/:id/heartbeat` | Every ~15s (+ socket `live:heartbeat`) |
| 8 | POST | `/live/streams/:id/token` | Agora renew on `onTokenPrivilegeWillExpire` |
| 9 | GET/POST | `/live/streams/:id/comments` | History + send |
| 10 | POST | `/live/streams/:id/likes` | Reactions |
| 11 | POST | `/live/streams/:id/gifts` | Store gift ids + idempotencyKey |
| 12 | POST | `/live/streams/:id/report` | Report (+ leave when `alsoBlock`) |
| 13 | GET | `/live/categories` | Optional |

### Agora (Live Broadcasting)

| Item | Calls | Live (app) |
| --- | --- | --- |
| Channel profile | Communication | **Live Broadcasting** |
| Roles | Both broadcasters | Host = broadcaster, viewers = **audience** |
| Tokens | `/calls` | `/live/streams/:id/join` + `/token` |

### Socket events (client listens / emits)

`live:subscribe`, `live:join`, `live:leave`, `live:heartbeat`, `live:comment`, `live:reaction`  
Server → client: `live:started`, `live:ended`, `live:viewer_count`, `live:comment`, `live:comment_removed`, `live:reaction`, `live:gift`, `live:kicked`, `live:error`

### Still optional / out of band

- **Host go-live UI** in the member tab (API ready; product may add later)
- **FCM `LIVE_STARTED`** when host goes live (needs Firebase in app)
- Confirm staging has Agora Live certificate configured (`FEATURE_NOT_CONFIGURED` otherwise)

---

## 4. Other gaps useful for release

| Topic | Status | Ask |
| --- | --- | --- |
| Clear chat history (keep conversation) | Soft-delete conversation only | If product needs “clear messages”, add e.g. `DELETE /conversations/:id/messages` with watermark |
| Firebase | Not configured in app | Owner must add configs |
| Live | Client wired to LIVE_API.md | Confirm staging Agora + sample hosts |

---

## 5. Suggested backend reply format

Please reply with:

1. FCM call payload JSON you will send (exact keys).
2. Confirmation staging Live Agora tokens work (`POST /live/streams/:id/join`).
3. Staging base URL + test accounts for 2-device call / live test.
4. Confirmation that `POST /devices` stores Android FCM tokens today.

---

*Generated for Dating Cloud Flutter client. Live client follows `docs/api/LIVE_API.md`.*
