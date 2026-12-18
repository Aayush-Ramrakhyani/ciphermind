/*
 * CipherMind app-wide constants and curated cipher presets.
 */

class CipherPreset {
  final String label;
  final String category;
  final String hint;
  final String ciphertext;

  const CipherPreset({
    required this.label,
    required this.category,
    required this.hint,
    required this.ciphertext,
  });
}

class AppConstants {
  static const String appName = 'CipherMind';
  static const String appVersion = '1.0.0';

  // API
  static const String baseUrl = String.fromEnvironment(
    'API_BASE_URL',
    defaultValue: 'http://localhost:8000/api/v1',
  );
  static const Duration connectTimeout = Duration(seconds: 10);
  static const Duration receiveTimeout = Duration(seconds: 30);

  // Limits
  static const int maxCiphertextLength = 50000;
  static const int playgroundMaxLength = 1000;
  static const int pollIntervalMs = 2000;
  static const int maxPollAttempts = 60; // 2 min max

  // Storage keys
  static const String accessTokenKey = 'access_token';
  static const String refreshTokenKey = 'refresh_token';
  static const String userEmailKey = 'user_email';

  // Curated interactive examples covering classical ciphers, encodings, and multi-layer DFS
  static const List<CipherPreset> examplePresets = [
    CipherPreset(
      label: 'Caesar ROT-3',
      category: 'Monoalphabetic',
      hint: 'Classic shift by 3',
      ciphertext: 'KHOOR ZRUOG — WKH TXLFN EURZQ IRA',
    ),
    CipherPreset(
      label: 'Base64 → Caesar',
      category: 'Multi-Layer',
      hint: '2-layer chained encoding + shift',
      ciphertext: 'S0hPT1IgWlJVT0cgV0tIIFRYTEZOIEVVUlpRIElSQQ==',
    ),
    CipherPreset(
      label: 'Vigenère',
      category: 'Polyalphabetic',
      hint: 'Keyword-based periodic shift',
      ciphertext:
          'Vpt xyzes qysnp nde nloxh vzvt bwl prbg svk ttgeasxtieoc zu bwl wtkmcji fh atjvvv egpxzpo dupp vpdzi nkbw alv mmn jee tmpk xyg pxkhvp utzwrim',
    ),
    CipherPreset(
      label: 'Atbash',
      category: 'Mirror',
      hint: 'A↔Z symmetric reversal',
      ciphertext: 'Svool dliow gsv jfrxp yildm ulc qfnkh levi gsv ozab wlt',
    ),
    CipherPreset(
      label: 'Base64',
      category: 'Encoding',
      hint: 'Standard RFC 4648 text',
      ciphertext: 'SGVsbG8sIFdvcmxkIQ==',
    ),
    CipherPreset(
      label: 'Morse',
      category: 'Encoding',
      hint: 'Dots and dashes',
      ciphertext: '.... . .-.. .-.. --- / .-- --- .-. .-.. -..',
    ),
    CipherPreset(
      label: 'Hex',
      category: 'Encoding',
      hint: 'UTF-8 hex bytes',
      ciphertext: '48656c6c6f2c20576f726c6421',
    ),
    CipherPreset(
      label: 'Binary',
      category: 'Encoding',
      hint: '8-bit ASCII octets',
      ciphertext:
          '01001000 01100101 01101100 01101100 01101111 00100000 01010111 01101111 01110010 01101100 01100100',
    ),
  ];
}
