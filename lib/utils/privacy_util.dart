class PrivacyUtil {
  /// Masks a name to show first letter and last letter only
  /// e.g. "Kashif Ahmed" → "K****d"
  static String maskName(String fullName) {
    if (fullName.isEmpty) return 'Anonymous';
    final trimmed = fullName.trim();
    if (trimmed.length <= 2) return trimmed[0] + '*';
    final first = trimmed[0];
    final last = trimmed[trimmed.length - 1];
    final stars = '*' * (trimmed.length - 2).clamp(2, 5);
    return '$first$stars$last';
  }

  /// Masks an email - shows first 2 chars of local part
  /// e.g. "kashif@gmail.com" → "ka****@gmail.com"
  static String maskEmail(String email) {
    if (email.isEmpty || !email.contains('@')) return '***';
    final parts = email.split('@');
    final local = parts[0];
    if (local.length <= 2) return '**@${parts[1]}';
    return '${local.substring(0, 2)}****@${parts[1]}';
  }
}
