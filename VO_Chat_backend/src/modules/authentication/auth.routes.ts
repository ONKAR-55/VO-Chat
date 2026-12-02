import { Router } from 'express';
import {
  handleRegister,
  handleLogin,
  handleRefreshToken,
  handleLogout,
  handleRevokeAll,
} from './auth.controller.js';
import { registerSchema, loginSchema, refreshSchema } from './auth.schemas.js';
import { validateRequest } from '../../common/validation/index.js';
import { authenticate, authRateLimiter } from '../../common/middleware/index.js';

export const authRouter: Router = Router();

// Public auth endpoints protected by rate limiting
authRouter.post('/register', authRateLimiter, validateRequest({ body: registerSchema }), handleRegister);
authRouter.post('/login', authRateLimiter, validateRequest({ body: loginSchema }), handleLogin);
authRouter.post('/refresh', authRateLimiter, validateRequest({ body: refreshSchema }), handleRefreshToken);

// Authenticated session management endpoints
authRouter.post('/logout', authenticate, handleLogout);
authRouter.post('/revoke-all', authenticate, handleRevokeAll);
