-- VO Chat Migration 006: Encrypted Phone Numbers & Blocked Users
-- Implements CR-002 (At-rest phone encryption with deterministic lookup hash)
-- Implements CR-006 (User blocking & moderation capabilities)

-- 1. Dual-Column Phone Protection
ALTER TABLE users ADD COLUMN IF NOT EXISTS phone_number_encrypted TEXT;
ALTER TABLE users ADD COLUMN IF NOT EXISTS phone_number_hash VARCHAR(64);
ALTER TABLE users ALTER COLUMN phone_number DROP NOT NULL;

CREATE UNIQUE INDEX IF NOT EXISTS idx_users_phone_number_hash ON users(phone_number_hash);

-- 2. Blocked Users Table
CREATE TABLE IF NOT EXISTS blocked_users (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    blocker_id UUID NOT NULL REFERENCES users(id) ON DELETE CASCADE,
    blocked_id UUID NOT NULL REFERENCES users(id) ON DELETE CASCADE,
    created_at TIMESTAMP WITH TIME ZONE DEFAULT NOW(),
    CONSTRAINT uq_blocker_blocked UNIQUE (blocker_id, blocked_id)
);

CREATE INDEX IF NOT EXISTS idx_blocked_users_blocker ON blocked_users(blocker_id);
CREATE INDEX IF NOT EXISTS idx_blocked_users_blocked ON blocked_users(blocked_id);
