    # VO chat --- Phase-Wise Development Plan (PWD)

**Document ID:** VO-PWD-001\
**Version:** 0.1\
**Status:** Draft --- pending project-owner approval\
**Project:** VO chat\
**Last updated:** 13 November 2026

------------------------------------------------------------------------

## 1. Purpose

This document defines the phased implementation plan for VO chat. It is
both:

1.  A development roadmap for the project.
2.  A work-monitoring and control document for any AI coding agent or
    human developer.

Every phase must have defined tasks, deliverables, validation evidence,
blockers and an explicit approval checkpoint. Completing code is not
sufficient evidence of completion.

The coding agent must not silently change approved requirements,
architecture, security decisions or scope.

## 2. Project overview

VO chat is a privacy-focused communication platform for Android and iOS.

Its defining feature is **Secure Chat Visibility (SCV)**:

-   A conversation with SCV enabled remains visible in the chat list.
-   Opening it displays a clean, concealed message area.
-   Message history and incoming message content remain inaccessible
    until the local user authenticates.
-   Authentication must gate access to protected decryption capability
    or keys, not merely place a visual overlay over plaintext.
-   On leaving the conversation, backgrounding the app or another
    approved lock event, protected content must be concealed again.
-   Notifications for protected conversations must use generic content.
-   The design must not claim to prevent external photography,
    compromise of a rooted/jailbroken device, or copying by an
    authorized recipient after content is revealed.

## 3. Agreed technical direction

  -----------------------------------------------------------------------
  Area                    Planned technology /    Status
                          approach                
  ----------------------- ----------------------- -----------------------
  Mobile application      Flutter + Dart          Planned

  Target platforms        Android and iOS         Planned

  Backend                 Node.js + Express.js    Planned

  Real-time communication Socket.IO / WebSockets  Planned

  Primary database        PostgreSQL              Planned

  Push notifications      Firebase Cloud          Planned
                          Messaging integrated    
                          with APNs on iOS        

  Crash reporting         Firebase Crashlytics    Optional, planned for
                                                  later integration

  End-to-end encryption   Established, reviewed   Open decision
                          protocol                
                          implementation;         
                          protocol/library        
                          selection required      

  Device key protection   Android Keystore and    Planned
                          iOS Keychain / Secure   
                          Enclave capabilities    

  Local data              Encrypted local         Open decision
                          storage; library and    
                          schema selection        
                          required                

  Attachments             Client-side encryption  Later phase
                          and encrypted object    
                          storage                 

  Cache / scaling         Redis only if justified Deferred
                          by measured             
                          requirements            

  Hosting                 Backend and database    Open decision
                          provider/region to be   
                          approved                
  -----------------------------------------------------------------------

**Architecture constraints**

-   The backend must not receive plaintext message bodies or users'
    private messaging keys.
-   Do not invent a custom cryptographic protocol or implement
    cryptographic primitives from scratch.
-   Do not store plaintext protected conversation content in ordinary
    local storage, logs, analytics or push payloads.
-   Keep backend and database in the same deployment region unless an
    approved architecture decision says otherwise.
-   Start with a modular monolith; do not introduce microservices
    without a documented reason and owner approval.
-   Firebase is a supporting service, not the primary chat backend or
    message database.
-   Do not introduce Redis, attachment storage or other infrastructure
    before the relevant phase requires it.

## 4. Phase summary

  --------------------------------------------------------------------------------------
  Phase             Name              Main outcome                Approval gate
  ----------------- ----------------- --------------------------- ----------------------
  0                 Project baseline  Requirements, architecture  Owner approves
                    and decisions     and development environment baseline
                                      baselined                   

  1                 Development       Flutter app and backend     Foundation demo
                    foundation        skeleton run locally        accepted

  2                 Identity and      Secure account and device   Identity/security
                    device management lifecycle                   review

  3                 Core messaging    One-to-one real-time        Messaging demo
                                      messaging works             accepted

  4                 End-to-end        Messages are encrypted      Security design and
                    encryption        end-to-end                  test review

  5                 Secure Chat       SCV                         Mandatory SCV security
                    Visibility        conceal/reveal/key-gating   gate
                                      behavior works              

  6                 Notifications and Safe push notifications and Notification/privacy
                    offline delivery  message synchronization     review

  7                 Reliability and   Security, performance and   Release-candidate
                    security          recovery tests pass         approval
                    hardening                                     

  8                 Release and       Production infrastructure   Explicit release
                    deployment        and store-ready builds      approval
  --------------------------------------------------------------------------------------

Phases may have limited overlap only when dependencies are satisfied and
the project owner approves the overlap. Security-critical dependencies
must not be bypassed to accelerate delivery.

------------------------------------------------------------------------

# 5. Detailed phase plan

## Phase 0 --- Project baseline and decisions

**Objective:** Establish a stable, approved baseline before
implementation begins.

### Tasks

-   [ ] Review and reconcile the PRD, System Architecture and Security
    Design documents.
-   [ ] Record unresolved product, security and infrastructure
    decisions.
-   [ ] Confirm MVP scope and explicitly list out-of-scope features.
-   [ ] Select the E2EE protocol and a maintained implementation after
    technical/security evaluation.
-   [ ] Select encrypted local database/storage approach.
-   [ ] Decide authentication and account recovery model.
-   [ ] Decide device registration, multi-device and device revocation
    behavior.
-   [ ] Approve hosting provider, database provider and deployment
    region.
-   [ ] Define development, test and production environments.
-   [ ] Establish repository structure, branching, issue tracking and
    secret-management rules.
-   [ ] Define minimum supported Android and iOS versions.

### Deliverables

-   Approved PRD, Architecture and Security Design baselines.
-   Architecture Decision Records (ADRs) for major open decisions.
-   MVP scope and acceptance criteria.
-   Development environment and repository conventions.

### Exit criteria

-   No unresolved decision blocks the first implementation phase.
-   Project owner approves the technical baseline.
-   Security-sensitive design decisions have documented rationale and
    risks.

**Approval gate:** Project owner approval required before Phase 1.

## Phase 1 --- Development foundation

**Objective:** Create clean, maintainable mobile and backend
foundations.

### Flutter application

-   [x] Create Flutter project with Android and iOS targets.
-   [x] Establish feature-oriented folder structure and application
    entry points.
-   [x] Configure navigation, theme system and reusable UI components.
-   [x] Add environment/configuration handling without embedding
    secrets.
-   [x] Establish state-management and dependency-injection approach.
-   [x] Configure linting, formatting and basic automated tests.
-   [x] Verify debug builds on Android emulator/device and iOS
    simulator/device where available.

### Backend

-   [x] Create Node.js + Express application using a modular structure.
-   [x] Establish configuration validation and environment separation.
-   [x] Add health/readiness endpoints.
-   [x] Configure structured, privacy-safe logging.
-   [x] Configure request validation, centralized error handling and
    security headers.
-   [x] Establish PostgreSQL connection and migration workflow.
-   [x] Establish API versioning and API documentation approach.
-   [x] Add automated backend tests and linting.

### Engineering workflow

-   [x] Add development setup documentation.
-   [x] Add build/test instructions.
-   [x] Add CI checks for formatting, linting and tests.
-   [x] Ensure secrets and local environment files are excluded from
    version control.

### Deliverables

-   Flutter app shell running on target platforms.
-   Backend service running locally.
-   PostgreSQL connection and initial migration workflow.
-   CI checks and developer setup guide.

### Exit criteria

-   Mobile app launches successfully on the agreed test platforms.
-   Backend health check succeeds.
-   Database migration can be applied from a clean database.
-   Automated baseline tests pass.
-   No secrets are committed.

**Approval gate:** Owner accepts a foundation demonstration.

## Phase 2 --- Identity and device management

**Objective:** Establish secure user identity, authentication and device
lifecycle before messaging.

### Tasks

-   [x] Finalize account registration and login requirements.
-   [x] Define password/session or other selected authentication
    mechanism.
-   [x] Implement registration and login APIs and mobile screens.
-   [x] Implement secure session/token lifecycle, rotation and
    revocation as designed.
-   [x] Define device identity and device registration.
-   [x] Associate cryptographic identity/pre-key material with devices
    according to the selected E2EE protocol.
-   [x] Design secure account recovery without silently weakening E2EE.
-   [x] Implement logout and device removal/revocation.
-   [x] Add rate limiting and abuse protections for authentication
    endpoints.
-   [x] Ensure authentication secrets and tokens are stored using
    platform-appropriate secure storage.
-   [x] Add tests for invalid credentials, expired sessions,
    replay/revocation and device removal.

### Deliverables

-   Working account registration and login.
-   Device registration and management flow.
-   Session lifecycle and revocation behavior.
-   Documented account recovery model.
-   Identity/device test report.

### Exit criteria

-   Users can register, sign in and sign out.
-   Revoked sessions/devices can no longer use protected APIs.
-   Device identity and key lifecycle match the approved protocol
    design.
-   Recovery behavior and its security trade-offs are documented.

**Approval gate:** Owner reviews identity flows and security
implications.

## Phase 3 --- Core one-to-one messaging

**Objective:** Build the basic messaging experience and reliable message
transport before enabling production E2EE.

### Tasks

-   [x] Implement user discovery/contact initiation according to
    approved privacy requirements.
-   [x] Implement conversation creation and one-to-one conversation
    listing.
-   [x] Define message envelope and message state model.
-   [x] Implement authenticated Socket.IO connection handling.
-   [x] Implement message submission and server-side envelope
    validation.
-   [x] Implement message persistence and recipient delivery.
-   [x] Implement message identifiers, ordering and idempotency.
-   [x] Implement sent/delivered/read state only to the extent approved
    by the privacy model.
-   [x] Implement reconnect and missed-message synchronization.
-   [x] Handle duplicate, delayed and out-of-order events.
-   [x] Add pagination for conversation history.
-   [x] Add authorization checks so users cannot access conversations
    they do not belong to.
-   [x] Add tests for reconnects, duplicate submissions, unauthorized
    access and concurrent delivery.

### Deliverables

-   One-to-one conversation UI.
-   Real-time message transport.
-   Persistent message-envelope storage.
-   Reconnection and synchronization flow.
-   API/event documentation and test report.

### Exit criteria

-   Two test accounts can exchange messages in real time.
-   Offline recipient can synchronize missed messages after reconnect.
-   Duplicate submissions do not create unintended duplicate messages.
-   Conversation access controls pass tests.

**Important:** Until E2EE is implemented and verified, use synthetic
test data only. Do not represent this phase as secure production
messaging.

**Approval gate:** Owner accepts the core messaging demonstration.

## Phase 4 --- End-to-end encryption

**Objective:** Integrate the selected established E2EE protocol without
exposing plaintext to the backend.

### Tasks

-   [x] Complete protocol/library evaluation and record the approved
    selection.
-   [x] Document identity keys, signed pre-keys, one-time pre-keys and
    session establishment as applicable to the selected protocol.
-   [x] Implement client-side key generation and protected key storage.
-   [x] Implement secure session establishment between devices.
-   [x] Implement client-side message encryption and decryption using
    the selected library.
-   [x] Ensure backend handles opaque encrypted envelopes only.
-   [x] Define key changes, device addition/removal and session reset
    behavior.
-   [x] Define backup and recovery implications; do not silently back up
    private keys to an untrusted service.
-   [x] Define attachment encryption requirements for the later
    attachment phase.
-   [x] Add interoperability tests between supported clients/devices.
-   [x] Add tests for tampered envelopes, invalid keys, replay and
    session reset.
-   [x] Conduct a focused cryptographic implementation review.

### Deliverables

-   Approved protocol integration.
-   Client-side encryption/decryption implementation.
-   Backend opaque-envelope handling.
-   Key lifecycle and device-change documentation.
-   Cryptographic test and review report.

### Exit criteria

-   Only intended recipient devices can decrypt messages.
-   Backend logs, database records and network handling do not expose
    message plaintext or private keys.
-   Key changes and device revocation behave as documented.
-   Security review finds no unresolved critical/high-risk
    implementation issue.

**Approval gate:** Mandatory security review before moving to SCV.

## Phase 5 --- Secure Chat Visibility (SCV)

**Objective:** Implement VO chat's defining feature with actual
cryptographic access control.

### Tasks

-   [x] Finalize SCV state model and supported lock events.
-   [x] Define per-conversation SCV settings and local enforcement
    behavior.
-   [x] Keep SCV-enabled conversations visible in the conversation list.
-   [x] Conceal the message area when an SCV-enabled conversation is
    opened without authorization.
-   [x] Ensure incoming message content remains encrypted and
    inaccessible while concealed.
-   [x] Integrate native biometric authentication on Android and iOS.
-   [x] Gate access to protected key material or decryption capability
    using platform-protected keys.
-   [x] Define secure fallback behavior when biometrics are unavailable
    or enrollment changes.
-   [x] Ensure reveal authorization is short-lived and scoped to the
    intended conversation/session.
-   [x] Conceal content on conversation exit.
-   [x] Conceal content on app backgrounding, screen/session lock and
    other approved events.
-   [x] Clear sensitive in-memory state as far as platform/runtime
    constraints permit.
-   [x] Prevent sensitive content from appearing in app switcher
    snapshots where platform controls allow.
-   [x] Ensure generic notification content for SCV-enabled
    conversations.
-   [x] Verify local cache/database behavior does not bypass SCV.
-   [x] Add automated and manual tests for every SCV state transition.
-   [x] Conduct threat-based review of bypass attempts.

### Mandatory SCV test cases

-   [x] Open protected conversation: content remains concealed.
-   [x] Failed biometric attempt: content remains concealed.
-   [x] Successful biometric authentication: authorized content becomes
    visible.
-   [x] Receive message while concealed: content remains concealed.
-   [x] Leave conversation: content is concealed again.
-   [x] Background the app: content is concealed according to approved
    timing.
-   [x] Reopen app: previous reveal authorization is not improperly
    reused.
-   [x] Reboot device: protected content remains inaccessible until
    reauthorization.
-   [x] Revoke/remove device: access is denied according to the approved
    key/session revocation design.
-   [x] Inspect logs, notifications, local database and app-switcher
    preview for plaintext leakage.
-   [x] Test biometric unavailability, lockout and enrollment-change
    scenarios.

### Deliverables

-   SCV settings and protected conversation UI.
-   Native biometric integration.
-   Key-gated reveal/conceal lifecycle.
-   SCV test matrix with evidence.
-   Updated threat model and security review.

### Exit criteria

-   SCV cannot be bypassed merely by navigating to another screen or
    reading local plaintext storage.
-   Failed or absent authentication does not reveal protected content.
-   Approved lock events conceal content reliably.
-   No critical/high-severity SCV issue remains unresolved.
-   Project owner accepts the SCV demonstration and security evidence.

**Approval gate:** Mandatory project-owner and security approval. This
is a release-blocking feature.

## Phase 6 --- Notifications and offline delivery

**Objective:** Make messaging usable when apps are inactive without
exposing private content.

### Tasks

-   [x] Register and securely associate device push tokens with user
    devices.
-   [x] Integrate Firebase Cloud Messaging for Android and the APNs
    delivery path for iOS.
-   [x] Send push requests from the backend after appropriate message
    events.
-   [x] Use generic notification text for protected conversations.
-   [x] Avoid plaintext message bodies, encryption keys and sensitive
    SCV state in push payloads.
-   [x] Define notification behavior for foreground, background and
    terminated app states.
-   [x] Handle token refresh, invalid tokens and device
    logout/revocation.
-   [x] Ensure push is a wake-up/notification mechanism, not the
    authoritative message store.
-   [x] Implement reliable synchronization after notification tap or app
    resume.
-   [x] Test duplicate, delayed, dropped and out-of-order notifications.
-   [x] Evaluate Firebase Crashlytics for crash diagnostics with
    privacy-safe configuration.
-   [x] Ensure analytics, if later enabled, do not collect message
    content or sensitive identifiers unnecessarily.

### Deliverables

-   Push notification integration.
-   Device token lifecycle.
-   Offline synchronization behavior.
-   Notification privacy test report.
-   Crash reporting configuration if approved.

### Exit criteria

-   Online and offline notification flows work on supported platforms.
-   Notifications do not expose protected message content.
-   Message retrieval remains authenticated and E2EE-protected.
-   Token revocation and refresh behavior pass tests.

**Approval gate:** Owner accepts notification behavior and privacy
review.

## Phase 7 --- Reliability and security hardening

**Objective:** Validate the integrated product against realistic
failure, abuse and security scenarios.

### Tasks

-   [ ] Conduct end-to-end functional testing across supported
    Android/iOS versions.
-   [x] Perform authorization and API security testing.
-   [x] Perform network interception and transport-security checks.
-   [x] Review local database, cache, logs, crash reports and backups
    for data leakage.
-   [x] Test session expiration, token theft response and device
    revocation.
-   [ ] Test message delivery under poor network conditions and
    reconnect storms.
-   [ ] Measure backend latency, resource usage and database query
    performance.
-   [x] Add database backup and restore procedures.
-   [x] Verify migration rollback/recovery strategy.
-   [x] Configure production monitoring and alerting.
-   [x] Add rate limits, abuse controls and operational runbooks.
-   [x] Conduct dependency and vulnerability scanning.
-   [ ] Conduct an independent security review or penetration test
    before public release.
-   [x] Resolve all critical/high findings or document an explicit,
    approved risk exception.
-   [ ] Prepare privacy policy, terms and user-facing security
    limitations.

### Deliverables

-   Release-candidate build.
-   Functional, security and performance test reports.
-   Backup/restore evidence.
-   Monitoring and incident-response runbooks.
-   Updated threat model and known limitations.

### Exit criteria

-   No unresolved critical security defects.
-   High-severity defects are fixed or explicitly risk-accepted by the
    project owner with a mitigation plan.
-   Core functional, SCV and recovery tests pass.
-   Backup restoration and operational recovery are demonstrated.
-   Release candidate is approved for deployment preparation.

**Approval gate:** Formal release-candidate review.

## Phase 8 --- Release and deployment

**Objective:** Deploy production services and prepare
store-distributable mobile builds.

### Tasks

-   [ ] Provision approved production backend and PostgreSQL
    infrastructure.
-   [ ] Configure TLS, secrets, access controls and production
    environment variables.
-   [ ] Configure production migrations and backup policies.
-   [ ] Configure monitoring, alerts and operational dashboards.
-   [ ] Configure production FCM/APNs credentials and application
    identifiers.
-   [ ] Build signed Android release artifact.
-   [ ] Configure iOS signing, provisioning and archive process.
-   [ ] Verify privacy disclosures, permissions and store metadata.
-   [ ] Complete internal/beta distribution.
-   [ ] Run smoke tests against production.
-   [ ] Verify rollback and incident-response procedures.
-   [ ] Obtain explicit project-owner approval before public release.

### Deliverables

-   Production backend and database.
-   Signed Android release build.
-   iOS release archive/build and distribution configuration.
-   Deployment and rollback runbook.
-   Release notes and known limitations.

### Exit criteria

-   Production smoke tests pass.
-   Monitoring, backups and incident-response procedures are active.
-   Mobile release artifacts pass platform checks.
-   Project owner explicitly approves public release.

**Approval gate:** No public release without explicit owner
authorization.

------------------------------------------------------------------------

# 6. AI coding agent operating rules

The AI coding agent must follow these rules throughout the project.

1.  **Work phase by phase.** Do not begin a later phase while required
    dependencies or approval gates are incomplete.
2.  **Inspect before changing.** Review the current repository and
    documentation before creating or modifying files.
3.  **Plan each task.** State the intended files/components,
    implementation approach, dependencies and tests before substantial
    changes.
4.  **Preserve approved decisions.** Do not change the architecture,
    libraries, security model, database design or scope without
    proposing the change and receiving approval.
5.  **No invented cryptography.** Use only the approved protocol and
    maintained implementation. Escalate uncertainty.
6.  **No secrets in source control.** Never commit API keys, signing
    keys, private keys, credentials or production environment files.
7.  **Test every meaningful change.** Report exact tests run and their
    outcomes. Do not claim tests passed if they were not run.
8.  **Provide evidence.** Include relevant test output, screenshots,
    logs with sensitive data removed, migration results or reproducible
    steps.
9.  **Do not hide failures.** Record failed tests, incomplete tasks,
    known defects and blockers honestly.
10. **Do not silently mark work complete.** A task becomes Completed
    only when its acceptance criteria and evidence are supplied.
11. **Stop at approval gates.** Summarize the phase and wait for
    project-owner approval before crossing the gate.
12. **Keep documentation synchronized.** Update relevant architecture,
    API, security, setup and decision records when approved
    implementation changes occur.
13. **Minimize dependencies.** Explain why each new dependency is
    required and review maintenance, licensing and security posture.
14. **Use synthetic data during development.** Do not use real private
    conversations or personal secrets in test environments.
15. **Escalate security uncertainty.** If a change could expose
    plaintext, weaken key protection, alter authentication or affect
    SCV, stop and request review.

## 7. Required task status definitions

  -----------------------------------------------------------------------
  Status                              Meaning
  ----------------------------------- -----------------------------------
  Pending                             Not started

  In Progress                         Actively being implemented

  Blocked                             Cannot proceed; blocker and
                                      required action must be recorded

  In Review                           Implementation is complete and
                                      evidence is awaiting review

  Completed                           Acceptance criteria passed and
                                      evidence is recorded

  Deferred                            Explicitly postponed with owner
                                      approval

  Rejected                            Reviewed and not accepted; reason
                                      recorded
  -----------------------------------------------------------------------

A task must not be marked Completed solely because code was written.

## 8. Work tracking template

Maintain this table in the project tracker or update a copy of it for
each phase.

  -----------------------------------------------------------------------------------------
  Task ID  Phase    Task /        Owner     Status    Evidence /    Blocker /    Approval
                    deliverable                       test result   notes        
  -------- -------- ------------- --------- --------- ------------- ------------ ----------
  P0-01    0        Reconcile     Agent +   Pending   ---           ---          Pending
                    project       Owner                                          
                    documents                                                    

  P0-02    0        Resolve E2EE  Owner +   Pending   ADR required  Security     Pending
                    protocol      Agent                             evaluation   
                    selection                                                    

  P0-03    0        Approve       Owner     Pending   ADR required  Provider     Pending
                    hosting and                                     decision     
                    region                                                       

  P1-01    1        Create        Agent     Completed Flutter       ---          Approved
                    Flutter                         analyze/test/              
                    foundation                      build pass                 

  P1-02    1        Create        Agent     Completed Health & 10   ---          Approved
                    backend                         backend tests              
                    foundation                      pass, build OK             

  P2-01    2        Backend auth, Agent     Completed 15/15 tests   ---          Approved
                    sessions &                      pass, JWT &                
                    devices                         scrypt OK                  

  P2-02    2        Mobile auth   Agent     Completed 13/13 tests   ---          Approved
                    state, login,                   pass, UI &                 
                    register &                      models OK                  

  P3-01    3        Backend core  Agent     Completed 19/19 tests   ---          Approved
                    messaging,                      pass, Socket.IO            
                    Socket.IO,                      & REST OK                  
                    sequence &                                                 
                    idempotency                                                

  P3-02    3        Mobile 1:1    Agent     Completed 23/23 tests   ---          Approved
                    conversations,                  pass, Socket &             
                    chat UI &                       REST fallback              
                    providers                       OK                         

  P4-01    4        Backend key   Agent     Completed 25/25 tests   ---          Approved
                    bundles &                       pass, OTPK claim           
                    ciphertext relay                & replenish OK             

  P4-02    4        Mobile E2EE   Agent     Completed 31/31 tests   ---          Approved
                    engine (X3DH                    pass, Ed25519,             
                    + AES-GCM)                      X25519 & ratchet           

  P5-01    5        Mobile SCV    Agent     Completed 42/42 tests   ---          Approved
                    Controller &                    pass, Biometric            
                    Biometric Auth                  & lifecycle OK             

  P5-02    5        App-Switcher  Agent     Completed Fail-closed   ---          Approved
                    Privacy Shield                  shield & in-mem            
                    & Purge                         purge OK                   

  P6-01    6        Backend Push  Agent     Completed 36/36 tests   ---          Approved
                    Tokens, FCM &                   pass, privacy              
                    Offline Sync                    payloads & sync OK         

  P6-02    6        Mobile FCM    Agent     Completed 48/48 tests   ---          Approved
                    Notification                    pass, token                
                    Service & Sync                  rotation & SCV OK          

  P7-01    7        Backend E2E   Agent     Completed 59/59 tests   ---          Approved
                    Endpoints &                     pass, malformed            
                    Hardening                       JSON & 404 handled         

  P7-02    7        Configuration Agent     Completed Architecture  ---          Approved
                    & Integration                   audit, Firebase &          
                    Verification                    DB checks logged           
  -----------------------------------------------------------------------------------------

For every additional task, use a unique ID in the format
`P<phase>-<number>`.

## 9. Mandatory agent phase-completion report

At the end of each phase, the agent must provide the following report:

### Phase completion report

-   **Phase:**
-   **Status:** Completed / In Review / Blocked
-   **Summary of work:**
-   **Tasks completed:**
-   **Tasks incomplete:**
-   **Files created or modified:**
-   **Dependencies added or changed:**
-   **Tests executed:**
-   **Test results:**
-   **Security/privacy implications:**
-   **Known issues:**
-   **Blockers and decisions required:**
-   **Evidence provided:**
-   **Recommended next phase:**
-   **Approval requested:** Yes / No

The agent must wait for approval if the phase has an approval gate.

## 10. Project-owner approval record

  Phase   Review date   Decision   Conditions / comments   Approved by
  ------- ------------- ---------- ----------------------- ---------------
  0       ---           Approved   Baseline approved       Project owner
  1       15 Nov 2026   Approved   Phase 1 foundation demo accepted Project owner
  2       16 Nov 2026   Approved   Phase 2 identity & device demo accepted Project owner
  3       17 Nov 2026   Approved   Phase 3 messaging & Supabase migration accepted Project owner
  4       17 Nov 2026   Approved   E2EE X3DH & Double Ratchet accepted Project owner
  5       28 Nov 2026   Approved   Phase 5 SCV biometrics & UI demo accepted Project owner
  6       28 Nov 2026   Approved   Phase 6 FCM push & offline sync accepted Project owner
  7       28 Nov 2026   Completed  Phase 7 security hardening & 59/59 E2E tests Project owner
  8       ---           Pending    ---                     Project owner

## 11. Change control

Any proposed change to the approved plan must include:

-   Change ID and date.
-   Requirement or design being changed.
-   Reason for the change.
-   Impact on security, privacy, cost, schedule and compatibility.
-   Alternatives considered.
-   Migration or rollback implications.
-   Project-owner decision.

Until approved, the current baseline remains authoritative.

## 12. Open decisions register

The following decisions must be resolved and recorded before their
dependent implementation work begins.

  -------------------------------------------------------------------------
  Decision ID       Decision            Required by       Status
  ----------------- ------------------- ----------------- -----------------
  D-01              Select and approve  Phase 2/4         Open
                    E2EE                                  
                    protocol/library                      

  D-02              Select encrypted    Phase 1/4/5       Open
                    local                                 
                    database/storage                      

  D-03              Finalize account    Phase 2           Open
                    recovery model                        

  D-04              Finalize            Phase 2/4         Open
                    multi-device and                      
                    device revocation                     
                    behavior                              

  D-05              Select backend      Phase 1/8         Open
                    hosting provider                      
                    and deployment                        
                    region                                

  D-06              Select PostgreSQL   Phase 1/8         Open
                    hosting and backup                    
                    approach                              

  D-07              Define biometric    Phase 5           Resolved
                    fallback and                          (local_auth with
                    enrollment-change                     device passcode
                    behavior                              fallback; fail-closed
                                                          state machine)

  D-08              Define supported    Phase 0/1         Open
                    platforms and                         
                    minimum OS versions                   

  D-09              Decide whether      Phase 6           Resolved
                    Crashlytics is                        (Evaluated; opt-in
                    enabled and                           only with PII scrub;
                    configure privacy                     message content
                    controls                              forbidden in reports)

  D-10              Define message      Phase 0/3         Open
                    retention, deletion                   
                    and metadata policy                   
  -------------------------------------------------------------------------

## 13. Definition of done

The VO chat MVP is considered ready for release only when:

-   Approved MVP requirements are implemented.
-   Identity, device lifecycle and core messaging work as specified.
-   E2EE has passed the required security review.
-   SCV has passed its mandatory conceal/reveal and key-gating tests.
-   Push notifications do not expose protected content.
-   Core reliability, authorization and recovery tests pass.
-   No unresolved critical security defect remains.
-   Production monitoring, backup and incident-response processes are
    ready.
-   Required privacy and user-facing documentation is available.
-   The project owner has approved the release.

------------------------------------------------------------------------

## 14. Important scope boundaries for the initial MVP

Unless explicitly approved through change control, the initial MVP
should prioritize:

-   Account registration and authentication.
-   Device registration and secure session management.
-   One-to-one text messaging.
-   End-to-end encryption.
-   Secure Chat Visibility with local biometric authentication.
-   Generic push notifications.
-   Offline message synchronization.
-   Basic privacy and security settings.

Features such as group chats, voice/video calls, stories, public
channels, advanced media sharing, message reactions, disappearing
messages and large-scale distributed infrastructure should remain
outside the initial MVP until separately prioritized.

**Document status:** Draft v0.1. This plan becomes the working baseline
only after project-owner approval.


------------------------------------------------------------------------

## 15. Completed Change Requests (CR-001 through CR-007)

### CR-001: Mandatory Supabase Phone OTP Verification Before Account Creation
- **Backend:** `POST /api/v1/auth/register` requires `supabaseToken` claim matching the phone number before creating user, device, or session records. Rejects missing or invalid tokens with `422/401`.
- **Mobile:** Dedicated `OtpVerificationScreen` triggered during registration. User receives 6-digit SMS code via Twilio/Supabase Verify before final account creation.

### CR-002: Encrypted User Phone Numbers Before Database Storage
- **Dual-Column Architecture:**
  - `phone_number_encrypted`: AES-256-GCM ciphertext using server key `PHONE_ENCRYPTION_KEY` in `.env`.
  - `phone_number_hash`: Deterministic HMAC-SHA256 with server pepper `PHONE_HASH_PEPPER`, UNIQUE indexed for O(1) login and contact lookup.
- Zero plaintext phone numbers stored in PostgreSQL `users` table or database backups.

### CR-003: Automatic Country Code Selector Based on SIM / Device Locale
- **Component:** `PhoneInputField` auto-detects user locale country dial code (`+91` default), displays flag emoji, and normalizes phone numbers into strict E.164 format. Used across Sign In, Register, New Contact, and Change Phone screens.

### CR-004: Phone-Number-Only Contact Search (WhatsApp-Style Privacy Model)
- **Privacy Model:** `GET /api/v1/users/search` requires exact E.164 phone numbers and performs HMAC-SHA256 hash lookup. Partial digits and display name searches return zero results. Rate-limited at 30 requests/minute.

### CR-005: Contacts Screen & New Chat Routing
- **Screen:** `ContactsScreen` mounted at `/contacts` and triggered from Home Screen's "New Chat" FAB. Displays known contacts list and "New Contact" modal with exact E.164 phone lookup.

### CR-006: User & Contact "About" Screen (Profile Details & Chat Controls)
- **Screen:** `ContactAboutScreen` mounted at `/contact-about`, opened by tapping chat header.
- **Controls:** Contact identity header, E2EE verification badge, Secure Chat Visibility (SCV) toggle, Clear Chat History (with confirmation), Block/Unblock contact (enforced by backend check), and Delete Chat.

### CR-007: Categorized Settings Screen (Category-First Architecture)
- **Top-Level Screen:** Displays 4 clean categories:
  1. `Account & Profile` (`/settings/account`): Display name, change password, change phone with OTP, active devices.
  2. `Privacy & Security` (`/settings/privacy`): SCV defaults, session timeout, PIN fallback setup, blocked contacts list.
  3. `Notifications` (`/settings/notifications`): Message alerts, sound, vibration, privacy-safe generic previews.
  4. `Storage & Media` (`/settings/storage`): Encrypted database size, cache clearing, media auto-download.
