import { Router } from 'express';
import { healthRouter } from '../modules/health/index.js';
import { authRouter } from '../modules/authentication/index.js';
import { usersRouter } from '../modules/users/index.js';
import { devicesRouter } from '../modules/devices/index.js';
import { keyBundlesRouter } from '../modules/key-bundles/index.js';
import { conversationsRouter } from '../modules/conversations/index.js';
import { messagesRouter } from '../modules/messages/index.js';
import { deliveryRouter } from '../modules/delivery/index.js';
import { notificationsRouter } from '../modules/notifications/index.js';

export const apiV1Router: Router = Router();

// Mount modules under API v1
apiV1Router.use('/', healthRouter);
apiV1Router.use('/auth', authRouter);
apiV1Router.use('/users', usersRouter);
apiV1Router.use('/devices', devicesRouter);
apiV1Router.use('/key-bundles', keyBundlesRouter);
apiV1Router.use('/conversations', conversationsRouter);
apiV1Router.use('/messages', messagesRouter);
apiV1Router.use('/delivery', deliveryRouter);
apiV1Router.use('/notifications', notificationsRouter);
