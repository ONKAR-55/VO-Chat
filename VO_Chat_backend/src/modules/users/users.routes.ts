import { Router } from 'express';
import {
  getProfile,
  updateProfile,
  searchUsers,
  blockUser,
  unblockUser,
  getBlockedUsers,
  changePassword,
  changePhone,
} from './users.controller.js';
import { authenticate } from '../../common/middleware/index.js';
import { authRateLimiter, searchRateLimiter } from '../../common/middleware/rate-limiter.js';
import { validateRequest } from '../../common/validation/index.js';
import {
  updateProfileSchema,
  blockActionSchema,
  changePasswordSchema,
  changePhoneSchema,
} from './users.schemas.js';

export const usersRouter: Router = Router();

usersRouter.use(authenticate);

// Profile
usersRouter.get('/me', getProfile);
usersRouter.patch('/me', validateRequest({ body: updateProfileSchema }), updateProfile);

// CR-004: Contact discovery (Rate-limited, exact phone only)
usersRouter.get('/search', searchRateLimiter, searchUsers);

// CR-006: User blocking & moderation
usersRouter.post('/block', validateRequest({ body: blockActionSchema }), blockUser);
usersRouter.post('/unblock', validateRequest({ body: blockActionSchema }), unblockUser);
usersRouter.get('/blocked', getBlockedUsers);

// CR-007: Categorized Account Settings (rate-limited sensitive operations)
usersRouter.post('/change-password', authRateLimiter, validateRequest({ body: changePasswordSchema }), changePassword);
usersRouter.post('/change-phone', authRateLimiter, validateRequest({ body: changePhoneSchema }), changePhone);
