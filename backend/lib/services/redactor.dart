/// Defense-in-depth redaction before messages are forwarded or persisted.
/// Primary redaction also runs inside n8n Workflow 01.
class PiiRedactor {
  static final _cardNumber = RegExp(r'\b(?:\d[ -]*?){13,19}\b');
  static final _ssnLike = RegExp(r'\b\d{3}-\d{2}-\d{4}\b');
  static final _twelveDigitId = RegExp(r'\b\d{4}\s\d{4}\s\d{4}\b');
  static final _secretKv = RegExp(
    r'(password|otp|pin|cvv)\s*[:=]\s*[\w-]{3,16}',
    caseSensitive: false,
  );

  static String redact(String input) {
    return input
        .replaceAll(_cardNumber, '[REDACTED_CARD_NUMBER]')
        .replaceAll(_ssnLike, '[REDACTED_GOV_ID]')
        .replaceAll(_twelveDigitId, '[REDACTED_ID_NUMBER]')
        .replaceAllMapped(_secretKv, (m) => '${m.group(1)}: [REDACTED]');
  }

  static String defangDomain(String domain) => domain.replaceAll('.', '[.]');

  static bool constantTimeEquals(String a, String b) {
    if (a.length != b.length) return false;
    var diff = 0;
    for (var i = 0; i < a.length; i++) {
      diff |= a.codeUnitAt(i) ^ b.codeUnitAt(i);
    }
    return diff == 0;
  }
}
