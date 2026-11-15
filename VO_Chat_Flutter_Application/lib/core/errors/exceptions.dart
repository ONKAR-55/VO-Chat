class AppException implements Exception {
  final String message;
  final int? statusCode;
  final dynamic details;

  const AppException(this.message, {this.statusCode, this.details});

  @override
  String toString() => 'AppException: $message (statusCode: $statusCode)';
}

class ServerException extends AppException {
  const ServerException(super.message, {super.statusCode, super.details});
}

class NetworkException extends AppException {
  const NetworkException(super.message);
}

class UnauthorizedException extends AppException {
  const UnauthorizedException(super.message, {super.statusCode = 401});
}

class SecurityException extends AppException {
  const SecurityException(super.message);
}

class CacheException extends AppException {
  const CacheException(super.message);
}
