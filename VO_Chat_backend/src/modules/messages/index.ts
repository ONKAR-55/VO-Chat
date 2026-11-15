import { Router } from 'express';

export const messagesRouter: Router = Router();

messagesRouter.get('/', (_req, res) => {
  res.json({
    module: 'messages',
    status: 'planned_phase_3',
    description: 'Encrypted message envelope ingestion, validation, and queueing',
  });
});
