# VO chat --- Product Requirements Document (PRD)

**Document status:** Initial draft\
**Product name:** VO chat\
**Platforms:** Android and iOS\
**Primary client technology:** Flutter\
**Backend direction:** Node.js, Express.js, Socket.IO, PostgreSQL\
**Version:** 0.1\
**Last updated:** 12 November 2026

------------------------------------------------------------------------

## 1. Product overview

VO chat is a privacy-first, cross-platform messaging application for
Android and iOS. It is intended to provide reliable everyday messaging
while making user privacy and secure communication central to the
product architecture.

A defining feature is **Secure Chat Visibility (SCV)**. When SCV is
enabled for a conversation, the conversation remains accessible from the
chat list, but its message history and message content are not displayed
until the user successfully authenticates. The preferred authentication
method is the device's biometric capability, such as Face ID or
fingerprint, with a user-configured PIN fallback where supported.

VO chat will use end-to-end encryption (E2EE) so that message contents
are encrypted and decrypted on user devices. The backend should route
and store encrypted payloads without being able to read message
plaintext or obtain users' private messaging keys.

## 2. Product vision

Build a dependable private communication platform in which:

-   Conversation content is accessible only to the intended
    participants.
-   Users have meaningful control over when private conversations are
    visible on their devices.
-   The service collects and retains only the data needed to operate.
-   Security is built into the system design rather than added as a
    cosmetic layer.
-   Android and iOS users can communicate through the same service.

**Product principle:** Private communication should be private by
design, not merely by settings or appearance.

## 3. Goals and success criteria

### 3.1 Product goals

1.  Deliver secure one-to-one messaging between registered users.
2.  Provide a clear, reliable user experience on Android and iOS.
3.  Implement end-to-end encryption using an established, reviewed
    protocol implementation.
4.  Deliver SCV as a per-conversation privacy control.
5.  Protect local message data and sensitive cryptographic keys.
6.  Minimize unnecessary personal data and message metadata.
7.  Establish a maintainable architecture that can support groups,
    media, calls and additional privacy controls later.

### 3.2 Initial success criteria

The initial release will be considered functionally successful when:

-   Two accounts on separate devices can register and exchange messages
    in real time using phone number.
-   Message contents are encrypted on the sender's device and decrypted
    on the recipient's device.
-   The backend cannot decrypt message contents.
-   A conversation with SCV enabled displays no chat history or
    message content before successful authentication.
-   After successful authentication, the authorized conversation history
    becomes visible.
-   Leaving the protected conversation or the app entering the
    background causes its content to be concealed according to the
    configured visibility policy.
-   Notification previews do not reveal protected message content.
-   Core messaging and SCV flows pass functional, device-compatibility
    and security tests.

These are target acceptance outcomes, not claims that the system is
already secure or independently audited.

## 4. Target users

-   People who want private digital communication.
-   Users who share devices or are concerned about someone casually
    viewing an open chat.
-   Users who want biometric protection for conversation visibility
    without hiding the conversation itself.
-   Users who value data minimization and end-to-end encrypted
    messaging.

## 5. Platforms and technology direction

  -----------------------------------------------------------------------
  Area                                Initial direction
  ----------------------------------- -----------------------------------
  Mobile application                  Flutter and Dart

  Supported platforms                 Android and iOS

  Backend runtime                     Node.js

  Backend framework                   Express.js

  Real-time transport                 Socket.IO or an equivalent
                                      WebSocket service

  Primary database                    PostgreSQL

  Local message database              Encrypted local database,
                                      technology to be finalized

  Biometric authentication            Native Android and iOS
                                      authentication APIs through a
                                      maintained Flutter integration

  Key protection                      Android Keystore and Apple Keychain
                                      / Secure Enclave capabilities, as
                                      supported by device and policy

  Push notifications                  Firebase Cloud Messaging for
                                      Android and APNs for iOS

  Media storage                       Object storage containing
                                      client-encrypted attachments

  Deployment                          To be selected after infrastructure
                                      and cost evaluation
  -----------------------------------------------------------------------

## 6. Scope

### 6.1 Initial MVP scope

The first usable release should focus on:

-   Account registration and login.
-   User profile and identifier.
-   Device registration and session management.
-   One-to-one conversations.
-   Real-time text messaging.
-   Message delivery and read status, subject to the metadata-minimization design.
-   End-to-end encryption for one-to-one messages.
-   Secure local message storage.
-   Per-conversation Secure Chat Visibility.
-   Biometric authentication with a secure fallback policy.
-   Protected notification previews.
-   Logout and device/session revocation.
-   Phone number verification using OTP.
-   Contact discovery.

### 6.2 Later releases

The following are planned extensions and are not required for the first
MVP:

-   Group conversations and group key management.
-   Image, video, audio and document sharing.
-   Voice and video calls.
-   Disappearing messages.
-   Encrypted backups and account recovery.
-   Multiple linked devices.
-   Advanced privacy controls such as online-status and read-receipt controls.
-   Additional screenshot and screen-recording mitigations alerts to the user where platform APIs permit.

### 6.3 Out of scope for the initial MVP

-   Public channels, feeds or social networking.
-   Payments or money transfers.
-   Bots and public integrations.
-   Desktop and web clients.
-   Custom cryptographic algorithms or a proprietary encryption
    protocol.
-   Claims of preventing all screenshots, photography, malware access or
    compromised-device attacks.

## 7. Functional requirements

Priority definitions: **P0** = required for MVP; **P1** = important
follow-up; **P2** = future enhancement.

### 7.1 Account and identity

  -----------------------------------------------------------------------
  ID                      Requirement             Priority
  ----------------------- ----------------------- -----------------------
  FR-001                  A user can create an    P0
                          account and             
                          authenticate securely 
                          using their phone 
                          number and OTP.  

  FR-002                  A user can establish a  P0
                          unique public-facing    
                          username or identifier. 

  FR-003                  A user can view and     P1
                          update permitted        
                          profile information.    

  FR-004                  A user can view active  P0
                          devices/sessions and    
                          revoke a device.        
  -----------------------------------------------------------------------

### 7.2 One-to-one messaging

  -----------------------------------------------------------------------
  ID                      Requirement             Priority
  ----------------------- ----------------------- -----------------------
  FR-010                  A user can find another P0
                          user using the phone    
                          number.                 

  FR-011                  A user can start a      P0
                          one-to-one              
                          conversation.           

  FR-012                  Users can send and      P0
                          receive text messages   
                          in real time.           

  FR-013                  The app can show        P1
                          message delivery state  
                          where supported by the  
                          privacy design.         

  FR-014                  Users can view          P0
                          conversation history    
                          stored locally or       
                          securely synchronized.  

  FR-015                  The backend transports  P0
                          encrypted message       
                          payloads and must not   
                          process message         
                          plaintext.              

  FR-016                  The app handles offline P0
                          recipients and message  
                          delivery retries        
                          safely.                 
  -----------------------------------------------------------------------

### 7.3 Secure Chat Visibility (SCV)

**Definition:** SCV is a per-conversation content-visibility control. It
does not hide the conversation from the chat list and is not a
conventional chat lock.

  -----------------------------------------------------------------------
  ID                      Requirement             Priority
  ----------------------- ----------------------- -----------------------
  FR-020                  A user can enable or    P0
                          disable SCV             
                          independently for each  
                          conversation.           

  FR-021                  When SCV is enabled,    P0
                          opening the             
                          conversation must not   
                          display chat history 
                          or message content      
                          before authentication.  

  FR-022                  The conversation shell  P0
                          may remain visible, but 
                          the message area must   
                          appear empty or         
                          otherwise reveal no     
                          message content.        

  FR-023                  Incoming messages can   P0
                          be received and stored  
                          as encrypted data while 
                          the conversation is     
                          concealed.              

  FR-024                  Successful biometric    P0
                          authentication          
                          authorizes access to    
                          the protected           
                          conversation's          
                          message-decryption      
                          capability.             

  FR-025                  A PIN fallback may be   P0
                          provided according to a 
                          secure, explicitly      
                          designed fallback and   
                          recovery policy.        

  FR-026                  Failed, cancelled or    P0
                          unavailable             
                          authentication must     
                          leave message content   
                          concealed.              

  FR-027                  When the user leaves a  P0
                          protected conversation, 
                          its content must be     
                          concealed again.        

  FR-028                  When the app moves to   P0
                          the background or loses 
                          foreground protection,  
                          protected content must  
                          be concealed and        
                          excluded from sensitive 
                          app-switcher snapshots. 

  FR-029                  Notifications for       P0
                          SCV-protected           
                          conversations must not  
                          reveal message text.                

  FR-030                  SCV must protect access P0
                          to decryption keys or   
                          equivalent protected    
                          data, not merely place  
                          a visual overlay over   
                          already accessible      
                          plaintext.              

  FR-031                  SCV must not claim to   P0
                          prevent external        
                          photography, all        
                          operating-system        
                          capture paths, or       
                          access by a fully       
                          compromised device.     

  FR-032                  The user can see        P1
                          whether SCV is enabled  
                          for a conversation      
                          without exposing its    
                          messages.               
  -----------------------------------------------------------------------

**Expected SCV flow**

1.  The user enables SCV in a conversation's settings.
2.  The app records the local protection preference and establishes the
    required protected-key arrangement.
3.  The conversation remains listed and can be opened.
4.  Before authentication, the message area is empty/concealed; no
    history, snippets, attachment previews or message text are rendered.
5.  Incoming encrypted messages may be received with sender name and stored without revealing their content.
6.  The user requests to reveal the conversation.
7.  The operating system's biometric authentication interface is invoked.
8.  On success, the app obtains authorized access to the required key
    material, decrypts the permitted messages and displays the
    conversation.
9.  On leaving the conversation, app backgrounding, timeout or another
    defined lock event, the app conceals content and releases or
    invalidates the in-memory visibility authorization.

The precise duration of an authenticated visibility session, PIN
fallback rules, and behaviour when biometrics are unenrolled or changed
must be decided in the security design.

### 7.4 Local security and privacy

  -----------------------------------------------------------------------
  ID                      Requirement             Priority
  ----------------------- ----------------------- -----------------------
  FR-040                  Sensitive local data    P0
                          must be encrypted at    
                          rest.                   

  FR-041                  Private messaging keys  P0
                          must not be stored in   
                          plaintext in            
                          application preferences 
                          or the backend.         

  FR-042                  Key access must use     P0
                          platform-supported      
                          secure storage and      
                          authentication policies 
                          where available.        

  FR-043                  Sensitive content must  P0
                          be cleared or concealed 
                          from app previews when  
                          backgrounded.           

  FR-044                  Logs and analytics must P0
                          not contain message     
                          plaintext, private      
                          keys, PINs or           
                          authentication secrets. 

  FR-045                  The app must minimize   P0
                          collected data and      
                          document any retained   
                          metadata.               

  FR-046                  Account logout and      P0
                          device revocation must  
                          invalidate applicable   
                          local sessions and      
                          credentials.            
  -----------------------------------------------------------------------

### 7.5 Notifications

  -----------------------------------------------------------------------
  ID                      Requirement             Priority
  ----------------------- ----------------------- -----------------------
  FR-050                  The app can notify a    P0
                          recipient of a new      
                          message.                

  FR-051                  Protected conversations P0
                          use generic             
                          notification content by 
                          default.                

  FR-052                  Push payloads must not  P0
                          contain message         
                          plaintext or private    
                          keys.                   
  -----------------------------------------------------------------------

## 8. Non-functional requirements

### Security

-   Use a recognized end-to-end messaging protocol and a maintained
    implementation.
-   Do not invent cryptographic primitives, key-exchange schemes or a
    new ratchet protocol.
-   Use authenticated encryption and authenticated key establishment as
    provided by the selected protocol.
-   Use TLS for client-server transport.
-   Authenticate and authorize every backend operation.
-   Apply rate limits and abuse controls to authentication and message
    endpoints.
-   Protect against replay, message substitution and unauthorized device
    registration according to the selected protocol.
-   Conduct a threat model and independent security review before making
    strong security claims.

### Privacy

-   Do not collect message contents on the server.
-   Avoid collecting contact lists, location or other
    personal information unless a documented product requirement justifies it.
-   Define retention periods for account data, delivery queues,
    operational logs and metadata.
-   Do not expose protected message content through notifications, logs,
    analytics, crash reports or app previews.

### Reliability and usability

-   Messaging should tolerate temporary network loss and reconnect
    safely.
-   The interface should clearly distinguish sent, delivered and failed
    states.
-   Authentication failures must fail closed: protected content stays
    hidden.
-   The app should provide accessible controls and clear error messages.
-   The app should support current platform versions selected during
    release planning.

### Maintainability

-   Use modular, feature-oriented Flutter and backend architecture.
-   Keep cryptographic operations behind well-defined interfaces.
-   Separate UI state from security and key-management logic.
-   Add automated tests for critical security and messaging flows.
-   Document API contracts, data models and operational procedures.

## 9. High-level data entities

The final schema will be specified in the architecture document.
Expected entities include:

  -----------------------------------------------------------------------
  Entity                              Purpose
  ----------------------------------- -----------------------------------
  User                                Account identifier and minimal
                                      profile data

  Device                              Registered device identity and
                                      public-key information

  Session                             Authenticated application session
                                      and revocation state

  Conversation                        One-to-one conversation metadata
                                      and participant references

  ConversationMember                  Membership and
                                      conversation-specific settings

  MessageEnvelope                     Encrypted message payload, routing
                                      fields and delivery state

  KeyBundle                           Public identity/prekey material
                                      required by the selected protocol

  Attachment                          Encrypted media object reference
                                      and integrity metadata

  PrivacyPreference                   Per-user and per-conversation
                                      privacy settings
  -----------------------------------------------------------------------

Private keys, PINs and plaintext messages must not be stored in
PostgreSQL. Exact fields, retention, indexes and deletion semantics
require a separate data-design review.

## 10. High-level architecture requirements

### Mobile clients

The Flutter client is responsible for:

-   User interface and navigation.
-   Account and device authentication.
-   Local encryption/decryption through the selected protocol
    implementation.
-   Secure key storage and key lifecycle operations.
-   Local encrypted message storage.
-   SCV state and visibility lifecycle.
-   Biometric prompts through native platform capabilities.
-   Push-notification handling without exposing protected content.

### Backend

The backend is responsible for:

-   Account and session services.
-   Device registration and public-key/prekey distribution.
-   Conversation membership and authorization.
-   Real-time routing of encrypted message envelopes.
-   Temporary queuing and delivery acknowledgements.
-   Push-notification dispatch using generic payloads.
-   Abuse prevention, rate limiting and operational monitoring.

The backend must not have access to client private keys or message
plaintext.

### Storage

-   PostgreSQL stores account, device, conversation and necessary
    routing metadata.
-   Local encrypted storage holds received message envelopes and, where
    permitted, protected local state.
-   Object storage holds only client-encrypted attachments.
-   Redis may support ephemeral presence, rate limiting or transient
    delivery coordination; it must not become a plaintext message store.

## 11. Security and threat-model considerations

The security design must explicitly consider:

-   A person gaining temporary physical access to an unlocked phone.
-   Someone opening a protected conversation while the owner is away.
-   A malicious or compromised backend.
-   Network interception or message manipulation.
-   Unauthorized device registration or session theft.
-   Local database extraction from a lost or rooted/jailbroken device.
-   Plaintext leaking through notifications, screenshots, app previews,
    logs or backups.
-   Biometric enrollment changes, device passcode changes and
    lost-device recovery.
-   PIN guessing, brute force and insecure fallback flows.
-   Malicious attachments and abusive users.

**Security boundary:** SCV is designed to prevent casual or unauthorized
on-device viewing and to gate access to protected message decryption. It
cannot guarantee secrecy on a fully compromised device, against an
authorized recipient copying content after reveal, or against someone
photographing the screen externally.

## 12. Testing and acceptance

The project must include:

-   Unit tests for application logic and security-state transitions.
-   Integration tests for authentication, device registration and
    message delivery.
-   Cross-platform tests on Android and iOS.
-   Tests for biometric success, failure, cancellation, lockout and
    unavailability.
-   Tests for PIN fallback and recovery.
-   Tests confirming that SCV-protected history, previews and
    attachments remain concealed before authentication.
-   Tests for app backgrounding, process termination, navigation away
    and session expiry.
-   Tests confirming that push payloads and server logs contain no
    message plaintext.
-   Cryptographic protocol conformance tests based on the chosen
    implementation.
-   Security testing of APIs, authorization, storage and device/session
    handling.

A successful test suite is necessary but does not replace an independent
cryptographic or security audit.

## 13. Risks and dependencies

  -----------------------------------------------------------------------
  Risk / dependency                   Mitigation
  ----------------------------------- -----------------------------------
  Platform differences in biometric   Validate Android and iOS
  and secure-key APIs                 capabilities early using native
                                      platform prototypes.

  Biometric changes or device         Design recovery and re-enrollment
  replacement can affect key access   behaviour before implementation.

  Poor cryptographic library choice   Select a maintained, audited
                                      implementation with platform
                                      support and clear licensing.

  Multi-device support increases      Keep multi-device support out of
  key-management complexity           the first MVP unless required;
                                      design the identity model to
                                      accommodate it later.

  Metadata can reveal communication   Minimize metadata, define retention
  patterns                            and document unavoidable
                                      operational data.

  Background snapshots or cached      Conceal before backgrounding and
  plaintext can leak content          minimize plaintext lifetime in
                                      memory.

  Push services may expose            Send generic notifications with no
  notification data                   message body or secret material.

  Scope expansion delays MVP          Deliver one-to-one encrypted
                                      messaging and SCV before groups,
                                      calls and advanced extras.
  -----------------------------------------------------------------------

## 14. Release strategy

### MVP release

-   Android and iOS clients.
-   Account and device registration.
-   One-to-one E2EE text messaging.
-   Encrypted local storage.
-   Per-conversation SCV.
-   Biometric authentication and defined fallback.
-   Generic protected notifications.
-   Basic device/session management.

### Subsequent releases

-   Encrypted attachments.
-   Group messaging.
-   Multi-device support.
-   Disappearing messages and additional privacy controls.
-   Voice/video calling.
-   Encrypted backup and recovery improvements.

## 15. Open decisions

The following decisions must be resolved before the relevant
implementation begins:

1.  **Registration:** username-only, email-based, phone-based, or a
    combination.
2.  **Account recovery:** what happens when a user loses a device or all
    authentication methods.
3.  **SCV authorization duration:** re-authenticate every time the
    conversation is opened, or allow a short configurable visibility
    session.
4.  **PIN fallback:** whether PIN is always available, only used when
    biometrics are unavailable, or governed by a recovery policy.
5.  **SCV scope:** whether protection is local to each device or
    synchronized as a user preference across devices.
6.  **Message retention:** how long undelivered encrypted messages
    remain on the server.
7.  **Multi-device support:** included in the MVP or deferred.
8.  **Cryptographic protocol:** select the protocol and implementation
    after platform, licensing, maintenance and security review.

These open decisions must be recorded and resolved rather than silently
assumed during development.

## 16. Definition of MVP completion

The MVP is complete when a user on an Android device and a user on an
iOS device can register, establish a secure one-to-one conversation,
exchange end-to-end encrypted text messages, and use SCV so that the
protected conversation displays no message content until the recipient
successfully authenticates. The app must conceal protected content on
the defined lock events, keep notifications generic, and pass the agreed
functional and security test plan.

------------------------------------------------------------------------

**Document ownership:** VO chat project\