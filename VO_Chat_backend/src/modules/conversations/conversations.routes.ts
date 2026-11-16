import { Router } from 'express';
import {
  createOrGetConversation,
  listConversations,
  getConversation,
  toggleScvPreference,
} from './conversations.controller.js';
import { authenticate } from '../../common/middleware/index.js';

export const conversationsRouter: Router = Router();

conversationsRouter.use(authenticate);
conversationsRouter.post('/', createOrGetConversation);
conversationsRouter.get('/', listConversations);
conversationsRouter.get('/:id', getConversation);
conversationsRouter.patch('/:id/scv', toggleScvPreference);
