# ADR-006: Secure Chat Visibility (SCV) Enforcement and Lock Lifecycle

- **Status:** Approved
- **Date:** 2026-11-17
- **Author:** VO Chat Engineering Team
- **Deciders:** Project Owner, Security Lead, Mobile Engineering

---

## 1. Context and Problem Statement
Secure Chat Visibility (SCV) is the defining, signature feature of VO Chat. Unlike superficial "chat locks" found in conventional messaging apps that merely present an overlay on top of already-decrypted in-memory plaintext, VO Chat SCV is an architectural security boundary.

When SCV is enabled for a conversation:
1. The conversation remains visible in the conversation list with generic previews.
2. Opening the conversation must not expose plaintext message history, decrypted attachments, or sensitive metadata.
3. Message decryption capabilities must be withheld until local hardware authentication succeeds.
4. The system must fail-closed: any authentication failure, cancellation, timeout, app backgrounding, or device lock must immediately reconceal content and purge decrypted plaintext from memory.

---

## 2. Decision: Fail-Closed State Machine & Biometric Key Gating
We adopt a native biometric and device credential access-control architecture:
1. **Per-Conversation SCV Preference:** Stored locally in encrypted preferences and synchronized with `conversation_members.scv_enabled` on the backend.
2. **Local Authentication:** Integrated via `local_auth` leveraging Android `BiometricPrompt` (`FlutterFragmentActivity`) and iOS `LocalAuthentication` (Face ID / Touch ID) with device credential fallback (PIN / pattern / passcode).
3. **Cryptographic Access Gating:** Decrypted message strings are never retained in persistent storage or unauthenticated state. Decryption from E2EE envelopes only occurs after an authenticated `ScvState.revealed` transition.
4. **App Switcher Obfuscation:** App lifecycle observers in `VoScaffold` overlay an opaque privacy shield when `AppLifecycleState` is `inactive` or `paused`, preventing Android Recents or iOS App Switcher snapshots from capturing sensitive chats.

---

## 3. SCV State Machine & Lock Lifecycle

```
       [User opens chat]
              │
    Is SCV enabled locally?
         /          \
       No            Yes
       │              │
[Normal View]    [CONCEALED] ──(Authentication Failed)──> [CONCEALED]
                      │
              (Biometric Success)
                      │
                  [REVEALED]
                (Decrypts E2EE)
                      │
   ┌──────────────────┴──────────────────┐
   │ Lock Events:                        │
   │ - App paused / backgrounded         │
   │ - Screen exit / back navigation     │
   │ - Manual lock button pressed        │
   │ - Inactivity timeout (60s)          │
   └──────────────────┬──────────────────┘
                      │
                [CONCEALED]
         (Purges Plaintext Memory)
```

---

## 4. Mandatory Security Rules
- **Rule 1 (Fail-Closed):** If biometric sensors are locked out, biometrics enrollment changes, or authentication is cancelled, content remains 100% concealed.
- **Rule 2 (No Plaintext Leakage):** Incoming socket/push messages while concealed are stored in encrypted envelope form only.
- **Rule 3 (Zero Residual Memory):** When leaving a conversation or backgrounding the app, in-memory plaintext strings are released and garbage collected.
- **Rule 4 (App Switcher Privacy):** Opaque privacy shielding prevents OS window preview snapshots.
