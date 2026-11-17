-- VO Chat Phase 4: End-to-End Encryption (E2EE)
-- Migration 004: Public Key Bundles & One-Time Prekeys

CREATE TABLE IF NOT EXISTS device_key_bundles (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    device_id UUID NOT NULL REFERENCES devices(id) ON DELETE CASCADE UNIQUE,
    user_id UUID NOT NULL REFERENCES users(id) ON DELETE CASCADE,
    identity_key TEXT NOT NULL,
    signed_prekey_id INT NOT NULL,
    signed_prekey TEXT NOT NULL,
    signed_prekey_signature TEXT NOT NULL,
    created_at TIMESTAMP WITH TIME ZONE DEFAULT NOW(),
    updated_at TIMESTAMP WITH TIME ZONE DEFAULT NOW()
);

CREATE INDEX IF NOT EXISTS idx_key_bundles_user_id ON device_key_bundles(user_id);
CREATE INDEX IF NOT EXISTS idx_key_bundles_device_id ON device_key_bundles(device_id);

CREATE TABLE IF NOT EXISTS one_time_prekeys (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    device_id UUID NOT NULL REFERENCES devices(id) ON DELETE CASCADE,
    user_id UUID NOT NULL REFERENCES users(id) ON DELETE CASCADE,
    key_id INT NOT NULL,
    public_key TEXT NOT NULL,
    is_consumed BOOLEAN DEFAULT FALSE,
    created_at TIMESTAMP WITH TIME ZONE DEFAULT NOW(),
    consumed_at TIMESTAMP WITH TIME ZONE,
    CONSTRAINT unique_device_onetime_key UNIQUE (device_id, key_id)
);

CREATE INDEX IF NOT EXISTS idx_otpk_device_unconsumed ON one_time_prekeys(device_id, is_consumed) WHERE is_consumed = FALSE;
CREATE INDEX IF NOT EXISTS idx_otpk_user_id ON one_time_prekeys(user_id);
