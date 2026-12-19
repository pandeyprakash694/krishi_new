class SmtpConfig {
  SmtpConfig._();

  static const String senderName = 'Krishi Kranti';

  // Update these values before using email sending in production.
  // Recommended for Gmail:
  // 1. Use your full Gmail address below.
  // 2. Use a Google App Password, not your normal Gmail password.
  // 3. Keep smtpHost and smtpPort unchanged unless you use another provider.
  static const String senderEmail = 'krishikrantiapp@gmail.com';
  static const String senderPassword = 'kdmp qgqc ccwr xmli';
  static const String smtpHost = 'smtp.gmail.com';
  static const int smtpPort = 587;
  static const bool useSsl = false;

  static String get normalizedSenderEmail => senderEmail.trim();

  static String get normalizedSenderPassword {
    return senderPassword.replaceAll(' ', '').trim();
  }

  static bool get isConfigured {
    return normalizedSenderEmail.isNotEmpty &&
        normalizedSenderPassword.isNotEmpty;
  }
}
