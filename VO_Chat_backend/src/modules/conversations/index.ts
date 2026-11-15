import { Router } from 'express';

export const conversationsRouter: Router = Router();

conversationsRouter.get('/', (_req, res) => {
  res.json({
    module: 'conversations',
    status: 'planned_phase_3',
    description: 'Conversation creation, participant management, and SCV metadata settings',
  });
});
