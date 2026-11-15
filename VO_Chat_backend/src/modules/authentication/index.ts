import { Router } from 'express';

export const authRouter: Router = Router();

authRouter.get('/', (_req, res) => {
  res.json({
    module: 'authentication',
    status: 'planned_phase_2',
    description: 'User registration, login, session issuance and revocation',
  });
});
