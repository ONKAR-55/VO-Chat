import { Request, Response, NextFunction } from 'express';
import { authService } from './auth.service.js';
import {
  RegisterInput,
  LoginInput,
  RefreshInput,
  PhoneCheckInput,
  VerifyOtpInput,
} from './auth.schemas.js';
import { UnauthorizedError } from '../../common/errors/index.js';

export async function handleCheckPhone(req: Request, res: Response, next: NextFunction): Promise<void> {
  try {
    const { phoneNumber } = req.body as PhoneCheckInput;
    const exists = await authService.checkPhoneExists(phoneNumber);
    res.status(200).json({
      success: true,
      data: { exists },
    });
  } catch (err) {
    next(err);
  }
}

export async function handleSendOtp(req: Request, res: Response, next: NextFunction): Promise<void> {
  try {
    const { phoneNumber } = req.body as PhoneCheckInput;
    await authService.sendPhoneOtp(phoneNumber, true);
    res.status(200).json({
      success: true,
      message: 'OTP sent successfully',
    });
  } catch (err) {
    next(err);
  }
}

export async function handleVerifyOtp(req: Request, res: Response, next: NextFunction): Promise<void> {
  try {
    const { phoneNumber, otpCode } = req.body as VerifyOtpInput;
    const verifiedToken = await authService.verifyPhoneOtp(phoneNumber, otpCode);
    res.status(200).json({
      success: true,
      data: { verifiedToken },
    });
  } catch (err) {
    next(err);
  }
}

export async function handleRegister(req: Request, res: Response, next: NextFunction): Promise<void> {
  try {
    const input = req.body as RegisterInput;
    const ip = req.ip || req.socket.remoteAddress;
    const userAgent = req.headers['user-agent'];

    const result = await authService.register(input, ip, userAgent);
    res.status(201).json({
      success: true,
      data: result,
    });
  } catch (err) {
    next(err);
  }
}

export async function handleLogin(req: Request, res: Response, next: NextFunction): Promise<void> {
  try {
    const input = req.body as LoginInput;
    const ip = req.ip || req.socket.remoteAddress;
    const userAgent = req.headers['user-agent'];

    const result = await authService.login(input, ip, userAgent);
    res.status(200).json({
      success: true,
      data: result,
    });
  } catch (err) {
    next(err);
  }
}

export async function handleRefreshToken(req: Request, res: Response, next: NextFunction): Promise<void> {
  try {
    const input = req.body as RefreshInput;
    const result = await authService.refreshToken(input.refreshToken);
    res.status(200).json({
      success: true,
      data: result,
    });
  } catch (err) {
    next(err);
  }
}

export async function handleLogout(req: Request, res: Response, next: NextFunction): Promise<void> {
  try {
    if (!req.user) {
      throw new UnauthorizedError('Authentication required');
    }
    await authService.logout(req.user.sessionId, req.user.deviceId);
    res.status(200).json({
      success: true,
      message: 'Successfully logged out',
    });
  } catch (err) {
    next(err);
  }
}

export async function handleRevokeAll(req: Request, res: Response, next: NextFunction): Promise<void> {
  try {
    if (!req.user) {
      throw new UnauthorizedError('Authentication required');
    }
    await authService.revokeAllUserSessions(req.user.userId);
    res.status(200).json({
      success: true,
      message: 'All active sessions have been revoked',
    });
  } catch (err) {
    next(err);
  }
}
