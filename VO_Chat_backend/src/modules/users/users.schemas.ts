import { z } from 'zod';

export const updateProfileSchema = z.object({
  displayName: z.string().trim().min(1).max(100).optional(),
  username: z.string().trim().min(3).max(50).optional(),
});

export const blockActionSchema = z.object({
  blockedId: z.string().min(1, 'blockedId is required'),
});

export const changePasswordSchema = z.object({
  currentPassword: z.string().min(1, 'currentPassword is required'),
  newPassword: z.string().min(8, 'New password must be at least 8 characters').max(128),
});

export const changePhoneSchema = z.object({
  newPhoneNumber: z.string().min(8, 'Valid E.164 phone number is required').max(20),
  supabaseToken: z.string().min(1, 'supabaseToken is required'),
});
