import { Router } from 'express';
import { listUserDevices, revokeDevice, updatePushToken, removePushToken } from './devices.controller.js';
import { authenticate } from '../../common/middleware/index.js';

export const devicesRouter: Router = Router();

devicesRouter.use(authenticate);
devicesRouter.get('/', listUserDevices);
devicesRouter.delete('/:deviceId', revokeDevice);
devicesRouter.put('/:deviceId/push-token', updatePushToken);
devicesRouter.delete('/:deviceId/push-token', removePushToken);
