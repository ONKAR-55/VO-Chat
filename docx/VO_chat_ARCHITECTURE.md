# VO chat --- System Architecture Document (ARCHITECTURE)

**Document status:** Initial architecture draft\
**Product:** VO chat\
**Version:** 0.1\
**Last updated:** 12 November 2026\
**Target platforms:** Android and iOS\
**Primary mobile framework:** Flutter\
**Backend direction:** Node.js, Express.js, Socket.IO, PostgreSQL

> This document defines the initial technical architecture for VO chat.
> It is a working baseline, not a final implementation specification.
> Decisions involving cryptographic protocols, key recovery, device
> linking, retention and platform-specific security must be validated
> before implementation.

------------------------------------------------------------------------

## 1. Purpose

This document describes the major components, responsibilities,
communication paths, data boundaries and deployment direction for VO
chat.

VO chat is a privacy-first messaging application. Its defining feature,
**Secure Chat Visibility (SCV)**, keeps a protected conversation's
message area empty until the local user successfully authenticates. SCV
must gate access to message decryption or protected plaintext; it must
not be implemented as a cosmetic overlay over content that is otherwise
readily accessible.

The architecture has four primary goals:

1.  Support reliable one-to-one real-time messaging on Android and iOS.
2.  Keep message encryption and decryption on user devices.
3.  Make SCV a device-enforced local access-control boundary.
4.  Minimize server access to message contents and unnecessary user
    metadata.

## 2. Architecture principles

-   **Client-side cryptography:** Plaintext messages are encrypted
    before leaving the sender's device and decrypted only on an
    authorized recipient device.
-   **Server as a relay:** Backend services authenticate accounts,
    authorize routing, queue ciphertext and coordinate delivery. They
    must not receive message plaintext or private messaging keys.
-   **Fail-closed SCV:** If authentication fails, is cancelled, becomes
    unavailable or the app cannot establish the required protected-key
    state, protected content remains concealed.
-   **Platform-native security:** Use Android and iOS secure storage and
    biometric APIs through maintained integrations and native platform
    capabilities.
-   **Established cryptography:** Adopt a recognized, reviewed protocol
    implementation. Do not invent a proprietary encryption protocol or
    cryptographic primitives.
-   **Minimal metadata:** Store only the metadata required for account
    operation, routing, delivery, abuse prevention and reliability.
    Document unavoidable metadata.
-   **Modular design:** Keep presentation, application logic, messaging
    transport, cryptographic operations and persistence separated.
-   **Incremental delivery:** Build and validate a small one-to-one
    messaging foundation before adding groups, calls or multi-device
    complexity.

## 3. System context

### 3.1 External actors and services

  -----------------------------------------------------------------------
  Actor / service                     Interaction with VO chat
  ----------------------------------- -----------------------------------
  Android user                        Uses the Flutter application on an
                                      Android device

  iOS user                            Uses the Flutter application on an
                                      iPhone

  Push notification service           Delivers generic notification
                                      alerts through FCM or APNs

  Object storage                      Stores client-encrypted attachments
                                      in a later release

  Operations team                     Monitors service health without
                                      access to message plaintext
  -----------------------------------------------------------------------

### 3.2 System context diagram

``` mermaid
flowchart LR
    A[Android Flutter Client] <-->|TLS: API and encrypted envelopes| B[VO chat Backend]
    C[iOS Flutter Client] <-->|TLS: API and encrypted envelopes| B
    B <--> D[(PostgreSQL)]
    B --> F[FCM / APNs]
    A -. generic push .-> F
    C -. generic push .-> F
    B --> G[Encrypted Object Storage - later]
```

The push notification service is used to alert a device that activity is
available. It must not receive message plaintext, private keys or
sensitive conversation content.

## 4. High-level architecture

VO chat is divided into four logical layers:

1.  **Mobile client layer:** Flutter UI, local state, authentication
    prompts and device-side cryptography.
2.  **Application service layer:** Node.js APIs, authorization,
    real-time message routing and delivery coordination.
3.  **Persistence layer:** PostgreSQL for account and routing metadata,
    optional Redis for ephemeral coordination, and encrypted local
    storage on devices.
4.  **External infrastructure layer:** Push notification providers and,
    later, encrypted attachment storage.

### 4.1 Logical architecture diagram

``` mermaid
flowchart TB
    subgraph CLIENT["Mobile Clients - Android and iOS"]
        UI[Flutter Presentation Layer]
        APP[Application and Feature Layer]
        SCV[Secure Chat Visibility Controller]
        BIO[Native Biometric and Device Authentication]
        CRYPTO[Cryptographic Protocol Adapter]
        KEY[Platform Key Protection Adapter]
        LOCAL[(Encrypted Local Message Store)]
        SOCKET[Realtime Client]
        API[HTTP API Client]

        UI --> APP
        APP --> SCV
        SCV --> BIO
        SCV --> KEY
        APP --> CRYPTO
        CRYPTO --> KEY
        APP --> LOCAL
        APP --> SOCKET
        APP --> API
    end

    subgraph SERVER["VO chat Backend"]
        GATE[API Gateway / Middleware]
        AUTH[Authentication and Session Service]
        USERS[User and Device Service]
        KEYS[Public Key Bundle Service]
        CONV[Conversation and Membership Service]
        MSG[Message Relay and Delivery Service]
        PUSH[Push Notification Dispatcher]
        WS[WebSocket / Socket.IO Gateway]

        GATE --> AUTH
        GATE --> USERS
        GATE --> KEYS
        GATE --> CONV
        GATE --> MSG
        WS --> MSG
        MSG --> PUSH
    end

    DB[(PostgreSQL)]

    API --> GATE
    SOCKET <--> WS
    AUTH --> DB
    USERS --> DB
    KEYS --> DB
    CONV --> DB
    MSG --> DB
```

The diagram shows logical responsibilities, not a requirement to deploy
every module as a separate microservice. The initial backend should be a
**modular monolith** to reduce operational complexity.

## 5. Mobile application architecture

### 5.1 Framework

-   Flutter and Dart.
-   Android and iOS targets from one primary application codebase.
-   Native platform integrations for biometric authentication, secure
    key storage and platform-specific privacy controls.
-   Feature-oriented modules with clear boundaries.

### 5.2 Suggested Flutter project structure

``` text
vo_chat/
├── android/
├── ios/
├── assets/
├── lib/
│   ├── app/
│   │   ├── app.dart
│   │   ├── router/
│   │   └── theme/
│   ├── core/
│   │   ├── config/
│   │   ├── errors/
│   │   ├── network/
│   │   ├── platform/
│   │   └── utils/
│   ├── features/
│   │   ├── authentication/
│   │   ├── identity/
│   │   ├── devices/
│   │   ├── conversations/
│   │   ├── messaging/
│   │   ├── secure_visibility/
│   │   ├── biometrics/
│   │   ├── cryptography/
│   │   ├── notifications/
│   │   └── settings/
│   ├── data/
│   │   ├── local/
│   │   ├── remote/
│   │   └── repositories/
│   └── main.dart
├── test/
└── pubspec.yaml
```

This is a proposed organization. Exact files and package choices should
be created when the implementation phase begins.

### 5.3 Mobile responsibility boundaries

  -----------------------------------------------------------------------
  Module                              Responsibility
  ----------------------------------- -----------------------------------
  Presentation                        Screens, widgets, navigation and
                                      user interaction

  Authentication                      Account sign-in, sign-up and
                                      session handling

  Identity                            User identity and device identity

  Conversations                       Conversation list, participants and
                                      local settings

  Messaging                           Message composition, receive flow
                                      and delivery state

  Cryptography                        Adapter to the selected E2EE
                                      protocol implementation

  Secure visibility                   SCV policy, visibility state and
                                      lock lifecycle

  Biometrics                          Native biometric and
                                      device-credential prompts

  Key protection                      Platform-backed key storage and
                                      access controls

  Local persistence                   Encrypted message envelopes and
                                      permitted local metadata

  Notifications                       Generic push alerts and
                                      notification routing
  -----------------------------------------------------------------------

The UI must not implement cryptographic operations itself. It should
request operations from application services and security interfaces.

## 6. Backend architecture

### 6.1 Initial backend style

Use a **modular monolith** built with Node.js and Express.js. Real-time
messaging can use Socket.IO or a compatible WebSocket implementation.

This approach provides clear module boundaries without the deployment
and observability overhead of microservices. Modules can be separated
later if scale or operational requirements justify it.

### 6.2 Suggested backend project structure

``` text
vo-chat-backend/
├── src/
│   ├── config/
│   ├── common/
│   │   ├── errors/
│   │   ├── middleware/
│   │   ├── validation/
│   │   └── logging/
│   ├── modules/
│   │   ├── authentication/
│   │   ├── users/
│   │   ├── devices/
│   │   ├── key-bundles/
│   │   ├── conversations/
│   │   ├── messages/
│   │   ├── delivery/
│   │   └── notifications/
│   ├── realtime/
│   ├── database/
│   ├── app/
│   └── server/
├── migrations/
├── tests/
├── docs/
└── package.json
```

### 6.3 Backend module responsibilities

  -----------------------------------------------------------------------
  Module                              Responsibility
  ----------------------------------- -----------------------------------
  Authentication                      Account authentication,
                                      token/session issuance and
                                      revocation

  Users                               Private profile and username lookup

  Devices                             Device registration, device status
                                      and revocation

  Key bundles                         Publish and retrieve
                                      protocol-required public
                                      identity/prekey material

  Conversations                       Conversation creation, membership
                                      and authorization

  Messages                            Validate and accept encrypted
                                      message envelopes

  Delivery                            Queue, route, retry and acknowledge
                                      ciphertext delivery

  Notifications                       Send generic FCM/APNs notifications

  Realtime                            Authenticated socket connections
                                      and event delivery

  Operations                          Health checks, metrics, safe audit
                                      events and abuse controls
  -----------------------------------------------------------------------

Backend modules must never request or store client private messaging
keys or plaintext message bodies.

## 7. Communication architecture

### 7.1 HTTP API

Use HTTPS REST endpoints for operations such as:

-   Account registration and login.
-   User profile and contact discovery.
-   Device registration and revocation.
-   Public key bundle publication and retrieval.
-   Conversation creation and membership.
-   Message history envelope synchronization.
-   Message delivery acknowledgement.
-   Privacy settings that are safe to synchronize.

Exact routes, request schemas and response schemas belong in a separate
API specification.

### 7.2 Real-time transport

Use an authenticated WebSocket connection, implemented initially with
Socket.IO, for:

-   New encrypted message envelopes.
-   Delivery acknowledgements.
-   Connection and reconnection events.
-   Relevant conversation events.
-   Generic incoming-message notification triggers.

Socket authentication and authorization must be enforced on connection
and for every event. A valid socket connection alone must not grant
access to arbitrary conversations.

### 7.3 Message delivery flow

``` mermaid
sequenceDiagram
    participant A as Sender Device
    participant S as VO chat Backend
    participant DB as PostgreSQL
    participant R as Recipient Device

    A->>A: Compose plaintext message
    A->>A: Encrypt using E2EE session
    A->>S: Submit encrypted envelope over TLS
    S->>S: Authenticate sender and authorize conversation
    S->>DB: Store/queue ciphertext and routing metadata
    S-->>A: Accepted acknowledgement
    S-->>R: Deliver encrypted envelope over socket
    R->>R: Validate and store encrypted envelope
    R-->>S: Delivery acknowledgement
    R->>R: Decrypt only when local access policy permits
```

The server may inspect routing and protocol envelope metadata needed to
deliver a message, but it must not decrypt the content. The precise
metadata visible to the server depends on the selected protocol and
system design.

## 8. End-to-end encryption architecture

### 8.1 Design direction

The application must use an established end-to-end messaging protocol
with a maintained implementation that supports the required platforms
and licensing model.

The protocol evaluation should consider:

-   Authenticated identity and key establishment.
-   Asynchronous/offline session setup.
-   Forward secrecy.
-   Post-compromise security where supported.
-   Device identity and key changes.
-   Prekey lifecycle and replenishment.
-   Multi-device implications.
-   Group messaging support if planned.
-   Flutter/Android/iOS integration quality.
-   Maintenance, audit history and license compatibility.

A Signal-family protocol implementation may be evaluated, but the exact
library and integration must not be assumed until technical validation
is complete.

### 8.2 Cryptographic boundaries

  Data or operation                  Location
  ---------------------------------- --------------------------------------
  Message plaintext before sending   Sender device only
  Message encryption                 Sender device
  Encrypted message envelope         Transported through backend
  Ciphertext queue/history           Backend, subject to retention policy
  Message decryption                 Authorized recipient device
  Private messaging keys             Device-side protected key management
  Public identity/prekey material    Backend distribution service
  Attachment encryption              Sender device before upload
  Attachment decryption              Authorized recipient device

Do not create a custom cryptographic protocol, custom cipher or
improvised key exchange.

## 9. Secure Chat Visibility (SCV) architecture

### 9.1 Feature definition

SCV is a per-conversation, local content-visibility and key-access
control.

When SCV is enabled:

-   The conversation remains present in the chat list.
-   Opening it does not reveal message history, message text, attachment
    previews or other content.
-   The message area appears empty or otherwise content-free.
-   Incoming encrypted envelopes may still be received and stored.
-   Successful local authentication authorizes access to the protected
    message-decryption capability.
-   Leaving the conversation or a defined lock event conceals content
    again.

SCV is not a server-side chat lock. It should be enforced on every
device independently, because the biometric identity and protected keys
belong to that device.

### 9.2 SCV component model

``` mermaid
flowchart TD
    OPEN[User opens conversation]
    CHECK{Is SCV enabled locally?}
    NORMAL[Normal conversation rendering]
    EMPTY[Render empty/concealed message area]
    AUTH[Invoke native biometric authentication]
    RESULT{Authentication succeeds?}
    DENY[Keep content concealed]
    KEY[Authorize protected key access]
    DEC[Decrypt permitted messages]
    SHOW[Render conversation]
    LOCK[Leave chat, background, timeout or lock event]
    CLEAR[Conceal UI and invalidate visibility authorization]

    OPEN --> CHECK
    CHECK -->|No| NORMAL
    CHECK -->|Yes| EMPTY
    EMPTY --> AUTH
    AUTH --> RESULT
    RESULT -->|No| DENY
    DENY --> EMPTY
    RESULT -->|Yes| KEY
    KEY --> DEC
    DEC --> SHOW
    SHOW --> LOCK
    LOCK --> CLEAR
    CLEAR --> EMPTY
```

### 9.3 Key-protection direction

The implementation should use a layered key design:

1.  The selected E2EE protocol manages messaging identity and session
    keys.
2.  Local message data is stored as encrypted envelopes and/or protected
    local records.
3.  SCV controls access to the local capability required to decrypt
    protected conversation content.
4.  A device-protected key or key-encryption key is held using platform
    security facilities.
5.  The operating system's biometric policy authorizes access to the
    protected key operation where supported.
6.  The app decrypts content only after authorization and keeps
    plaintext exposure as short as practical.
7.  On a lock event, the app clears rendered content, invalidates the
    visibility session and releases sensitive in-memory references where
    feasible.

The exact key hierarchy must be reviewed against the selected E2EE
protocol. SCV must not weaken the protocol's forward-secrecy or recovery
properties.

### 9.4 Platform considerations

**Android** - Evaluate Android Keystore-backed keys and
user-authentication requirements. - Use BiometricPrompt through a
maintained integration or a carefully reviewed native bridge. - Evaluate
device credential fallback and biometric enrollment invalidation
behaviour. - Apply secure-window controls where appropriate, while
documenting their limitations.

**iOS** - Evaluate Keychain access-control policies and
LocalAuthentication. - Use Secure Enclave-backed operations where
supported by the selected key design and device. - Define behaviour for
biometric enrollment changes, passcode changes and unavailable
biometrics. - Conceal sensitive UI when the app becomes inactive or
enters the background.

**Cross-platform rule:** A Flutter plugin's successful authentication
callback is not, by itself, proof that a protected key is secure. The
native key-access policy must enforce the intended authorization
boundary.

### 9.5 SCV lock events

Initial proposed lock events:

-   User navigates away from the protected conversation.
-   App enters the background or inactive state.
-   Device locks.
-   The configured visibility session expires.
-   Authentication state becomes invalid.
-   The app encounters an unrecoverable security-state error.

The app must conceal sensitive UI promptly. The design should avoid
keeping plaintext in global application state, long-lived caches, logs,
analytics or crash reports.

### 9.6 SCV fallback and recovery

PIN fallback, biometric unavailability, biometric enrollment changes,
lost-device recovery and device replacement must be defined in the
security design.

A locally entered PIN must not be treated as a simple UI flag. Any
fallback must use a secure verifier or key-unlocking design with rate
limiting and a documented recovery policy. Do not store a PIN in
plaintext or send it to the backend.

## 10. Data architecture

### 10.1 PostgreSQL

PostgreSQL stores the minimum server-side information required for
account operation, device/key discovery, conversation authorization and
encrypted message delivery.

Proposed logical entities:

  -----------------------------------------------------------------------
  Entity                              Description
  ----------------------------------- -----------------------------------
  users                               Account identifier, username and
                                      minimal profile fields

  devices                             Registered device identifier,
                                      public identity information and
                                      status

  sessions                            Session identifiers, expiry and
                                      revocation information

  key_bundles                         Public identity/prekey material
                                      required by the selected protocol

  conversations                       Conversation identifier and minimal
                                      metadata

  conversation_members                Participant and
                                      membership/authorization records

  message_envelopes                   Ciphertext, routing references,
                                      protocol metadata and delivery
                                      state

  delivery_events                     Minimal delivery coordination
                                      records, with retention limits

  privacy_preferences                 Server-synchronized preferences
                                      that do not contain secrets
  -----------------------------------------------------------------------

This is a conceptual model. Detailed columns, constraints, indexes,
relationships, migrations and retention rules must be specified
separately.

### 10.2 Local device storage

The local database may contain:

-   Encrypted message envelopes or encrypted message records.
-   Conversation identifiers and non-sensitive display metadata.
-   Delivery and synchronization state.
-   Local SCV preference and lock state.
-   References to platform-protected keys, never raw private keys in
    ordinary preferences.

Any plaintext cache must be minimized, short-lived and protected. SCV
must ensure that protected plaintext is not available to normal UI
queries before authentication.

### 10.3 Redis (Optional Scope)

Redis is optional in the first implementation. It may be used for:

-   Ephemeral presence, if presence is included.
-   Rate limiting.
-   Short-lived delivery coordination.
-   Socket/session coordination in a scaled deployment.

Redis must not be used as a long-term plaintext message store. Its
persistence, backups and access controls must be configured according to
the sensitivity of the data it contains.

### 10.4 Attachments

For a later media release:

1.  The sender encrypts the file locally.
2.  The encrypted file is uploaded to object storage.
3.  The message carries an encrypted attachment reference and required
    decryption material inside the E2EE message.
4.  The recipient downloads the ciphertext.
5.  The recipient decrypts locally after authorization.

Object storage must not receive plaintext media or reusable decryption
keys.

## 11. Authentication, identity and device model

The account authentication model and cryptographic device identity are
separate concerns.

-   **Account identity** identifies the user's service account.
-   **Device identity** identifies a particular installation/device in
    the E2EE system.
-   **Session credentials** authorize API and socket access.
-   **Messaging identity keys** authenticate cryptographic protocol
    identities.
-   **SCV local authorization** gates access to protected content on
    that device.

A backend login must not automatically imply that a device is trusted
for E2EE. Device registration, key publication, device revocation and
key-change verification need explicit flows.

The exact account identifier (username, email, phone or combination),
account recovery and device-linking model remain open decisions.

## 12. API and event boundaries

Detailed API contracts will be maintained separately. Initial API
groups:

  API group        Example responsibilities
  ---------------- ------------------------------------------------
  Authentication   Register, login, refresh, logout
  Users            Profile and contact discovery
  Devices          Register, list and revoke devices
  Key bundles      Publish and retrieve public protocol material
  Conversations    Create, list and authorize membership
  Messages         Submit and synchronize encrypted envelopes
  Delivery         Acknowledge delivery and retry state
  Privacy          Read/update permitted synchronized preferences

Initial real-time event categories:

-   `message:send`
-   `message:deliver`
-   `message:ack`
-   `conversation:update`
-   `device:revoked`
-   `key:changed`

These are provisional event names. Every event must be authenticated,
validated, authorized, rate-limited as appropriate and versioned safely.

## 13. Deployment architecture

### 13.1 Initial deployment direction

-   Deploy the Node.js backend as one modular application.
-   Use a managed PostgreSQL instance or a securely administered
    PostgreSQL deployment.
-   Add Redis only when a concrete requirement exists.
-   Use HTTPS/WSS for all client-server communication.
-   Keep secrets in a managed secret store or protected deployment
    environment.
-   Use separate development, testing/staging and production
    environments.
-   Store encrypted backups and test restoration.
-   Restrict database and administrative network access.
-   Configure safe operational logs and monitoring.

### 13.2 Deployment diagram

``` mermaid
flowchart TB
    A[Android App] -->|HTTPS / WSS| B[Backend Deployment]
    C[iOS App] -->|HTTPS / WSS| B
    B --> D[(Managed PostgreSQL)]
    B -. optional .-> E[(Redis)]
    B --> F[FCM / APNs]
    B -. later .-> G[Encrypted Object Storage]
```

The exact cloud provider and hosting plan are not fixed in this
document. Select infrastructure after reviewing cost, data residency,
operational needs, backup capabilities and security controls.

## 14. Reliability and failure handling

-   Reconnect real-time connections with bounded retry and backoff.
-   Treat duplicate message delivery as possible; use stable message
    identifiers and idempotent processing.
-   Do not mark a message as delivered merely because the server
    accepted it.
-   Keep server acknowledgements distinct from recipient-device delivery
    and read status.
-   Queue encrypted envelopes for offline recipients according to the
    retention policy.
-   Handle expired, revoked or invalid device sessions.
-   If key material is unavailable or invalid, fail safely and show a
    recoverable error rather than displaying unverified content.
-   If SCV authentication or key access fails, keep the conversation
    concealed.
-   Avoid silently downgrading an encrypted conversation to plaintext.

## 15. Security and observability boundaries

Operational visibility is necessary, but monitoring must not become a
source of sensitive data leakage.

Allowed operational telemetry may include:

-   Service health and latency.
-   Request and socket error categories.
-   Queue depth and retry counts.
-   App and backend version.
-   Non-content security events, subject to minimization.

Never log:

-   Message plaintext.
-   Private keys, session secrets or key-encryption keys.
-   PINs, passwords, authentication tokens or recovery secrets.
-   Decrypted attachment contents.
-   Sensitive notification content.

Access to production systems, databases, logs and backups must be
role-restricted and audited.

## 16. Architecture decisions and open questions

  ----------------------------------------------------------------------------
  ID                Decision          Current direction      Status
  ----------------- ----------------- ---------------------- -----------------
  ADR-001           Mobile framework  Flutter                Proposed

  ADR-002           Backend style     Node.js modular        Proposed
                                      monolith               

  ADR-003           Real-time         Socket.IO / WebSocket  Proposed
                    transport                                

  ADR-004           Primary database  PostgreSQL             Proposed

  ADR-005           Message security  Established E2EE       Required;
                                      protocol               selection pending
                                      implementation         

  ADR-006           SCV enforcement   Local protected-key    Required
                                      access, not UI-only    
                                      hiding                 

  ADR-007           Biometric         Native platform        Required;
                    integration       authentication and key implementation
                                      policies               pending

  ADR-008           Account identity  Username/email/phone   Open
                                      policy                 

  ADR-009           PIN fallback and  Secure fallback policy Open
                    recovery                                 

  ADR-010           Multi-device      Defer unless MVP       Proposed
                    support           requirement changes    

  ADR-011           Redis             Optional; introduce    Proposed
                                      when justified         

  ADR-012           Hosting provider  Select after           Open
                                      deployment evaluation  

  ADR-013           Message retention Define delivery and    Open
                                      deletion windows       

  ADR-014           Encrypted local   Select and validate    Open
                    database                                 
  ----------------------------------------------------------------------------

Record changes to these decisions in this section or in a dedicated
Architecture Decision Record (ADR) log. Do not silently change
cryptographic or key-management decisions during implementation.