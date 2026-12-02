import { Router } from 'express';
import { getConversationMessages, sendMessageRest, syncMessages } from './messages.controller.js';
import { authenticate } from '../../common/middleware/index.js';

export const messagesRouter: Router = Router();

messagesRouter.use(authenticate);
messagesRouter.get('/:conversationId/sync', syncMessages);
messagesRouter.get('/:conversationId', getConversationMessages);
messagesRouter.post('/', sendMessageRest);
