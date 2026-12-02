-- VO Chat Migration 005: Push Tokens and Offline Synchronization

-- Add push_token_updated_at to devices
ALTER TABLE devices ADD COLUMN IF NOT EXISTS push_token_updated_at TIMESTAMP WITH TIME ZONE DEFAULT NOW();

-- Create index on push_token for active lookup and deduplication
CREATE INDEX IF NOT EXISTS idx_devices_push_token ON devices(push_token) WHERE push_token IS NOT NULL;

-- Create index on messages for fast offline sync of unread / undelivered messages
CREATE INDEX IF NOT EXISTS idx_messages_undelivered ON messages(conversation_id, delivery_status) WHERE delivery_status != 'read';
