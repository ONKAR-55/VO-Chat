import { Router } from 'express';

export const usersRouter: Router = Router();

usersRouter.get('/', (_req, res) => {
  res.json({
    module: 'users',
    status: 'planned_phase_2',
    description: 'User profile management and contact discovery',
  });
});
