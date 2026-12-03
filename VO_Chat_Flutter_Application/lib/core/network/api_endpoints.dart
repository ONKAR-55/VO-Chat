class ApiEndpoints {
  static const String health = '/health';
  static const String ready = '/ready';

  // Future phase endpoints
  static const String authCheckPhone = '/auth/check-phone';
  static const String authOtpSend = '/auth/otp/send';
  static const String authOtpVerify = '/auth/otp/verify';
  static const String authRegister = '/auth/register';
  static const String authLogin = '/auth/login';
  static const String authRefresh = '/auth/refresh';
  static const String authLogout = '/auth/logout';

  static const String users = '/users';
  static const String devices = '/devices';
  static const String keyBundles = '/key-bundles';
  static const String conversations = '/conversations';
  static const String messages = '/messages';
  static const String delivery = '/delivery';
}
