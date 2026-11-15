import { Router } from 'express';

export const devicesRouter: Router = Router();

devicesRouter.get('/', (_req, res) => {
  res.json({
    module: 'devices',
    status: 'planned_phase_2',
    description: 'Device registration, key association and device revocation',
  });
});
