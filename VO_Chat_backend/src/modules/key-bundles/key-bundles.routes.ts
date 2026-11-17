import { Router } from 'express';
import { authenticate } from '../../common/middleware/auth.js';
import { validateRequest } from '../../common/validation/validate-request.js';
import {
  publishKeyBundleSchema,
  replenishPrekeysSchema,
} from './key-bundles.schemas.js';
import {
  publishKeyBundle,
  getUserPrekeyBundles,
  replenishOneTimePrekeys,
  getPrekeyCount,
} from './key-bundles.controller.js';

export const keyBundlesRouter: Router = Router();

// Publish or rotate identity & prekey bundle
keyBundlesRouter.post(
  '/',
  authenticate,
  validateRequest({ body: publishKeyBundleSchema }),
  publishKeyBundle
);

// Get count of remaining unconsumed one-time prekeys for the current device
keyBundlesRouter.get(
  '/count',
  authenticate,
  getPrekeyCount
);

// Replenish one-time prekeys
keyBundlesRouter.post(
  '/replenish',
  authenticate,
  validateRequest({ body: replenishPrekeysSchema }),
  replenishOneTimePrekeys
);

// Fetch prekey bundles for a user's devices (claims 1 OTPK per device)
keyBundlesRouter.get(
  '/:userId',
  authenticate,
  getUserPrekeyBundles
);
