import { Router } from 'express';

export const deliveryRouter: Router = Router();

deliveryRouter.get('/', (_req, res) => {
  res.json({
    module: 'delivery',
    status: 'planned_phase_3',
    description: 'Message delivery acknowledgements, synchronization and offline retry',
  });
});
