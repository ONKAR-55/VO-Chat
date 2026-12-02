import { Request, Response, NextFunction } from 'express';
import { AppError } from '../errors/index.js';
import { logger } from '../logging/index.js';
import { env } from '../../config/index.js';

interface ErrorResponse {
  success: false;
  error: {
    code: string;
    message: string;
    details?: unknown;
    stack?: string;
  };
}

export function errorHandler(
  err: Error,
  _req: Request,
  res: Response,
  _next: NextFunction
): void {
  const isAppError = err instanceof AppError;
  const httpStatus = (err as { statusCode?: number; status?: number }).statusCode || (err as { statusCode?: number; status?: number }).status;
  const statusCode = isAppError
    ? err.statusCode
    : typeof httpStatus === 'number' && httpStatus >= 400 && httpStatus < 600
      ? httpStatus
      : 500;
  const message = isAppError
    ? err.message
    : statusCode < 500
      ? err.message
      : 'Internal server error';
  const errorCode = isAppError
    ? err.constructor.name
    : statusCode === 400 && err.name === 'SyntaxError'
      ? 'BadRequestError'
      : 'InternalServerError';

  if (statusCode >= 500) {
    logger.error({ err }, `Server Error: ${err.message}`);
  } else {
    logger.warn({ err }, `Client Error: ${err.message}`);
  }

  const response: ErrorResponse = {
    success: false,
    error: {
      code: errorCode,
      message,
      ...(isAppError && err.details ? { details: err.details } : {}),
      ...(env.NODE_ENV === 'development' ? { stack: err.stack } : {}),
    },
  };

  res.status(statusCode).json(response);
}
