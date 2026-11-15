import { Router } from 'express';

export const keyBundlesRouter: Router = Router();

keyBundlesRouter.get('/', (_req, res) => {
  res.json({
    module: 'key-bundles',
    status: 'planned_phase_4',
    description: 'Publication and retrieval of public identity and pre-key bundles',
  });
});
