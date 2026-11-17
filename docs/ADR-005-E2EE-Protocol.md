# ADR-005: End-to-End Encryption (E2EE) Protocol and Key Management

- **Status:** Approved
- **Date:** 2026-11-17
- **Author:** VO Chat Engineering Team
- **Deciders:** Project Owner, Security Lead, Mobile & Backend Engineering

---

## 1. Context and Problem Statement
VO Chat is a privacy-first messaging application whose defining feature is Secure Chat Visibility (SCV). To guarantee confidentiality against passive and active adversaries (including a compromised server, malicious network operators, or subpoenaed database logs), message contents must never be available in plaintext outside the participating user devices.

The system requires an established, peer-reviewed End-to-End Encryption (E2EE) protocol providing:
- Asynchronous session initiation (messaging offline recipients).
- Forward Secrecy (past messages cannot be decrypted if current keys are compromised).
- Break-in Recovery / Post-Compromise Security (future messages cannot be decrypted once the attacker loses device access).
- Hardware-backed local key protection.
- Complete separation of the server as an opaque ciphertext relay.

---

## 2. Decision: Signal-Family X3DH + Double Ratchet
We adopt the **Signal Protocol specification** using:
1. **Key Agreement:** **Extended Triple Diffie-Hellman (X3DH)** over Curve25519 (`X25519`).
2. **Digital Signatures:** **Ed25519** for Identity Keys and Signed Pre-Key verification.
3. **Key Derivation Function (KDF):** **HKDF-SHA256** for master secret expansion and ratchet chain advancement.
4. **Symmetric Payload Cipher:** **AES-256-GCM** with 96-bit cryptographically secure nonces and 128-bit authentication tags.
5. **Local Secret Storage:** Hardware-backed Keystore on Android (`EncryptedSharedPreferences`) and Keychain on iOS (`kSecAttrAccessibleAfterFirstUnlockThisDeviceOnly`) via `flutter_secure_storage`.

---

## 3. Cryptographic Key Hierarchy

### A. Long-Term Identity Key (`IK`)
- Dual-role key pair: Ed25519 for signing, X25519 for Diffie-Hellman calculations.
- Generated once on device registration and permanently stored in local secure storage.
- Never transmitted to or accessible by the backend server.

### B. Medium-Term Signed Pre-Key (`SPK`)
- X25519 key pair with an assigned integer ID.
- Signed by the device's Ed25519 `IK` to prevent MitM attacks on the prekey directory.
- Published to the backend along with the signature. Rotated periodically.

### C. Ephemeral One-Time Pre-Keys (`OPK`)
- A pool of X25519 key pairs generated in batches (default 25–50 keys).
- Public keys are stored on the server and claimed atomically (`SELECT ... FOR UPDATE SKIP LOCKED`).
- Guarantees forward secrecy even if long-term identity keys were compromised prior to session initiation.
- When the device's unconsumed OPK count drops below 10, the client automatically generates and uploads a replenishment batch.

---

## 4. Session Initiation (X3DH Flow)

When Bob initiates a conversation with Alice:
1. Bob requests Alice's prekey bundle from `GET /api/v1/key-bundles/:aliceUserId`.
2. Server returns Alice's Identity Key (`IK_a`), Signed Pre-Key (`SPK_a`), SPK signature, and one claimed One-Time Prekey (`OPK_a`).
3. Bob verifies `Ed25519Verify(IK_a, SPK_a, SPK_a_sig)`. If invalid, session is aborted immediately.
4. Bob generates an Ephemeral Key Pair (`EK_b`).
5. Bob computes 4 Diffie-Hellman agreements:
   - `DH1 = X25519(IK_b_priv, SPK_a_pub)` (Authenticates Bob to Alice's prekey)
   - `DH2 = X25519(EK_b_priv, IK_a_pub)` (Protects against passive server eavesdropping)
   - `DH3 = X25519(EK_b_priv, SPK_a_pub)` (Protects against forward secrecy compromise)
   - `DH4 = X25519(EK_b_priv, OPK_a_pub)` (Forward secrecy via ephemeral one-time prekey)
6. Shared master secret is derived:
   `SK = HKDF-SHA256(DH1 || DH2 || DH3 || DH4, info: "VO_Chat_X3DH_v1")`
7. Bob encrypts his first message using AES-256-GCM with `SK` and packages it into an `EncryptedEnvelope` including `EK_b_pub` and Alice's `OPK_a_id`.

When Alice receives Bob's first message:
1. Alice retrieves her private `SPK_a` and the private `OPK_a` matching `oneTimeKeyId`.
2. Alice computes the mirror DH agreements:
   `DH1 = X25519(SPK_a_priv, IK_b_pub)`
   `DH2 = X25519(IK_a_priv, EK_b_pub)`
   `DH3 = X25519(SPK_a_priv, EK_b_pub)`
   `DH4 = X25519(OPK_a_priv, EK_b_pub)`
3. Derives the identical `SK` and decrypts Bob's payload.
4. Alice deletes her private `OPK_a` from secure storage (forward secrecy).

---

## 5. Double Ratchet & Message Envelopes
Subsequent messages between Alice and Bob advance the symmetric KDF chain:
- Each message generates a fresh message encryption key.
- Each turn with a new DH exchange advances the root key, achieving post-compromise security.
- Message payload transmitted over Socket.IO or REST is an opaque JSON string:
  ```json
  {
    "version": 1,
    "ephemeralKey": "base64...",
    "ratchetKey": "base64...",
    "oneTimeKeyId": 101,
    "counter": 0,
    "ciphertext": "base64...",
    "nonce": "base64...",
    "mac": "base64..."
  }
  ```

---

## 6. Server Plaintext Boundary
- The backend and PostgreSQL database store `messages.payload` strictly as opaque base64 JSON ciphertext envelopes.
- Backend logs redact payloads (`pino` redact rules).
- The server possesses zero mathematical capability to decrypt messages or verify contents.
