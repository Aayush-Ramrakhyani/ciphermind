import 'dart:async';

import 'package:ciphermind/core/api_client.dart';
import 'package:ciphermind/main.dart';
import 'package:ciphermind/screens/analysis_screen.dart';
import 'package:ciphermind/screens/home_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';

class MockApiClient extends Mock implements ApiClient {}

Map<String, dynamic> _sampleCaesarResponse() => {
      'ciphertext': 'KHOOR ZRUOG -- WKH TXLFN EURZQ IRA',
      'candidates': [
        {
          'cipher_type': 'caesar',
          'plaintext': 'HELLO WORLD -- THE QUICK BROWN FOX',
          'key': 3,
          'confidence': 'likely',
          'language_score': 0.4859,
          'explanation': 'Caesar shift 3: decrypted with ROT-3',
          'metadata': {},
        },
        {
          'cipher_type': 'vigenere',
          'plaintext': 'ISOYK LIINT -- HIS THERE STEKO TRK',
          'key': 'cpaqhojmbnp',
          'confidence': 'none',
          'language_score': 0.19,
          'explanation': 'Vigenere candidate',
          'metadata': {'key_length': 11},
        },
      ],
      'detected_encodings': [],
      'statistical_summary': {
        'length': 34,
        'alpha_count': 26,
        'index_of_coincidence': 0.04,
        'chi_squared': 11.5188,
        'bigram_log_probability': -7.667,
        'letter_frequencies': {
          'r': 0.1538,
          'o': 0.1154,
          'h': 0.0769,
          'k': 0.0769,
        },
        'cipher_type_hint': 'monoalphabetic',
        'repeated_sequences_count': 1,
        'top_repeated_sequences': [
          ['kho', 2],
        ],
      },
      'multilayer_chains': [
        {
          'steps': [
            {
              'transform': 'caesar',
              'key': 13,
              'output_preview': 'XUBBE MEHBT',
              'score': 0.0038,
            },
            {
              'transform': 'caesar',
              'key': 16,
              'output_preview': 'HELLO WORLD -- THE QUICK BROWN FOX',
              'score': 0.4859,
            },
          ],
          'final_score': 0.4859,
          'confidence': 'likely',
          'plaintext': 'HELLO WORLD -- THE QUICK BROWN FOX',
        },
      ],
      'ai_explanation':
          'IoC and frequency analysis match a single-alphabet Caesar shift of 3.',
      'processing_time_ms': 142,
    };

Map<String, dynamic> _sampleMultilayerBreakthroughResponse() => {
      'ciphertext': 'S0hPT1IgWlJVT0cgV0tIIFRYTEZOIEVVUlpRIElSQQ==',
      'candidates': [
        {
          'cipher_type': 'playfair',
          'plaintext': 'iewronatohywobxnnqytruaisheevtreshrodd',
          'key': 'YRLXTCPAZWGSOINKMDQFBEVHU',
          'confidence': 'none',
          'language_score': 0.0485,
          'explanation': 'Playfair fallback',
          'metadata': {},
        },
      ],
      'detected_encodings': ['base64'],
      'statistical_summary': {
        'length': 44,
        'alpha_count': 36,
        'index_of_coincidence': 0.041,
        'chi_squared': 12.1,
        'bigram_log_probability': -7.5,
        'letter_frequencies': {'i': 0.12, 'r': 0.11},
        'cipher_type_hint': 'random_or_transposition',
        'repeated_sequences_count': 0,
        'top_repeated_sequences': [],
      },
      'multilayer_chains': [
        {
          'steps': [
            {
              'transform': 'base64',
              'key': 'base64',
              'output_preview': 'KHOOR ZRUOG WKH TXLFN EURZQ IRA',
              'score': 0.0,
            },
            {
              'transform': 'caesar',
              'key': 3,
              'output_preview': 'HELLO WORLD THE QUICK BROWN FOX',
              'score': 0.5599,
            },
          ],
          'final_score': 0.5599,
          'confidence': 'likely',
          'plaintext': 'HELLO WORLD THE QUICK BROWN FOX',
        },
      ],
      'ai_explanation': null,
      'processing_time_ms': 380,
    };

void main() {
  late MockApiClient mockApi;

  setUp(() {
    mockApi = MockApiClient();
    when(() => mockApi.isAuthenticated()).thenAnswer((_) async => false);
    when(() => mockApi.savedEmail()).thenAnswer((_) async => null);
  });

  group('HomeScreen UI & interactions', () {
    testWidgets('CipherMindApp renders HomeScreen cleanly', (tester) async {
      await tester.pumpWidget(
        ProviderScope(
          overrides: [apiClientProvider.overrideWithValue(mockApi)],
          child: const CipherMindApp(),
        ),
      );
      await tester.pump(const Duration(milliseconds: 950));
      expect(find.text('CIPHERMIND'), findsOneWidget);
    });
    testWidgets('renders hero, input terminal, presets, and validates empty input',
        (tester) async {
      await tester.pumpWidget(
        ProviderScope(
          overrides: [apiClientProvider.overrideWithValue(mockApi)],
          child: const MaterialApp(home: HomeScreen()),
        ),
      );
      await tester.pump(const Duration(milliseconds: 950));

      expect(find.text('CIPHERMIND'), findsOneWidget);
      expect(find.text('DECODE CIPHER'), findsOneWidget);
      expect(find.text('Caesar ROT-3'), findsOneWidget);
      expect(find.text('Base64 → Caesar'), findsOneWidget);

      // Tapping DECODE with empty input shows validation banner
      await tester.tap(find.text('DECODE CIPHER'));
      await tester.pump();
      expect(find.text('Enter or select a ciphertext to decode.'), findsOneWidget);
    });

    testWidgets('tapping a preset populates ciphertext and live telemetry',
        (tester) async {
      await tester.pumpWidget(
        ProviderScope(
          overrides: [apiClientProvider.overrideWithValue(mockApi)],
          child: const MaterialApp(home: HomeScreen()),
        ),
      );
      await tester.pump(const Duration(milliseconds: 950));

      await tester.ensureVisible(find.text('Base64 → Caesar'));
      await tester.pump();
      await tester.tap(find.text('Base64 → Caesar'));
      await tester.pump();

      expect(find.text('Base64 Structure'), findsOneWidget);
      expect(
        find.text('S0hPT1IgWlJVT0cgV0tIIFRYTEZOIEVVUlpRIElSQQ=='),
        findsOneWidget,
      );
    });

    testWidgets('opens Auth and History sheets smoothly', (tester) async {
      await tester.pumpWidget(
        ProviderScope(
          overrides: [apiClientProvider.overrideWithValue(mockApi)],
          child: const MaterialApp(home: HomeScreen()),
        ),
      );
      await tester.pump(const Duration(milliseconds: 950));

      await tester.tap(find.text('Sign In'));
      await tester.pump(const Duration(milliseconds: 350));
      await tester.pump(const Duration(milliseconds: 250));
      expect(find.text('Sign In to CipherMind'), findsOneWidget);

      await tester.tap(find.byIcon(Icons.close));
      await tester.pump(const Duration(milliseconds: 350));
      await tester.pump(const Duration(milliseconds: 250));

      await tester.tap(find.byIcon(Icons.history_rounded));
      await tester.pump(const Duration(milliseconds: 350));
      await tester.pump(const Duration(milliseconds: 250));
      expect(find.text('Analysis History'), findsOneWidget);
    });
  });

  group('AnalysisScreen animations & telemetry', () {
    testWidgets(
        'plays scramble reveal, statistical chart, AI card, and candidate accordion',
        (tester) async {
      await tester.pumpWidget(
        ProviderScope(
          overrides: [apiClientProvider.overrideWithValue(mockApi)],
          child: MaterialApp(
            home: AnalysisScreen(inlineResult: _sampleCaesarResponse()),
          ),
        ),
      );

      // Advance past initial cipher + scan + scramble + telemetry sequence
      await tester.pump(const Duration(milliseconds: 100));
      await tester.pump(const Duration(milliseconds: 300));
      await tester.pump(const Duration(milliseconds: 500));
      await tester.pump(const Duration(milliseconds: 1800));
      await tester.pump(const Duration(milliseconds: 1000));

      expect(find.text('INTERCEPTED CIPHERTEXT'), findsOneWidget);
      expect(find.text('DECRYPTED'), findsOneWidget);
      expect(find.text('HELLO WORLD -- THE QUICK BROWN FOX'), findsWidgets);
      expect(find.text('STATISTICAL TELEMETRY'), findsOneWidget);
      expect(find.text('LETTER FREQUENCY PROFILE'), findsOneWidget);
      expect(find.text('AI MATHEMATICAL REASONING'), findsOneWidget);
      expect(find.text('Alternative Candidates'), findsOneWidget);

      // Expand alternative candidates
      await tester.ensureVisible(find.text('Alternative Candidates'));
      await tester.tap(find.text('Alternative Candidates'));
      await tester.pump(const Duration(milliseconds: 350));
      expect(find.text('Polyalphabetic (Vigenère)'), findsOneWidget);

      // Replay animation safely via AppBar button
      await tester.tap(find.byTooltip('Replay decryption animation'));
      await tester.pump(const Duration(milliseconds: 400));
    });

    testWidgets('promotes multi-layer chain breakthrough over weak single candidate',
        (tester) async {
      await tester.pumpWidget(
        ProviderScope(
          overrides: [apiClientProvider.overrideWithValue(mockApi)],
          child: MaterialApp(
            home: AnalysisScreen(
              inlineResult: _sampleMultilayerBreakthroughResponse(),
            ),
          ),
        ),
      );

      await tester.pump(const Duration(milliseconds: 2800));

      expect(find.text('MULTI-LAYER BREAKTHROUGH'), findsOneWidget);
      expect(find.text('MULTI-LAYER SOLUTION'), findsOneWidget);
      expect(find.text('HELLO WORLD THE QUICK BROWN FOX'), findsWidgets);
      expect(find.text('MULTI-LAYER DECRYPTION CHAINS'), findsOneWidget);
    });

    testWidgets(
        'runs playground chamber, handles error retry, and disposes safely mid-flight',
        (tester) async {
      final firstCompleter = Completer<Map<String, dynamic>>();
      int attempts = 0;
      when(() => mockApi.playground('KHOOR ZRUOG')).thenAnswer((_) {
        attempts++;
        if (attempts == 1) {
          return firstCompleter.future;
        }
        return Future.value(_sampleCaesarResponse());
      });

      await tester.pumpWidget(
        ProviderScope(
          overrides: [apiClientProvider.overrideWithValue(mockApi)],
          child: const MaterialApp(
            home: AnalysisScreen(playgroundCiphertext: 'KHOOR ZRUOG'),
          ),
        ),
      );

      // Shows Cracking Chamber while API call is in flight
      await tester.pump(const Duration(milliseconds: 120));
      expect(find.text('Cracking Ciphertext…'), findsOneWidget);

      // First attempt fails -> shows error & Retry
      firstCompleter.completeError(Exception('Temporary outage'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 100));
      expect(find.text('Decryption Interrupted'), findsOneWidget);
      expect(find.text('Retry'), findsOneWidget);

      // Retry succeeds
      await tester.tap(find.text('Retry'));
      await tester.pump(const Duration(milliseconds: 750));
      await tester.pump(const Duration(milliseconds: 300));

      // Pop/replace screen mid-animation to verify mounted guards prevent dispose assertions
      await tester.pumpWidget(const MaterialApp(home: SizedBox.shrink()));
      await tester.pump(const Duration(seconds: 2));
    });
  });
}
