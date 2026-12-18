/*
 * CipherMind home screen — Precision Cryptanalysis Studio.
 * Features reactive dual-rotor cipher emblem, live client-side IoC/format
 * telemetry, Playground & Deep Async support, and smooth transitions.
 */

import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../core/api_client.dart';
import '../core/constants.dart';
import '../core/theme.dart';
import '../providers/session_provider.dart';
import '../widgets/auth_sheet.dart';
import '../widgets/crypto_animations.dart';
import '../widgets/history_sheet.dart';
import 'analysis_screen.dart';

export '../providers/session_provider.dart' show apiClientProvider;

class HomeScreen extends ConsumerStatefulWidget {
  const HomeScreen({super.key});

  @override
  ConsumerState<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends ConsumerState<HomeScreen>
    with TickerProviderStateMixin {
  final TextEditingController _controller = TextEditingController();
  final FocusNode _inputFocus = FocusNode();

  bool _isSubmitting = false;
  bool _focused = false;
  bool _deepMode = false;
  String? _error;
  String? _activePresetLabel;

  late final AnimationController _shimmerController;
  late final AnimationController _entryController;
  late final Animation<double> _shimmer;
  late final Animation<double> _heroFade;
  late final Animation<Offset> _heroSlide;
  late final Animation<double> _workspaceFade;
  late final Animation<Offset> _workspaceSlide;
  late final Animation<double> _presetsFade;

  @override
  void initState() {
    super.initState();

    _shimmerController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 2000),
    )..repeat();
    _shimmer = Tween<double>(begin: -1.4, end: 2.4).animate(
      CurvedAnimation(parent: _shimmerController, curve: Curves.easeInOut),
    );

    _entryController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 850),
    );
    _heroFade = CurvedAnimation(
      parent: _entryController,
      curve: const Interval(0.0, 0.55, curve: Curves.easeOut),
    );
    _heroSlide = Tween<Offset>(
      begin: const Offset(0, 0.14),
      end: Offset.zero,
    ).animate(
      CurvedAnimation(
        parent: _entryController,
        curve: const Interval(0.0, 0.65, curve: Curves.easeOutCubic),
      ),
    );
    _workspaceFade = CurvedAnimation(
      parent: _entryController,
      curve: const Interval(0.25, 0.80, curve: Curves.easeOut),
    );
    _workspaceSlide = Tween<Offset>(
      begin: const Offset(0, 0.12),
      end: Offset.zero,
    ).animate(
      CurvedAnimation(
        parent: _entryController,
        curve: const Interval(0.25, 0.85, curve: Curves.easeOutCubic),
      ),
    );
    _presetsFade = CurvedAnimation(
      parent: _entryController,
      curve: const Interval(0.50, 1.0, curve: Curves.easeOut),
    );

    _inputFocus.addListener(() {
      if (mounted) setState(() => _focused = _inputFocus.hasFocus);
    });
    _controller.addListener(() {
      if (mounted) {
        if (_error != null) _error = null;
        setState(() {});
      }
    });

    _entryController.forward();
  }

  @override
  void dispose() {
    _shimmerController.dispose();
    _entryController.dispose();
    _controller.dispose();
    _inputFocus.dispose();
    super.dispose();
  }

  RotorState get _rotorState {
    if (_isSubmitting) return RotorState.cracking;
    if (_focused || _controller.text.trim().isNotEmpty) return RotorState.focused;
    return RotorState.idle;
  }

  double get _fieldIntensity {
    if (_isSubmitting) return 1.0;
    if (_focused) return 0.72;
    if (_controller.text.trim().isNotEmpty) return 0.52;
    return 0.30;
  }

  Future<void> _pasteFromClipboard() async {
    final data = await Clipboard.getData(Clipboard.kTextPlain);
    final txt = data?.text;
    if (txt != null && txt.isNotEmpty) {
      setState(() {
        _controller.text = txt;
        _activePresetLabel = null;
        _error = null;
      });
    }
  }

  void _selectPreset(CipherPreset preset) {
    setState(() {
      _controller.text = preset.ciphertext;
      _activePresetLabel = preset.label;
      _error = null;
    });
    _inputFocus.requestFocus();
  }

  Future<void> _submit() async {
    final text = _controller.text.trim();
    if (text.isEmpty) {
      setState(() => _error = 'Enter or select a ciphertext to decode.');
      return;
    }
    if (text.length > AppConstants.maxCiphertextLength) {
      setState(
        () => _error =
            'Input exceeds ${AppConstants.maxCiphertextLength} characters.',
      );
      return;
    }

    final auth = ref.read(authStateProvider);
    final requiresDeep =
        _deepMode || text.length > AppConstants.playgroundMaxLength;

    if (requiresDeep) {
      if (!auth.isAuthenticated) {
        if (text.length > AppConstants.playgroundMaxLength) {
          setState(
            () => _error =
                'Playground supports up to ${AppConstants.playgroundMaxLength} chars. Sign in to run Deep Async jobs up to 50,000 chars.',
          );
          await showAuthSheet(context);
          return;
        }
        await showAuthSheet(context);
        return;
      }

      setState(() {
        _isSubmitting = true;
        _error = null;
      });
      try {
        final api = ref.read(apiClientProvider);
        final job = await api.submitAnalysis(text);
        if (!mounted) return;
        await Navigator.push(
          context,
          _cinematicRoute(AnalysisScreen(jobId: job['id'] as String)),
        );
      } catch (e) {
        if (mounted) {
          setState(() => _error = ApiClient.formatError(e));
        }
      } finally {
        if (mounted) setState(() => _isSubmitting = false);
      }
      return;
    }

    // Playground mode: transition immediately into the Cracking Chamber
    // while executing the API request smoothly.
    _inputFocus.unfocus();
    await Navigator.push(
      context,
      _cinematicRoute(AnalysisScreen(playgroundCiphertext: text)),
    );
  }

  Route<void> _cinematicRoute(Widget page) => PageRouteBuilder<void>(
        pageBuilder: (_, __, ___) => page,
        transitionDuration: const Duration(milliseconds: 420),
        reverseTransitionDuration: const Duration(milliseconds: 300),
        transitionsBuilder: (_, animation, __, child) {
          final curved = CurvedAnimation(
            parent: animation,
            curve: Curves.easeOutCubic,
          );
          return FadeTransition(
            opacity: curved,
            child: ScaleTransition(
              scale: Tween<double>(begin: 0.97, end: 1.0).animate(curved),
              child: child,
            ),
          );
        },
      );

  @override
  Widget build(BuildContext context) {
    final auth = ref.watch(authStateProvider);
    final rawText = _controller.text.trim();
    final telemetry = _LiveCipherTelemetry.compute(rawText);

    return Scaffold(
      backgroundColor: AppTheme.bg,
      body: Stack(
        children: [
          Positioned.fill(
            child: CipherFieldBackground(intensity: _fieldIntensity),
          ),
          SafeArea(
            child: Column(
              children: [
                _TopStudioBar(
                  auth: auth,
                  onHistoryTap: () => showHistorySheet(
                    context,
                    onOpenInline: (raw) => Navigator.push(
                      context,
                      _cinematicRoute(AnalysisScreen(inlineResult: raw)),
                    ),
                    onOpenJob: (id) => Navigator.push(
                      context,
                      _cinematicRoute(AnalysisScreen(jobId: id)),
                    ),
                  ),
                  onAuthTap: () => showAuthSheet(context),
                ),
                Expanded(
                  child: SingleChildScrollView(
                    physics: const BouncingScrollPhysics(),
                    padding: const EdgeInsets.fromLTRB(20, 12, 20, 48),
                    child: Center(
                      child: ConstrainedBox(
                        constraints: const BoxConstraints(
                          maxWidth: AppTheme.maxHomeWidth,
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.center,
                          children: [
                            // Hero emblem & headline
                            SlideTransition(
                              position: _heroSlide,
                              child: FadeTransition(
                                opacity: _heroFade,
                                child: Column(
                                  children: [
                                    CipherRotorEmblem(
                                      state: _rotorState,
                                      size: 94,
                                    ),
                                    const SizedBox(height: 16),
                                    ShaderMask(
                                      shaderCallback: (r) =>
                                          const LinearGradient(
                                        colors: [
                                          AppTheme.purple,
                                          AppTheme.cyanBright,
                                        ],
                                      ).createShader(r),
                                      child: const Text(
                                        'CIPHERMIND',
                                        style: TextStyle(
                                          color: Colors.white,
                                          fontSize: 30,
                                          fontWeight: FontWeight.w900,
                                          letterSpacing: 4.5,
                                        ),
                                      ),
                                    ),
                                    const SizedBox(height: 6),
                                    const Text(
                                      'Autonomous Cryptanalysis & Statistical Reasoning Engine',
                                      textAlign: TextAlign.center,
                                      style: TextStyle(
                                        color: AppTheme.textSecondary,
                                        fontSize: 13,
                                        letterSpacing: 0.2,
                                      ),
                                    ),
                                    const SizedBox(height: 14),
                                    const Wrap(
                                      spacing: 8,
                                      runSpacing: 6,
                                      alignment: WrapAlignment.center,
                                      children: [
                                        _CapabilityPill(
                                          icon: Icons.memory_rounded,
                                          label: '9 Cipher Solvers',
                                          color: AppTheme.purple,
                                        ),
                                        _CapabilityPill(
                                          icon: Icons.code_rounded,
                                          label: '5 Encodings',
                                          color: AppTheme.primaryCyan,
                                        ),
                                        _CapabilityPill(
                                          icon: Icons.account_tree_outlined,
                                          label: 'Multi-Layer DFS',
                                          color: AppTheme.successGreen,
                                        ),
                                      ],
                                    ),
                                  ],
                                ),
                              ),
                            ),

                            const SizedBox(height: 28),

                            // Input terminal + Decode button
                            SlideTransition(
                              position: _workspaceSlide,
                              child: FadeTransition(
                                opacity: _workspaceFade,
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.stretch,
                                  children: [
                                    _InputTerminalCard(
                                      controller: _controller,
                                      focusNode: _inputFocus,
                                      focused: _focused,
                                      telemetry: telemetry,
                                      onPaste: _pasteFromClipboard,
                                      onClear: () => setState(() {
                                        _controller.clear();
                                        _activePresetLabel = null;
                                        _error = null;
                                      }),
                                    ),

                                    if (auth.isAuthenticated) ...[
                                      const SizedBox(height: 10),
                                      _DeepModeToggle(
                                        enabled: _deepMode ||
                                            rawText.length >
                                                AppConstants
                                                    .playgroundMaxLength,
                                        lockedByLength: rawText.length >
                                            AppConstants.playgroundMaxLength,
                                        onChanged: (v) =>
                                            setState(() => _deepMode = v),
                                      ),
                                    ],

                                    if (_error != null) ...[
                                      const SizedBox(height: 12),
                                      Container(
                                        padding: const EdgeInsets.symmetric(
                                          horizontal: 12,
                                          vertical: 10,
                                        ),
                                        decoration: BoxDecoration(
                                          color: AppTheme.errorRed
                                              .withValues(alpha: 0.1),
                                          borderRadius:
                                              BorderRadius.circular(10),
                                          border: Border.all(
                                            color: AppTheme.errorRed
                                                .withValues(alpha: 0.35),
                                          ),
                                        ),
                                        child: Row(
                                          children: [
                                            const Icon(
                                              Icons.error_outline_rounded,
                                              color: AppTheme.errorRed,
                                              size: 16,
                                            ),
                                            const SizedBox(width: 8),
                                            Expanded(
                                              child: Text(
                                                _error!,
                                                style: const TextStyle(
                                                  color: AppTheme.errorRed,
                                                  fontSize: 12.5,
                                                ),
                                              ),
                                            ),
                                          ],
                                        ),
                                      ),
                                    ],

                                    const SizedBox(height: 18),

                                    SizedBox(
                                      height: 54,
                                      child: _isSubmitting
                                          ? const _SubmittingButton()
                                          : _ShimmerDecodeButton(
                                              shimmer: _shimmer,
                                              isDeep: _deepMode ||
                                                  rawText.length >
                                                      AppConstants
                                                          .playgroundMaxLength,
                                              onTap: _submit,
                                            ),
                                    ),
                                  ],
                                ),
                              ),
                            ),

                            const SizedBox(height: 36),

                            // Curated presets
                            FadeTransition(
                              opacity: _presetsFade,
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Row(
                                    children: [
                                      const Text(
                                        'TRY A CIPHER CHALLENGE',
                                        style: TextStyle(
                                          color: AppTheme.textMuted,
                                          fontSize: 10.5,
                                          letterSpacing: 1.5,
                                          fontWeight: FontWeight.w800,
                                        ),
                                      ),
                                      const Spacer(),
                                      Text(
                                        '${AppConstants.examplePresets.length} presets',
                                        style: const TextStyle(
                                          color: AppTheme.textMuted,
                                          fontSize: 11,
                                        ),
                                      ),
                                    ],
                                  ),
                                  const SizedBox(height: 12),
                                  Wrap(
                                    spacing: 10,
                                    runSpacing: 10,
                                    children: AppConstants.examplePresets
                                        .map(
                                          (preset) => _PresetChip(
                                            preset: preset,
                                            selected: _activePresetLabel ==
                                                preset.label,
                                            onTap: () => _selectPreset(preset),
                                          ),
                                        )
                                        .toList(),
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

// ── Top Studio Header Bar ─────────────────────────────────────────────────────

class _TopStudioBar extends StatelessWidget {
  final AuthState auth;
  final VoidCallback onHistoryTap;
  final VoidCallback onAuthTap;

  const _TopStudioBar({
    required this.auth,
    required this.onHistoryTap,
    required this.onAuthTap,
  });

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
      child: Row(
        children: [
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
            decoration: BoxDecoration(
              color: AppTheme.card.withValues(alpha: 0.85),
              borderRadius: BorderRadius.circular(20),
              border: Border.all(color: AppTheme.border),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Container(
                  width: 7,
                  height: 7,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: AppTheme.successGreen,
                    boxShadow: [
                      BoxShadow(
                        color: AppTheme.successGreen.withValues(alpha: 0.7),
                        blurRadius: 6,
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 7),
                const Text(
                  'ENGINE READY',
                  style: TextStyle(
                    color: AppTheme.textSecondary,
                    fontSize: 10,
                    fontWeight: FontWeight.w700,
                    letterSpacing: 1.2,
                  ),
                ),
              ],
            ),
          ),
          const Spacer(),
          IconButton(
            onPressed: onHistoryTap,
            tooltip: 'Analysis History',
            icon: const Icon(
              Icons.history_rounded,
              color: AppTheme.textSecondary,
              size: 20,
            ),
          ),
          const SizedBox(width: 4),
          InkWell(
            onTap: onAuthTap,
            borderRadius: BorderRadius.circular(20),
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
              decoration: BoxDecoration(
                color: auth.isAuthenticated
                    ? AppTheme.primaryCyan.withValues(alpha: 0.12)
                    : AppTheme.card,
                borderRadius: BorderRadius.circular(20),
                border: Border.all(
                  color: auth.isAuthenticated
                      ? AppTheme.primaryCyan.withValues(alpha: 0.4)
                      : AppTheme.borderStrong,
                ),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(
                    auth.isAuthenticated
                        ? Icons.verified_user_outlined
                        : Icons.person_outline_rounded,
                    size: 15,
                    color: auth.isAuthenticated
                        ? AppTheme.primaryCyan
                        : AppTheme.textSecondary,
                  ),
                  const SizedBox(width: 6),
                  Text(
                    auth.isAuthenticated
                        ? (auth.username ?? 'Signed In')
                        : 'Sign In',
                    style: TextStyle(
                      color: auth.isAuthenticated
                          ? AppTheme.primaryCyan
                          : AppTheme.textPrimary,
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _CapabilityPill extends StatelessWidget {
  final IconData icon;
  final String label;
  final Color color;

  const _CapabilityPill({
    required this.icon,
    required this.label,
    required this.color,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.08),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: color.withValues(alpha: 0.25)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 12, color: color),
          const SizedBox(width: 5),
          Text(
            label,
            style: TextStyle(
              color: color,
              fontSize: 11,
              fontWeight: FontWeight.w600,
            ),
          ),
        ],
      ),
    );
  }
}

// ── Live Client-Side Ciphertext Telemetry ─────────────────────────────────────

class _LiveCipherTelemetry {
  final int length;
  final int alphaCount;
  final double? ioc;
  final String? shapeHint;

  const _LiveCipherTelemetry({
    required this.length,
    required this.alphaCount,
    this.ioc,
    this.shapeHint,
  });

  factory _LiveCipherTelemetry.compute(String text) {
    if (text.isEmpty) {
      return const _LiveCipherTelemetry(length: 0, alphaCount: 0);
    }

    final counts = List<int>.filled(26, 0);
    int alpha = 0;
    for (int i = 0; i < text.length; i++) {
      final code = text.codeUnitAt(i);
      if (code >= 65 && code <= 90) {
        counts[code - 65]++;
        alpha++;
      } else if (code >= 97 && code <= 122) {
        counts[code - 97]++;
        alpha++;
      }
    }

    double? ioc;
    if (alpha >= 12) {
      int sum = 0;
      for (final f in counts) {
        sum += f * (f - 1);
      }
      ioc = sum / (alpha * (alpha - 1));
    }

    String? hint;
    if (RegExp(r'^[.\- /|]+$').hasMatch(text)) {
      hint = 'Morse Signal';
    } else if (RegExp(r'^[01\s]+$').hasMatch(text) &&
        text.replaceAll(RegExp(r'\s+'), '').length >= 8) {
      hint = 'Binary Stream';
    } else if (RegExp(r'^(?:0x)?[0-9A-Fa-f\s]+$').hasMatch(text) &&
        text.replaceAll(RegExp(r'\s+'), '').length >= 6) {
      hint = 'Hex Candidates';
    } else if (RegExp(r'^[A-Za-z0-9+/\-_]+={0,2}$').hasMatch(text) &&
        text.length >= 8 &&
        (text.endsWith('=') || text.length % 4 == 0)) {
      hint = 'Base64 Structure';
    }

    return _LiveCipherTelemetry(
      length: text.length,
      alphaCount: alpha,
      ioc: ioc,
      shapeHint: hint,
    );
  }
}

class _InputTerminalCard extends StatelessWidget {
  final TextEditingController controller;
  final FocusNode focusNode;
  final bool focused;
  final _LiveCipherTelemetry telemetry;
  final VoidCallback onPaste;
  final VoidCallback onClear;

  const _InputTerminalCard({
    required this.controller,
    required this.focusNode,
    required this.focused,
    required this.telemetry,
    required this.onPaste,
    required this.onClear,
  });

  @override
  Widget build(BuildContext context) {
    final isPlaygroundLimit =
        telemetry.length <= AppConstants.playgroundMaxLength;
    final accent = focused ? AppTheme.primaryCyan : AppTheme.purple;

    return AnimatedContainer(
      duration: const Duration(milliseconds: 240),
      decoration: BoxDecoration(
        color: AppTheme.card.withValues(alpha: 0.94),
        borderRadius: BorderRadius.circular(18),
        border: Border.all(
          color: focused ? accent.withValues(alpha: 0.7) : AppTheme.border,
          width: focused ? 1.5 : 1.0,
        ),
        boxShadow: [
          if (focused)
            BoxShadow(
              color: AppTheme.primaryCyan.withValues(alpha: 0.14),
              blurRadius: 28,
              spreadRadius: 1,
            )
          else
            BoxShadow(
              color: Colors.black.withValues(alpha: 0.35),
              blurRadius: 20,
              offset: const Offset(0, 8),
            ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Terminal Header Toolbar
          Container(
            padding: const EdgeInsets.fromLTRB(16, 10, 10, 8),
            decoration: const BoxDecoration(
              border: Border(
                bottom: BorderSide(color: AppTheme.border, width: 0.8),
              ),
            ),
            child: Row(
              children: [
                Icon(
                  Icons.terminal_rounded,
                  size: 15,
                  color: focused ? AppTheme.primaryCyan : AppTheme.textMuted,
                ),
                const SizedBox(width: 8),
                Text(
                  'CIPHERTEXT TERMINAL',
                  style: TextStyle(
                    color:
                        focused ? AppTheme.primaryCyan : AppTheme.textSecondary,
                    fontSize: 10.5,
                    fontWeight: FontWeight.w800,
                    letterSpacing: 1.4,
                  ),
                ),
                const Spacer(),
                if (telemetry.shapeHint != null) ...[
                  _MiniTelemetryBadge(
                    label: telemetry.shapeHint!,
                    color: AppTheme.successGreen,
                  ),
                  const SizedBox(width: 6),
                ] else if (telemetry.ioc != null) ...[
                  _MiniTelemetryBadge(
                    label: 'IoC ${telemetry.ioc!.toStringAsFixed(3)}',
                    color: AppTheme.primaryCyan,
                  ),
                  const SizedBox(width: 6),
                ],
                TextButton.icon(
                  onPressed: onPaste,
                  style: TextButton.styleFrom(
                    foregroundColor: AppTheme.textSecondary,
                    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                    minimumSize: Size.zero,
                    tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                  ),
                  icon: const Icon(Icons.content_paste_rounded, size: 14),
                  label: const Text('Paste', style: TextStyle(fontSize: 11.5)),
                ),
                if (telemetry.length > 0)
                  IconButton(
                    onPressed: onClear,
                    tooltip: 'Clear input',
                    icon: const Icon(
                      Icons.close_rounded,
                      size: 16,
                      color: AppTheme.textMuted,
                    ),
                    constraints:
                        const BoxConstraints(minWidth: 28, minHeight: 28),
                    padding: EdgeInsets.zero,
                  ),
              ],
            ),
          ),

          // Input area
          TextField(
            controller: controller,
            focusNode: focusNode,
            maxLines: 7,
            minLines: 5,
            maxLength: AppConstants.maxCiphertextLength,
            style: AppTheme.monoStyle.copyWith(
              color: AppTheme.textPrimary,
              fontSize: 13.5,
              height: 1.65,
            ),
            decoration: InputDecoration(
              filled: false,
              hintText:
                  'Paste any encrypted message — Caesar, Vigenère, Affine, Atbash, Rail Fence, Playfair, Base64, Morse, Hex, Binary, or multi-layer chains…',
              hintStyle: TextStyle(
                color: AppTheme.textMuted.withValues(alpha: 0.65),
                fontSize: 12.5,
                height: 1.6,
              ),
              contentPadding: const EdgeInsets.fromLTRB(16, 14, 16, 8),
              border: InputBorder.none,
              enabledBorder: InputBorder.none,
              focusedBorder: InputBorder.none,
              counterText: '',
            ),
          ),

          // Footer telemetry bar
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
            child: Row(
              children: [
                Text(
                  isPlaygroundLimit
                      ? 'Instant Playground mode'
                      : 'Deep Async mode (up to 50k chars)',
                  style: TextStyle(
                    color: isPlaygroundLimit
                        ? AppTheme.textMuted
                        : AppTheme.purple,
                    fontSize: 11,
                  ),
                ),
                const Spacer(),
                Text(
                  '${telemetry.length} / ${isPlaygroundLimit ? AppConstants.playgroundMaxLength : AppConstants.maxCiphertextLength}',
                  style: AppTheme.monoStyle.copyWith(
                    color: isPlaygroundLimit
                        ? AppTheme.textMuted
                        : AppTheme.purple,
                    fontSize: 11,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _MiniTelemetryBadge extends StatelessWidget {
  final String label;
  final Color color;
  const _MiniTelemetryBadge({required this.label, required this.color});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(6),
        border: Border.all(color: color.withValues(alpha: 0.35)),
      ),
      child: Text(
        label,
        style: AppTheme.monoStyle.copyWith(
          color: color,
          fontSize: 10,
          fontWeight: FontWeight.w700,
        ),
      ),
    );
  }
}

class _DeepModeToggle extends StatelessWidget {
  final bool enabled;
  final bool lockedByLength;
  final ValueChanged<bool> onChanged;

  const _DeepModeToggle({
    required this.enabled,
    required this.lockedByLength,
    required this.onChanged,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
      decoration: BoxDecoration(
        color: AppTheme.cardElevated,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(
          color: enabled
              ? AppTheme.purple.withValues(alpha: 0.45)
              : AppTheme.border,
        ),
      ),
      child: Row(
        children: [
          Icon(
            Icons.psychology_outlined,
            size: 16,
            color: enabled ? AppTheme.purple : AppTheme.textMuted,
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'Deep Async Engine + AI Reasoning',
                  style: TextStyle(
                    color: AppTheme.textPrimary,
                    fontSize: 12.5,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                Text(
                  lockedByLength
                      ? 'Auto-enabled for inputs over 1,000 characters'
                      : 'Runs 50k SA iterations, depth-3 DFS & persists to history',
                  style: const TextStyle(
                    color: AppTheme.textMuted,
                    fontSize: 11,
                  ),
                ),
              ],
            ),
          ),
          Switch.adaptive(
            value: enabled,
            activeTrackColor: AppTheme.purple,
            onChanged: lockedByLength ? null : onChanged,
          ),
        ],
      ),
    );
  }
}

// ── Shimmer Decode Button ─────────────────────────────────────────────────────

class _ShimmerDecodeButton extends StatefulWidget {
  final Animation<double> shimmer;
  final bool isDeep;
  final VoidCallback onTap;

  const _ShimmerDecodeButton({
    required this.shimmer,
    required this.isDeep,
    required this.onTap,
  });

  @override
  State<_ShimmerDecodeButton> createState() => _ShimmerDecodeButtonState();
}

class _ShimmerDecodeButtonState extends State<_ShimmerDecodeButton> {
  bool _pressed = false;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTapDown: (_) => setState(() => _pressed = true),
      onTapUp: (_) {
        setState(() => _pressed = false);
        widget.onTap();
      },
      onTapCancel: () => setState(() => _pressed = false),
      child: AnimatedScale(
        scale: _pressed ? 0.985 : 1.0,
        duration: const Duration(milliseconds: 110),
        child: AnimatedBuilder(
          animation: widget.shimmer,
          builder: (_, __) => Container(
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(14),
              gradient: LinearGradient(
                colors: widget.isDeep
                    ? const [AppTheme.purpleDeep, AppTheme.purple, AppTheme.primaryCyan]
                    : const [AppTheme.purple, Color(0xFF3B82F6), AppTheme.primaryCyan],
                begin: Alignment.centerLeft,
                end: Alignment.centerRight,
              ),
              boxShadow: [
                BoxShadow(
                  color: AppTheme.purple.withValues(alpha: 0.38),
                  blurRadius: 22,
                  offset: const Offset(0, 6),
                ),
              ],
            ),
            child: ClipRRect(
              borderRadius: BorderRadius.circular(14),
              child: Stack(
                children: [
                  Positioned.fill(
                    child: LayoutBuilder(
                      builder: (_, box) => Transform.translate(
                        offset: Offset(widget.shimmer.value * box.maxWidth, 0),
                        child: Container(
                          width: box.maxWidth * 0.45,
                          decoration: BoxDecoration(
                            gradient: LinearGradient(
                              colors: [
                                Colors.white.withValues(alpha: 0.0),
                                Colors.white.withValues(alpha: 0.16),
                                Colors.white.withValues(alpha: 0.0),
                              ],
                              stops: const [0.0, 0.5, 1.0],
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                  Center(
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(
                          widget.isDeep
                              ? Icons.bolt_rounded
                              : Icons.lock_open_rounded,
                          color: Colors.white,
                          size: 19,
                        ),
                        const SizedBox(width: 10),
                        Text(
                          widget.isDeep ? 'LAUNCH DEEP ANALYSIS' : 'DECODE CIPHER',
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 14,
                            fontWeight: FontWeight.w800,
                            letterSpacing: 2.0,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _SubmittingButton extends StatelessWidget {
  const _SubmittingButton();

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(14),
        color: AppTheme.purple.withValues(alpha: 0.25),
        border: Border.all(color: AppTheme.purple.withValues(alpha: 0.5)),
      ),
      child: const Center(
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            SizedBox(
              width: 16,
              height: 16,
              child: CircularProgressIndicator(
                strokeWidth: 2,
                color: AppTheme.cyanBright,
              ),
            ),
            SizedBox(width: 12),
            Text(
              'Dispatching Job…',
              style: TextStyle(
                color: AppTheme.cyanBright,
                fontSize: 14,
                fontWeight: FontWeight.w700,
                letterSpacing: 0.8,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

// ── Curated Preset Chip ───────────────────────────────────────────────────────

class _PresetChip extends StatelessWidget {
  final CipherPreset preset;
  final bool selected;
  final VoidCallback onTap;

  const _PresetChip({
    required this.preset,
    required this.selected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final isMulti = preset.category == 'Multi-Layer';
    final accent = isMulti ? AppTheme.purple : AppTheme.primaryCyan;

    return Material(
      color: selected
          ? accent.withValues(alpha: 0.14)
          : AppTheme.card.withValues(alpha: 0.9),
      borderRadius: BorderRadius.circular(12),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(12),
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 200),
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(12),
            border: Border.all(
              color: selected ? accent : AppTheme.border,
              width: selected ? 1.3 : 1.0,
            ),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                preset.label,
                style: TextStyle(
                  color: selected ? AppTheme.textPrimary : AppTheme.cyanBright,
                  fontSize: 12.5,
                  fontWeight: FontWeight.w600,
                ),
              ),
              const SizedBox(width: 7),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                decoration: BoxDecoration(
                  color: accent.withValues(alpha: 0.14),
                  borderRadius: BorderRadius.circular(5),
                ),
                child: Text(
                  preset.category,
                  style: TextStyle(
                    color: accent,
                    fontSize: 9.5,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
