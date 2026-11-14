# VO chat --- Security Design and Threat Model

**Document status:** Initial security design draft\
**Product:** VO chat\
**Version:** 0.1\
**Last updated:** 13 November 2026\
**Applies to:** Android and iOS clients, backend services, databases,
real-time transport, notifications and future attachment storage

> This is a security design baseline, not a security certification or
> audit report. Cryptographic protocol and library selection, key
> lifecycle, recovery, platform enforcement and operational controls
> must be validated before production use.

## 1. Purpose

This document defines the security objectives, threat model, trust
boundaries, security controls and verification expectations for VO chat.

VO chat is a privacy-first messaging application with end-to-end
encrypted messaging and **Secure Chat Visibility (SCV)**. When SCV is
enabled for a conversation, the conversation remains accessible from the
chat list, but its message area remains empty or content-free until the
local user successfully authenticates. Authentication must authorize
access to the protected message-decryption capability. A UI overlay
alone is insufficient.

This document complements `PRD.md`, `ARCHITECTURE.md` and `PWD.md`.

## 2. Security objectives

1.  **Message confidentiality:** Only authorized participants' devices
    can decrypt message contents.
2.  **Message integrity and authenticity:** Recipients can verify
    messages through the selected protocol.
3.  **Forward secrecy:** Compromise of a current key should not
    automatically reveal previously protected messages, according to the
    protocol's guarantees.
4.  **Post-compromise security:** The protocol should support recovery
    after compromise where supported.
5.  **Local content protection:** Stored messages and sensitive local
    state are protected against casual and unauthorized access.
6.  **SCV access control:** Protected content remains unavailable until
    local authentication and the protected-key operation succeed.
7.  **Device and session security:** Revoked devices cannot continue
    receiving new messages as trusted devices.
8.  **Metadata minimization:** Collect and retain only operationally
    necessary metadata.
9.  **Secure failure behaviour:** Failed or uncertain security
    operations fail closed.
10. **Accurate claims:** Product security claims must match verified
    capabilities and platform limitations.

## 3. Scope and assumptions

### 3.1 In scope

-   Account authentication and session management.
-   Device registration and revocation.
-   End-to-end encryption and key distribution.
-   Local encrypted storage and key protection.
-   SCV and biometric/PIN authorization.
-   Notification privacy.
-   Backend APIs, WebSocket events and message routing.
-   Database, cache, backups and logs.
-   Encrypted attachment design for a later release.
-   Build, release and dependency security.

### 3.2 Assumptions

-   The device operating system and security services are not fully
    compromised.
-   The user installs an authentic VO chat build.
-   The selected cryptographic implementation is correctly integrated
    and maintained.
-   Users may lose devices, change biometric enrollment, reinstall the
    app or have sessions revoked.
-   Backend, network, push service and storage providers must not be
    trusted with message plaintext.
-   An authorized recipient can copy, photograph or disclose content
    after viewing it.
-   Platform biometric APIs authenticate against an enrolled device
    authenticator; they do not prove a globally unique real-world
    identity.

### 3.3 Limitations

VO chat cannot guarantee prevention of: - External photography or
recording using another device. - Malware or a fully compromised
operating system reading application memory. - A rooted/jailbroken
device bypassing local controls. - An authorized recipient copying
content after reveal. - Every operating-system, hardware, supply-chain
or zero-day vulnerability. - All traffic analysis by network
observers. - Metadata exposure inherently required by the service unless
separately mitigated.

These limitations must be reflected in user-facing claims.

## 4. Assets to protect

  -----------------------------------------------------------------------
  Asset                   Examples                Required protection
  ----------------------- ----------------------- -----------------------
  Message plaintext       Text and future media   E2EE and tightly
                          content                 controlled local access

  Messaging private keys  Identity, session and   Device-side protected
                          ratchet secrets         storage and protocol
                                                  lifecycle

  SCV key material        Keys controlling local  Platform-backed access
                          message access          control

  Account credentials     Passwords or passkeys   Secure authentication;
                                                  never log secrets

  Session credentials     Access/refresh tokens   Secure storage, expiry,
                                                  rotation and revocation

  Device identity         Device keys and         Authenticated
                          registration state      registration and change
                                                  verification

  PIN fallback            PIN or derived verifier No plaintext storage;
                                                  throttling and recovery
                                                  design

  Message envelopes       Ciphertext and protocol Integrity, correct
                          metadata                protocol handling and
                                                  retention limits

  Attachments             Encrypted files and     Client-side encryption
                          references              and integrity

  Metadata                Identifiers, timestamps Minimization,
                          and delivery state      authorization and
                                                  retention

  Backups and logs        Database backups and    Access restriction,
                          diagnostics             encryption and content
                                                  minimization
  -----------------------------------------------------------------------

## 5. Threat actors

-   **Casual physical viewer:** Someone who can open an unattended or
    unlocked device.
-   **Unauthorized device user:** Someone with temporary device access
    but without the intended authenticator.
-   **Malicious recipient:** A legitimate recipient who discloses
    messages after viewing them.
-   **Network attacker:** An actor attempting interception, replay,
    tampering or disruption.
-   **Malicious/compromised server operator:** An actor with backend or
    server-data access.
-   **Account attacker:** An actor attempting credential theft, session
    takeover or unauthorized device registration.
-   **Malicious dependency or build actor:** An actor compromising an
    SDK, package, build pipeline or update.
-   **Device malware:** Malicious software with privileges on a
    compromised device.
-   **Abusive user:** An actor attempting spam, enumeration, harassment
    or denial of service.

## 6. Trust boundaries

``` mermaid
flowchart TB
    subgraph A["Sender device"]
        P[Message plaintext]
        E[E2EE encryption]
        K[Protected private keys]
        P --> E
        K --> E
    end
    subgraph N["Untrusted network"]
        T[TLS transport]
    end
    subgraph S["Backend - not trusted with plaintext"]
        API[Authenticated API and socket gateway]
        R[Authorization and ciphertext routing]
        DB[(Ciphertext and minimal metadata)]
        API --> R --> DB
    end
    subgraph B["Recipient device"]
        ENV[Encrypted envelope]
        SCV[SCV controller]
        BIO[Native authentication]
        KEY[Protected key operation]
        DEC[Local decryption]
        UI[Visible conversation]
        ENV --> DEC
        SCV --> BIO --> KEY --> DEC --> UI
    end
    E --> T --> API
    DB --> T --> ENV
```

Trust rules: - The backend enforces account and conversation
authorization but is not trusted with message plaintext. - The network
is untrusted; use authenticated TLS. - Push providers must not receive
message contents or secret material. - Local plaintext remains sensitive
after SCV authentication. - Platform biometric and secure-key facilities
are trust anchors, subject to device and OS security. - Third-party
libraries and plugins are part of the attack surface.

## 7. Initial threat analysis

Risk levels are provisional and must be revisited after implementation.

  -------------------------------------------------------------------------
  ID                Threat             Initial risk      Required
                                                         mitigation
  ----------------- ------------------ ----------------- ------------------
  T-001             Backend reads      Critical          Client-side E2EE;
                    messages                             no plaintext or
                                                         private messaging
                                                         keys on server

  T-002             Someone opens an   High              SCV-gated key
                    SCV chat on an                       access and prompt
                    unattended phone                     concealment

  T-003             App-switcher       High              Conceal sensitive
                    snapshot reveals                     UI before
                    messages                             background
                                                         snapshot

  T-004             Notification       High              Generic
                    reveals protected                    notifications; no
                    content                              protected previews

  T-005             Local database is  High              Encrypted storage,
                    copied                               protected keys,
                                                         minimal plaintext
                                                         caching

  T-006             Session token is   High              Secure token
                    stolen                               storage, expiry,
                                                         rotation and
                                                         revocation

  T-007             Unauthorized       Critical          Authenticated
                    device is enrolled                   enrollment, user
                                                         verification and
                                                         key-change
                                                         warnings

  T-008             Envelope is        High              Protocol
                    modified or                          authentication,
                    replayed                             replay handling
                                                         and message
                                                         identifiers

  T-009             PIN is guessed or  High              Secure
                    extracted                            verifier/key
                                                         design, throttling
                                                         and recovery
                                                         policy

  T-010             Biometric          High              Native
                    enrollment changes                   access-control
                                                         policy and
                                                         documented
                                                         recovery behaviour

  T-011             Plaintext leaks    High              Redaction, safe
                    into logs/crash                      telemetry and
                    reports                              leakage tests

  T-012             Malicious          High              Later-release
                    attachment is                        validation, safe
                    opened                               rendering and
                                                         sandboxing

  T-013             User enumeration   Medium/High       Rate limits,
                    or spam                              privacy-aware
                                                         discovery and
                                                         abuse controls

  T-014             Dependency/build   High              Dependency review,
                    pipeline is                          CI protections and
                    compromised                          signed releases

  T-015             Metadata reveals   Medium/High       Minimize fields,
                    communication                        restrict access
                    patterns                             and define
                                                         retention

  T-016             Revoked device     High              Server-side
                    uses stale                           revocation and
                    credentials                          protocol
                                                         key/device-state
                                                         updates
  -------------------------------------------------------------------------

## 8. End-to-end encryption requirements

### 8.1 Protocol selection

Use a recognized, maintained E2EE messaging protocol implementation. A
Signal-family implementation may be evaluated, but selection must
consider:

-   Android and iOS support and integration path.
-   Maintenance status, security history and audit evidence.
-   Protocol conformance tests.
-   License compatibility.
-   Offline/asynchronous session establishment.
-   Identity and prekey management.
-   Forward secrecy and post-compromise security properties.
-   Device addition, revocation and key-change behaviour.
-   Future group messaging requirements.

Do not implement a new cipher, custom key exchange, homemade ratchet or
ad hoc cryptographic composition.

### 8.2 Implementation rules

-   Use protocol-provided secure random generation.
-   Use authenticated encryption as specified by the selected protocol.
-   Follow the protocol's nonce, key derivation and rotation
    requirements.
-   Validate protocol inputs and key material.
-   Handle identity-key changes visibly and safely.
-   Keep private keys on client devices.
-   Do not silently downgrade to plaintext if encryption setup fails.
-   Keep cryptographic code behind a small, testable adapter.
-   Pin and review dependency versions; respond to security advisories.

### 8.3 Server restrictions

The backend may handle opaque ciphertext envelopes, routing identifiers,
necessary protocol metadata, public identity/prekey material, delivery
state and minimized operational metadata.

The backend must not handle message plaintext, client private identity
keys, session/ratchet secrets, attachment plaintext, PINs, biometric
templates or reusable message-decryption keys.

## 9. Secure Chat Visibility (SCV)

### 9.1 Security objective

SCV is a per-conversation, local content-visibility and key-access
control. It is not a server-side chat lock.

When enabled: 1. The conversation remains visible in the chat list. 2.
Opening it reveals no message history, text, attachment preview or other
sensitive content. 3. Incoming messages may be received and stored as
encrypted envelopes. 4. The user invokes native biometric authentication
to reveal the conversation. 5. Successful authentication authorizes a
protected key operation or equivalent secure access control. 6. Only
then may the app decrypt and render permitted history. 7. Failed,
cancelled or unavailable authentication leaves content concealed. 8.
Leaving the chat, backgrounding, device locking or expiry conceals
content again according to policy.

### 9.2 SCV must not be UI-only

Unacceptable designs include: - Decrypting every message immediately on
receipt. - Keeping protected plaintext in general-purpose app state or
an unprotected database. - Placing a blank overlay over plaintext that
remains readily accessible. - Treating a boolean such as
`isAuthenticated = true` as sufficient key authorization. - Storing an
encryption key beside the encrypted database without platform-enforced
protection.

SCV must gate the key operation or protected-data access that makes
plaintext available.

### 9.3 Android considerations

Evaluate: - Android Keystore-backed key material. - Key authorization
requiring appropriate user authentication. - BiometricPrompt and
supported device-credential policies. - Authentication validity windows
and per-use authentication options. - Key invalidation after biometric
enrollment changes. - Secure-window protections for sensitive screens,
with limitations documented.

### 9.4 iOS considerations

Evaluate: - Keychain access-control policies. - LocalAuthentication. -
Appropriate biometric-set access controls where supported. - Secure
Enclave-backed operations where suitable. - Behaviour after biometric
enrollment or passcode changes. - Concealment when the app becomes
inactive or enters background.

A Flutter biometric success callback alone is insufficient if it does
not protect the underlying key operation.

### 9.5 PIN fallback

PIN fallback remains an open security decision. If supported: - Never
store or transmit the PIN in plaintext. - Use a reviewed,
purpose-appropriate PIN/password derivation or verification design. -
Enforce local attempt throttling and increasing delays. - Define reset
and recovery without creating a trivial SCV bypass. - Decide whether PIN
is an alternative authenticator or a recovery mechanism. - Do not
silently fall back to a weaker method after biometric failure.

### 9.6 Plaintext lifetime and UI concealment

After authentication: - Decrypt only content required for the authorized
visibility session. - Avoid unnecessary plaintext copies. - Keep
plaintext out of global state, debug output, analytics and crash
reports. - Clear rendered content and sensitive state on lock events. -
Release sensitive references where feasible; managed runtimes cannot
guarantee perfect memory zeroization. - Prevent sensitive app-switcher
snapshots. - Keep notification previews generic. - Do not pre-render
protected content in hidden widgets or accessibility labels before
authorization.

### 9.7 SCV acceptance tests

-   Protected chat opens with no message content before authentication.
-   Incoming protected messages do not appear as plaintext in
    notifications.
-   Successful authentication enables the intended conversation.
-   Failed, cancelled and locked-out attempts leave content concealed.
-   PIN fallback follows its approved policy.
-   Navigating away conceals content.
-   Backgrounding and device locking conceal content promptly.
-   App-switcher snapshots contain no protected content.
-   Process restart does not silently restore a previously visible
    session.
-   Local storage inspection does not reveal protected plaintext or raw
    private keys.
-   UI-state manipulation alone cannot expose content without the
    protected key operation.

## 10. Account authentication and session security

-   Use a reviewed account authentication flow.
-   If passwords are selected, store only modern password-hash
    verifiers.
-   Prefer phishing-resistant options where feasible.
-   Rate-limit login, registration, recovery and verification endpoints.
-   Use short-lived access credentials and carefully managed refresh
    credentials.
-   Store tokens in platform-protected storage.
-   Revoke sessions on logout, device revocation and security events.
-   Never put credentials or tokens in URLs, logs or analytics.
-   Separate account authentication from E2EE device identity and SCV
    local authentication.
-   Authorize every protected API operation and real-time event.

Registration method, account recovery and session details remain open
decisions.

## 11. Device identity and key lifecycle

The system must distinguish account identity, device identity, API
session credentials, E2EE identity keys, E2EE session/ratchet keys and
SCV local authorization.

Required considerations: 1. Generate private messaging keys on-device
through the selected protocol implementation. 2. Publish only
protocol-required public material. 3. Authenticate device enrollment. 4.
Provide clear identity-key change warnings or verification. 5. Define
prekey replenishment and deletion. 6. Revoke devices on user request and
relevant security events. 7. Prevent revoked devices from receiving new
message envelopes. 8. Define lost-device and replacement behaviour. 9.
Do not make SCV keys recoverable merely by logging into the account on
another device. 10. Design key backup and recovery separately from
ordinary account recovery.

## 12. Local data and storage

### 12.1 Local database

-   Encrypt sensitive local message data at rest.
-   Protect database encryption keys with platform-backed key
    facilities.
-   Never put raw keys in source code, app preferences or ordinary
    files.
-   Define encrypted backup and export behaviour.
-   Protect temporary files and attachment caches.
-   Avoid storing protected plaintext when ciphertext can be stored
    instead.

### 12.2 Files and caches

-   Keep sensitive files in application-private storage.
-   Apply platform-appropriate file protection.
-   Do not create plaintext previews for protected conversations before
    SCV authorization.
-   Clean up temporary files according to a documented lifecycle.
-   Review clipboard, share-sheet and export behaviour before enabling
    sensitive-content sharing.

### 12.3 Backups

-   Do not allow unencrypted message databases or private keys into
    platform/cloud backups.
-   Define whether backups are disabled or encrypted client-side.
-   Do not store recovery secrets alongside the backup they unlock.
-   Test restoration and device-loss recovery before enabling backups.

## 13. Network and API security

-   Require HTTPS/WSS with current secure TLS configuration.
-   Use platform-standard certificate validation.
-   Never disable certificate validation in production.
-   Evaluate certificate pinning only with a rotation and recovery
    strategy; it does not replace TLS validation.
-   Authenticate API requests and WebSocket connections.
-   Authorize every conversation read, send and acknowledgement.
-   Validate payload size, type, encoding and schema.
-   Apply rate limits and abuse controls.
-   Use idempotency and replay handling where appropriate.
-   Avoid exposing internal stack traces or database errors.
-   Configure CORS only for actual supported clients; CORS is not
    authorization.
-   Keep secrets in managed secret storage or protected deployment
    configuration.

## 14. Notification security

For SCV-protected conversations: - Use generic text such as "New
message". - Do not include message bodies, attachment names, previews or
sensitive metadata. - Do not include private keys, tokens or decryption
material in push payloads. - Treat push notifications as hints to
synchronize ciphertext, not as message transport of record. - Avoid
exposing sensitive conversation identifiers on lock-screen notifications
where practical. - Notification actions must not bypass normal local
authorization.

## 15. Metadata and privacy

Potentially sensitive metadata includes sender/recipient identifiers,
conversation membership, timestamps, delivery/read events, IP addresses,
device identifiers, presence and contact-discovery queries.

For every metadata field, document: 1. Why it is needed. 2. Who can
access it. 3. How long it is retained. 4. Whether it can be reduced or
removed. 5. Whether it is included in backups or logs.

Do not claim "zero metadata" unless the architecture and operations
demonstrably support that claim.

## 16. Backend, database and operations security

-   Use least-privilege database roles.
-   Restrict production database network access.
-   Encrypt backups and test restoration.
-   Apply schema migrations through reviewed processes.
-   Keep production secrets out of repositories and build logs.
-   Use structured logs with sensitive-field redaction.
-   Restrict administrative access with strong authentication.
-   Audit privileged actions without recording message content.
-   Patch operating systems, runtimes, frameworks and dependencies.
-   Separate development, staging and production environments.
-   Monitor service health and abuse without inspecting message
    plaintext.
-   Define incident response, key compromise and user notification
    procedures.

## 17. Secure development and supply chain

-   Keep dependency lockfiles under version control.
-   Review package maintenance, ownership, licensing and security
    history.
-   Run dependency vulnerability scanning, static analysis and secret
    scanning in CI.
-   Protect release branches and signing credentials.
-   Require review for cryptography, key handling, authentication and
    SCV changes.
-   Build reproducibly where practical.
-   Sign Android and iOS releases through controlled processes.
-   Protect CI/CD credentials and restrict release-pipeline access.
-   Maintain a security update and dependency-removal process.

No production build should contain debug secrets, test accounts, verbose
sensitive logs or development endpoints.

## 18. Security testing strategy

### Unit tests

-   SCV state transitions.
-   Authentication success, failure and cancellation.
-   Key-access authorization decisions.
-   Message-envelope validation.
-   Session expiry and revocation.
-   Safe failure handling and sensitive-data redaction.

### Integration tests

-   Device registration and revocation.
-   Public key bundle publication/retrieval.
-   Encrypted message submission and delivery.
-   Offline queueing and retries.
-   Cross-device key-change behaviour.
-   Biometric and secure-storage integration on real devices.
-   Local database encryption and migration.
-   Notification payload contents.

### Security tests

-   Backend cannot decrypt captured message envelopes.
-   No plaintext or private keys appear in database rows, logs,
    analytics or push payloads.
-   Unauthorized users cannot read or inject messages into another
    conversation.
-   Revoked session credentials are rejected.
-   SCV cannot be bypassed by navigation, backgrounding, process restart
    or UI-state manipulation.
-   Local database extraction does not reveal protected plaintext or raw
    keys.
-   Authentication throttling and abuse controls work.
-   Dependencies and release artifacts are scanned.
-   Android and iOS platform-specific security behaviour is verified.

Automated tests do not replace independent cryptographic review or
penetration testing.

## 19. Incident response

Define procedures for: - Backend credential compromise. - Database or
backup exposure. - Device loss and device revocation. - Suspected
account takeover. - Cryptographic library vulnerability. - Messaging
identity-key compromise. - Malicious release or dependency compromise. -
Unauthorized access to operational systems.

Each procedure should specify detection, containment, credential/key
rotation where appropriate, user communication, evidence preservation
and recovery.

Changing an account password does not automatically repair a compromised
E2EE identity or session; these are distinct security events.

## 20. Security release gates

### Gate A --- Before E2EE implementation

-   [ ] Protocol and library selected with documented rationale.
-   [ ] Platform compatibility and licensing verified.
-   [ ] Device identity and prekey lifecycle designed.
-   [ ] Backend plaintext boundary documented.
-   [ ] Key-change and device-revocation flows specified.

### Gate B --- Before SCV is accepted

-   [ ] SCV protects an actual key operation or protected-data access.
-   [ ] Android key authorization tested on supported devices.
-   [ ] iOS Keychain/LocalAuthentication behaviour tested on supported
    devices.
-   [ ] PIN fallback and recovery policy approved.
-   [ ] Background and app-switcher concealment tested.
-   [ ] No protected plaintext is rendered or cached before
    authorization.
-   [ ] Failure paths keep content concealed.

### Gate C --- Before MVP release

-   [ ] API authorization and session security tested.
-   [ ] Push payloads contain no message content.
-   [ ] Local storage and backup behaviour reviewed.
-   [ ] Sensitive logging and telemetry reviewed.
-   [ ] Dependency and build-pipeline checks pass.
-   [ ] Critical security tests pass on Android and iOS.
-   [ ] Threat model updated to reflect implementation.
-   [ ] Known limitations and security claims documented.
-   [ ] Critical/high unresolved findings are fixed or explicitly
    risk-accepted by the project owner.

## 21. Open security decisions

  -----------------------------------------------------------------------
  ID                      Decision                Status
  ----------------------- ----------------------- -----------------------
  SEC-001                 Exact E2EE protocol and Pending evaluation
                          implementation          

  SEC-002                 Android SCV             Pending prototype
                          key-authorization       
                          design                  

  SEC-003                 iOS SCV Keychain        Pending prototype
                          access-control design   

  SEC-004                 PIN fallback and        Open
                          recovery model          

  SEC-005                 Account recovery and    Open
                          device replacement      

  SEC-006                 Multi-device key        Deferred / needs
                          distribution            decision

  SEC-007                 Encrypted local         Pending selection
                          database and key        
                          hierarchy               

  SEC-008                 Backup policy           Open

  SEC-009                 Message and metadata    Open
                          retention               

  SEC-010                 Device identity         Pending design
                          verification and        
                          key-change UX           

  SEC-011                 Security audit scope    Before production
                          and timing              release

  SEC-012                 Incident response       Before production
                          ownership and process   release
  -----------------------------------------------------------------------

Changes to these decisions must be documented. Do not make
implementation shortcuts that weaken an approved security boundary
without review.

## 22. Definition of security readiness

VO chat is not "fully secure" merely because it uses encryption or
biometric prompts.

Security readiness requires: - A reviewed E2EE protocol
implementation. - Correct device and key lifecycle management. - SCV
enforced by native protected-key access, not only UI state. - Safe local
storage, notifications, backups and app lifecycle handling. - Backend
authorization and metadata controls. - Passing security-focused tests on
both platforms. - Documented limitations and incident procedures. -
Independent review appropriate to the release risk.

------------------------------------------------------------------------

**End of initial security design and threat model.**
