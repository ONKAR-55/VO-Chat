import { Router } from 'express';

export const notificationsRouter: Router = Router();

notificationsRouter.get('/', (_req, res) => {
  res.json({
    module: 'notifications',
    status: 'planned_phase_6',
    description: 'Dispatch generic push notifications via FCM and APNs',
  });
});
