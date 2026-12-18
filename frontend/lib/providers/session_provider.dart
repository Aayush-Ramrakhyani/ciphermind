/*
 * Riverpod providers for CipherMind API, authentication session, and recent analyses.
 */

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../core/api_client.dart';
import '../models/analysis_result.dart';

final apiClientProvider = Provider<ApiClient>((ref) => ApiClient());

class AuthState {
  final bool isAuthenticated;
  final String? email;
  final String? username;
  final String? apiTier;
  final int totalAnalyses;
  final bool isLoading;

  const AuthState({
    this.isAuthenticated = false,
    this.email,
    this.username,
    this.apiTier,
    this.totalAnalyses = 0,
    this.isLoading = false,
  });

  AuthState copyWith({
    bool? isAuthenticated,
    String? email,
    String? username,
    String? apiTier,
    int? totalAnalyses,
    bool? isLoading,
  }) {
    return AuthState(
      isAuthenticated: isAuthenticated ?? this.isAuthenticated,
      email: email ?? this.email,
      username: username ?? this.username,
      apiTier: apiTier ?? this.apiTier,
      totalAnalyses: totalAnalyses ?? this.totalAnalyses,
      isLoading: isLoading ?? this.isLoading,
    );
  }
}

class AuthNotifier extends StateNotifier<AuthState> {
  final ApiClient _api;

  AuthNotifier(this._api) : super(const AuthState()) {
    refreshSession();
  }

  Future<void> refreshSession() async {
    try {
      final loggedIn = await _api.isAuthenticated();
      if (!loggedIn) {
        state = const AuthState(isAuthenticated: false);
        return;
      }
      final savedEmail = await _api.savedEmail();
      state = state.copyWith(isAuthenticated: true, email: savedEmail);
      final profile = await _api.getProfile();
      state = AuthState(
        isAuthenticated: true,
        email: profile['email'] as String? ?? savedEmail,
        username: profile['username'] as String?,
        apiTier: profile['api_tier'] as String?,
        totalAnalyses: (profile['total_analyses'] as num?)?.toInt() ?? 0,
      );
    } catch (_) {
      // Keep graceful offline/unauthenticated state
      final loggedIn = await _api.isAuthenticated();
      if (!loggedIn) {
        state = const AuthState(isAuthenticated: false);
      }
    }
  }

  Future<void> login(String email, String password) async {
    state = state.copyWith(isLoading: true);
    try {
      await _api.login(email, password);
      await refreshSession();
    } finally {
      state = state.copyWith(isLoading: false);
    }
  }

  Future<void> register(String email, String username, String password) async {
    state = state.copyWith(isLoading: true);
    try {
      await _api.register(email, username, password);
      await refreshSession();
    } finally {
      state = state.copyWith(isLoading: false);
    }
  }

  Future<void> logout() async {
    await _api.logout();
    state = const AuthState(isAuthenticated: false);
  }
}

final authStateProvider = StateNotifierProvider<AuthNotifier, AuthState>((ref) {
  return AuthNotifier(ref.read(apiClientProvider));
});

class LocalHistoryEntry {
  final String ciphertext;
  final Map<String, dynamic> rawResult;
  final DateTime timestamp;

  const LocalHistoryEntry({
    required this.ciphertext,
    required this.rawResult,
    required this.timestamp,
  });

  AnalysisResult get parsed => AnalysisResult.fromJson(rawResult);
}

class LocalHistoryNotifier extends StateNotifier<List<LocalHistoryEntry>> {
  LocalHistoryNotifier() : super(const []);

  void add(String ciphertext, Map<String, dynamic> rawResult) {
    final deduped = state.where((e) => e.ciphertext != ciphertext).toList();
    state = [
      LocalHistoryEntry(
        ciphertext: ciphertext,
        rawResult: rawResult,
        timestamp: DateTime.now(),
      ),
      ...deduped,
    ].take(20).toList();
  }

  void clear() => state = const [];
}

final localHistoryProvider =
    StateNotifierProvider<LocalHistoryNotifier, List<LocalHistoryEntry>>(
  (ref) => LocalHistoryNotifier(),
);
