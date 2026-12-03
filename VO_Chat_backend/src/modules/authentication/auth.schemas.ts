import { z } from 'zod';

export const deviceSchema = z.object({
  identifier: z.string().min(1, 'Device identifier is required'),
  name: z.string().min(1, 'Device name is required'),
  platform: z.enum(['android', 'ios', 'web', 'other']).default('android'),
  pushToken: z.string().optional(),
});

export const registerSchema = z.object({
  phoneNumber: z
    .string()
    .min(8, 'Phone number too short')
    .max(20, 'Phone number too long')
    .regex(/^\+?[0-9\s\-()]+$/, 'Invalid phone number format'),
  password: z.string().min(8, 'Password must be at least 8 characters'),
  displayName: z.string().min(1).max(64).optional(),
  supabaseToken: z.string().min(1, 'Supabase verification token is required'),
  device: deviceSchema,
});

export const loginSchema = z.object({
  phoneNumber: z.string().min(1, 'Phone number is required'),
  password: z.string().min(1, 'Password is required'),
  device: deviceSchema,
});

export const refreshSchema = z.object({
  refreshToken: z.string().min(1, 'Refresh token is required'),
});

export const phoneCheckSchema = z.object({
  phoneNumber: z
    .string()
    .min(8, 'Phone number too short')
    .max(20, 'Phone number too long')
    .regex(/^\+?[0-9\s\-()]+$/, 'Invalid phone number format'),
});

export const verifyOtpSchema = z.object({
  phoneNumber: z
    .string()
    .min(8, 'Phone number too short')
    .max(20, 'Phone number too long')
    .regex(/^\+?[0-9\s\-()]+$/, 'Invalid phone number format'),
  otpCode: z.string().regex(/^[0-9]{6}$/, 'OTP code must be 6 digits'),
});

export type RegisterInput = z.infer<typeof registerSchema>;
export type LoginInput = z.infer<typeof loginSchema>;
export type RefreshInput = z.infer<typeof refreshSchema>;
export type PhoneCheckInput = z.infer<typeof phoneCheckSchema>;
export type VerifyOtpInput = z.infer<typeof verifyOtpSchema>;
