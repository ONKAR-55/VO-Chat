import { Router } from 'express';
import { getProfile, updateProfile } from './users.controller.js';
import { authenticate } from '../../common/middleware/index.js';

export const usersRouter: Router = Router();

usersRouter.use(authenticate);
usersRouter.get('/me', getProfile);
usersRouter.patch('/me', updateProfile);
