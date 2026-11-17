import { z } from 'zod';

export const publishKeyBundleSchema = z.object({
  identityKey: z.string().min(1, 'Identity key is required'),
  signedPrekeyId: z.number().int().nonnegative(),
  signedPrekey: z.string().min(1, 'Signed prekey is required'),
  signedPrekeySignature: z.string().min(1, 'Signed prekey signature is required'),
  oneTimePrekeys: z.array(
    z.object({
      keyId: z.number().int().nonnegative(),
      publicKey: z.string().min(1),
    })
  ).min(1, 'At least one one-time prekey must be provided'),
});

export type PublishKeyBundleInput = z.infer<typeof publishKeyBundleSchema>;

export const replenishPrekeysSchema = z.object({
  oneTimePrekeys: z.array(
    z.object({
      keyId: z.number().int().nonnegative(),
      publicKey: z.string().min(1),
    })
  ).min(1, 'At least one one-time prekey must be provided'),
});

export type ReplenishPrekeysInput = z.infer<typeof replenishPrekeysSchema>;
