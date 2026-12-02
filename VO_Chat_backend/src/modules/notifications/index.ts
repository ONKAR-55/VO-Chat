import { Router } from 'express';
import { notificationService } from './notification.service.js';

export const notificationsRouter: Router = Router();

notificationsRouter.get('/status', (_req, res) => {
  res.json({
    module: 'notifications',
    status: 'active',
    provider: notificationService.getProvider().name,
    description: 'Privacy-preserving push notification service',
  });
});

export * from './notification.types.js';
export * from './mock-push.provider.js';
export * from './fcm-push.provider.js';
export * from './notification.service.js';
