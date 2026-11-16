import { Router } from 'express';
import { getConversationMessages, sendMessageRest } from './messages.controller.js';
import { authenticate } from '../../common/middleware/index.js';

export const messagesRouter: Router = Router();

messagesRouter.use(authenticate);
messagesRouter.get('/:conversationId', getConversationMessages);
messagesRouter.post('/', sendMessageRest);
