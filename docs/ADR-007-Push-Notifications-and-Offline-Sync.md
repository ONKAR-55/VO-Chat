# ADR-007: Privacy-Preserving Push Notifications and Offline Message Synchronization

## Status
Accepted

## Context
VO Chat is a privacy-first messaging application featuring End-to-End Encryption (E2EE) and Secure Chat Visibility (SCV). When mobile clients enter the background or are terminated by the OS, real-time WebSockets (Socket.IO) disconnect to preserve battery and system resources.

To provide a seamless messaging experience, the system requires a mechanism to alert users of incoming messages while adhering strictly to VO Chat's core privacy guarantees:
1. **Zero Plaintext Leakage to Notification Services:** Push notification gateways (Google Firebase Cloud Messaging / Apple Push Notification service) must never receive message plaintext, media, or cryptographic keys.
2. **SCV Alignment:** Push notifications for SCV-enabled conversations must not leak sender names or message snippets onto lock screens or notification centers.
3. **Push as Wake-Up, Not Store:** Push notifications are untrusted wake-up signals. The authoritative, end-to-end encrypted message envelopes are only delivered over authenticated TLS connections upon client resumption.
4. **Resilient Token Lifecycle:** Device tokens must be strictly bound to authenticated device IDs, updated on rotation, and invalidated upon logout or device revocation.

---

## Decision

### 1. Payload Architecture & Zero-Knowledge Envelopes
Push payloads dispatched by the VO Chat backend to FCM/APNs contain strictly metadata:
- **Notification Title:**
  - Standard conversation: Sender display name or `VO Chat`.
  - SCV-enabled conversation: Fixed generic title `VO Chat`.
- **Notification Body:**
  - Standard conversation: `New encrypted message received`.
  - SCV-enabled conversation: `You have a new secure message`.
- **Data Payload (Key-Value pairs):**
  - `conversationId`: UUID of the conversation.
  - `messageId`: UUID of the message.
  - `sequenceNumber`: Deterministic sequence number.
  - `type`: `new_message`.
  - `timestamp`: ISO-8601 server timestamp.
  - **Forbidden fields:** Ciphertext payloads, plaintext bodies, sender phone numbers, pre-keys, or ratchet state.

### 2. Device Push Token Lifecycle
- **Registration:**
  - Clients retrieve an FCM token upon startup and register it via `PUT /api/v1/devices/:deviceId/push-token`.
  - The endpoint authenticates the caller, verifies device ownership, stores the token, and updates `push_token_updated_at`.
  - **Token Deduplication:** If another device record previously held this push token (e.g. app reinstalled or device restored), the old record's token is set to `NULL` to prevent duplicate deliveries.
- **Rotation:**
  - The client listens to FCM's `onTokenRefresh` stream and re-registers the new token immediately.
- **Revocation / Logout:**
  - Client calls `DELETE /api/v1/devices/:deviceId/push-token` on logout.
  - Device revocation in `DELETE /api/v1/devices/:deviceId` clears the push token and invalidates active sessions.
  - If FCM returns an invalid or unregistered token error during dispatch, the backend automatically clears the token (`push_token = NULL`).

### 3. Backend Dispatch Strategy
- When a message is sent (`POST /api/v1/messages` or Socket.IO `send_message`):
  1. Message envelope is persisted and assigned a monotonic sequence number.
  2. If recipient's device is active in the conversation socket room, real-time delivery occurs directly over Socket.IO.
  3. If recipient device is disconnected from the socket room:
     - Query active devices for the recipient with non-null `push_token`.
     - Construct privacy-safe FCM payload respecting the recipient's SCV flag for that conversation.
     - Dispatch push notification asynchronously via `NotificationService`.

### 4. Client Offline Synchronization Flow
- **Resume Hook:** When the Flutter app transitions from `AppLifecycleState.paused`/`inactive` to `AppLifecycleState.resumed`, `ChatProvider` invokes `syncOfflineMessages()`.
- **Notification Tap Navigation:**
  - Tapping a notification opens VO Chat. `FirebaseMessaging.onMessageOpenedApp` extracts `conversationId`.
  - Navigates to `/chat/:conversationId`.
  - **SCV Enforcement:** If the conversation is SCV-enabled, `ChatScreen` initializes in `CONCEALED` state. The user must authenticate biometrically before the synced messages are decrypted and displayed.

---

## Consequences
- **Positive:** Full privacy preservation. Neither Google, Apple, nor network observers can inspect message content from push traffic.
- **Positive:** Complies with Android 13+ runtime notification permissions and iOS APNs requirements.
- **Positive:** Decouples notification delivery from authoritative message persistence, ensuring consistency even if notifications are dropped or delayed.
- **Trade-off:** Push notifications cannot display message previews on lock screens; users see a generic indicator until opening the app. This is an intentional privacy trade-off aligned with VO Chat's core mission.
