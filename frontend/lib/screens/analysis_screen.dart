/*
 * CipherMind analysis result screen — Precision Cryptanalysis Theater.
 * Choreographed animation sequence:
 *   1. Cracking Chamber (live rotor + solver pipeline during API/polling)
 *   2. Encrypted Card entrance + full-bounds Spectral Scan Sweep
 *   3. Scramble-to-Plaintext lock-in wave + animated score arc
 *   4. Staggered telemetry cascade (Multi-layer chain, IoC/Frequency chart, AI, Candidates)
 */

import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../core/api_client.dart';
import '../core/constants.dart';
import '../core/theme.dart';
import '../models/analysis_result.dart';
import '../providers/session_provider.dart';
import '../widgets/crypto_animations.dart';
import '../widgets/statistical_telemetry.dart';

class AnalysisScreen extends ConsumerStatefulWidget {
  final String? jobId;
  final Map<String, dynamic>? inlineResult;
  final String? playgroundCiphertext;

  const AnalysisScreen({
    super.key,
    this.jobId,
    this.inlineResult,
    this.playgroundCiphertext,
  }) : assert(
          jobId != null ||
              inlineResult != null ||
              playgroundCiphertext != null,
        );

  @override
  ConsumerState<AnalysisScreen> createState() => _AnalysisScreenState();
}

class _AnalysisScreenState extends ConsumerState<AnalysisScreen>
    with TickerProviderStateMixin {
  AnalysisResult? _result;
  bool _loading = true;
  String? _error;
  int _pollCount = 0;
  Timer? _timer;
  bool _showOthers = false;

  late final AnimationController _cipherCtrl;
  late final AnimationController _scanCtrl;
  late final AnimationController _decodeCtrl;
  late final AnimationController _scrambleCtrl;
  late final AnimationController _telemetryCtrl;
  late final AnimationController _pulseCtrl;

  late final Animation<double> _cipherFade;
  late final Animation<double> _scanProgress;
  late final Animation<Offset> _decodeSlide;
  late final Animation<double> _decodeFade;
  late final Animation<double> _scrambleProgress;
  late final Animation<double> _telemetryProgress;
  late final Animation<double> _glowPulse;

  @override
  void initState() {
    super.initState();
    _setupAnimations();

    if (widget.inlineResult != null) {
      _result = AnalysisResult.fromJson(widget.inlineResult!);
      _loading = false;
      _playSequence();
    } else if (widget.playgroundCiphertext != null) {
      _runPlayground();
    } else {
      _fetchJob();
    }
  }

  void _setupAnimations() {
    _cipherCtrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 420),
    );
    _cipherFade = CurvedAnimation(parent: _cipherCtrl, curve: Curves.easeOut);

    _scanCtrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 780),
    );
    _scanProgress = CurvedAnimation(parent: _scanCtrl, curve: Curves.easeInOutCubic);

    _decodeCtrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 480),
    );
    _decodeSlide = Tween<Offset>(
      begin: const Offset(0, 0.14),
      end: Offset.zero,
    ).animate(
      CurvedAnimation(parent: _decodeCtrl, curve: Curves.easeOutCubic),
    );
    _decodeFade = CurvedAnimation(parent: _decodeCtrl, curve: Curves.easeOut);

    _scrambleCtrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1200),
    );
    _scrambleProgress = CurvedAnimation(
      parent: _scrambleCtrl,
      curve: Curves.easeOutCubic,
    );

    _telemetryCtrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 850),
    );
    _telemetryProgress = CurvedAnimation(
      parent: _telemetryCtrl,
      curve: Curves.easeOutCubic,
    );

    _pulseCtrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 2200),
    )..repeat(reverse: true);
    _glowPulse = Tween<double>(begin: 10.0, end: 26.0).animate(
      CurvedAnimation(parent: _pulseCtrl, curve: Curves.easeInOut),
    );
  }

  Future<void> _runPlayground() async {
    setState(() {
      _loading = true;
      _error = null;
    });

    final stopwatch = Stopwatch()..start();
    try {
      final api = ref.read(apiClientProvider);
      final data = await api.playground(widget.playgroundCiphertext!);
      // Ensure the Cracking Chamber plays for at least a crisp 650ms beat
      // so fast responses feel deliberate rather than jarring.
      const minBeat = Duration(milliseconds: 650);
      if (stopwatch.elapsed < minBeat) {
        await Future.delayed(minBeat - stopwatch.elapsed);
      }
      if (!mounted) return;

      ref
          .read(localHistoryProvider.notifier)
          .add(widget.playgroundCiphertext!, data);

      setState(() {
        _result = AnalysisResult.fromJson(data);
        _loading = false;
      });
      _playSequence();
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _loading = false;
        _error = ApiClient.formatError(e);
      });
    }
  }

  Future<void> _fetchJob() async {
    if (_pollCount > AppConstants.maxPollAttempts) {
      if (mounted) {
        setState(() {
          _loading = false;
          _error = 'Analysis timed out. Please try again.';
        });
      }
      return;
    }
    try {
      final api = ref.read(apiClientProvider);
      final data = await api.getAnalysisJob(widget.jobId!);
      final job = AnalysisJob.fromJson(data);
      if (!mounted) return;
      setState(() => _pollCount++);

      if (job.isPending) {
        _timer = Timer(
          const Duration(milliseconds: AppConstants.pollIntervalMs),
          _fetchJob,
        );
      } else {
        setState(() {
          _loading = false;
          _result = job.result;
          if (job.isFailed) _error = 'Analysis failed on the server.';
        });
        if (_result != null) _playSequence();
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _loading = false;
          _error = ApiClient.formatError(e);
        });
      }
    }
  }

  Future<void> _playSequence() async {
    final top = _effectiveTopCandidate;
    final textLen = top?.plaintext.length ?? 0;

    final scrambleMs = (textLen * 14).clamp(700, 1750);
    _scrambleCtrl.duration = Duration(milliseconds: scrambleMs);

    _cipherCtrl.reset();
    _scanCtrl.reset();
    _decodeCtrl.reset();
    _scrambleCtrl.reset();
    _telemetryCtrl.reset();

    await Future.delayed(const Duration(milliseconds: 80));
    if (!mounted) return;
    _cipherCtrl.forward();

    await Future.delayed(const Duration(milliseconds: 220));
    if (!mounted) return;
    _scanCtrl.forward();

    await Future.delayed(const Duration(milliseconds: 420));
    if (!mounted) return;
    _decodeCtrl.forward();
    _scrambleCtrl.forward();

    await Future.delayed(Duration(milliseconds: (scrambleMs * 0.55).round()));
    if (!mounted) return;
    _telemetryCtrl.forward();
  }

  void _replayDecodeAnimation() {
    if (!mounted) return;
    _scanCtrl.forward(from: 0);
    _scrambleCtrl.forward(from: 0);
  }

  CipherCandidate? get _effectiveTopCandidate {
    final r = _result;
    if (r == null) return null;
    return r.promotedMultilayerCandidate ?? r.candidates.firstOrNull;
  }

  @override
  void dispose() {
    _timer?.cancel();
    _cipherCtrl.dispose();
    _scanCtrl.dispose();
    _decodeCtrl.dispose();
    _scrambleCtrl.dispose();
    _telemetryCtrl.dispose();
    _pulseCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppTheme.bg,
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        elevation: 0,
        leading: IconButton(
          icon: const Icon(
            Icons.arrow_back_ios_new_rounded,
            color: AppTheme.textSecondary,
            size: 18,
          ),
          onPressed: () => Navigator.pop(context),
        ),
        title: ShaderMask(
          shaderCallback: (r) => const LinearGradient(
            colors: [AppTheme.purple, AppTheme.cyanBright],
          ).createShader(r),
          child: const Text(
            'CIPHERMIND',
            style: TextStyle(
              color: Colors.white,
              fontSize: 15,
              fontWeight: FontWeight.w900,
              letterSpacing: 3.5,
            ),
          ),
        ),
        centerTitle: true,
        actions: [
          if (!_loading && _result != null && _effectiveTopCandidate != null)
            IconButton(
              tooltip: 'Replay decryption animation',
              icon: const Icon(
                Icons.replay_rounded,
                color: AppTheme.textSecondary,
                size: 20,
              ),
              onPressed: _replayDecodeAnimation,
            ),
        ],
        bottom: PreferredSize(
          preferredSize: const Size.fromHeight(1),
          child: Container(
            height: 1,
            decoration: BoxDecoration(
              gradient: LinearGradient(
                colors: [
                  Colors.transparent,
                  AppTheme.purple.withValues(alpha: 0.5),
                  AppTheme.primaryCyan.withValues(alpha: 0.5),
                  Colors.transparent,
                ],
              ),
            ),
          ),
        ),
      ),
      body: Stack(
        children: [
          Positioned.fill(
            child: CipherFieldBackground(intensity: _loading ? 0.95 : 0.32),
          ),
          _buildBody(),
        ],
      ),
    );
  }

  Widget _buildBody() {
    if (_error != null) return _buildError();
    if (_loading) return _buildLoading();
    final result = _result;
    if (result == null ||
        (result.candidates.isEmpty && result.multilayerChains.isEmpty)) {
      return _buildNoResult();
    }
    return _buildResult(result);
  }

  Widget _buildLoading() {
    return Center(
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(24),
        child: CrackingStageStepper(
          ciphertextPreview: widget.playgroundCiphertext ?? '',
          isPollingJob: widget.jobId != null,
        ),
      ),
    );
  }

  Widget _buildError() {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(32),
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 460),
          child: Container(
            padding: const EdgeInsets.all(24),
            decoration: AppTheme.glassPanel(
              color: AppTheme.card,
              borderColor: AppTheme.errorRed.withValues(alpha: 0.35),
              radius: 18,
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Icon(
                  Icons.gpp_bad_outlined,
                  color: AppTheme.errorRed,
                  size: 46,
                ),
                const SizedBox(height: 14),
                const Text(
                  'Decryption Interrupted',
                  style: TextStyle(
                    color: AppTheme.textPrimary,
                    fontSize: 16,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: 8),
                Text(
                  _error!,
                  style: const TextStyle(
                    color: AppTheme.textSecondary,
                    fontSize: 13,
                    height: 1.5,
                  ),
                  textAlign: TextAlign.center,
                ),
                const SizedBox(height: 22),
                Wrap(
                  spacing: 12,
                  runSpacing: 10,
                  alignment: WrapAlignment.center,
                  children: [
                    if (widget.playgroundCiphertext != null)
                      _ActionGlowButton(
                        label: 'Retry',
                        icon: Icons.refresh_rounded,
                        onTap: _runPlayground,
                      ),
                    OutlinedButton(
                      onPressed: () => Navigator.pop(context),
                      style: OutlinedButton.styleFrom(
                        foregroundColor: AppTheme.textPrimary,
                        side: const BorderSide(color: AppTheme.borderStrong),
                        padding: const EdgeInsets.symmetric(
                          horizontal: 22,
                          vertical: 13,
                        ),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(10),
                        ),
                      ),
                      child: const Text('Back to Studio'),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildNoResult() {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(32),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(Icons.search_off_rounded, color: AppTheme.textMuted, size: 48),
            const SizedBox(height: 16),
            const Text(
              'No high-signal decryption candidate found.',
              style: TextStyle(color: AppTheme.textSecondary, fontSize: 14),
            ),
            const SizedBox(height: 22),
            _ActionGlowButton(
              label: 'Try Another Cipher',
              icon: Icons.arrow_back_rounded,
              onTap: () => Navigator.pop(context),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildResult(AnalysisResult result) {
    final promoted = result.promotedMultilayerCandidate;
    final top = promoted ?? result.candidates.first;
    final others = promoted != null
        ? result.candidates
        : result.candidates.skip(1).toList();
    final chains = result.parsedChains;

    return SingleChildScrollView(
      physics: const BouncingScrollPhysics(),
      padding: const EdgeInsets.fromLTRB(20, 20, 20, 56),
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: AppTheme.maxAnalysisWidth),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // 1. Encrypted block with full-card spectral scan sweep
              FadeTransition(
                opacity: _cipherFade,
                child: _EncryptedCipherBlock(
                  ciphertext: result.ciphertext,
                  scanProgress: _scanProgress,
                ),
              ),

              const SizedBox(height: 18),

              // 2. Decrypted status divider
              FadeTransition(
                opacity: _decodeFade,
                child: _DecryptDivider(
                  isMultilayerBreakthrough: promoted != null,
                ),
              ),

              const SizedBox(height: 16),

              // 3. Best Match Card with ScrambleDecryptText & Score Arc
              SlideTransition(
                position: _decodeSlide,
                child: FadeTransition(
                  opacity: _decodeFade,
                  child: _DecodedHeroCard(
                    candidate: top,
                    scrambleProgress: _scrambleProgress,
                    scoreProgress: _telemetryProgress,
                    glowPulse: _glowPulse,
                    isMultilayer: promoted != null,
                    onReplay: _replayDecodeAnimation,
                  ),
                ),
              ),

              // 4. Staggered Telemetry, Multi-layer Chains, AI & Alternates
              FadeTransition(
                opacity: _telemetryProgress,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    if (chains.isNotEmpty) ...[
                      const SizedBox(height: 20),
                      MultilayerChainsSection(
                        chains: chains,
                        progress: _telemetryProgress,
                      ),
                    ],
                    if (result.statisticalSummary.isNotEmpty) ...[
                      const SizedBox(height: 20),
                      StatisticalTelemetryCard(
                        summary: result.statisticalSummary,
                        detectedEncodings: result.detectedEncodings,
                        progress: _telemetryProgress,
                      ),
                    ],
                    if (result.aiExplanation != null &&
                        result.aiExplanation!.trim().isNotEmpty) ...[
                      const SizedBox(height: 20),
                      _AiExplanationCard(explanation: result.aiExplanation!),
                    ],
                    if (others.isNotEmpty) ...[
                      const SizedBox(height: 20),
                      _OtherCandidatesAccordion(
                        others: others,
                        expanded: _showOthers,
                        onToggle: () => setState(() => _showOthers = !_showOthers),
                      ),
                    ],
                    const SizedBox(height: 24),
                    Row(
                      children: [
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 10,
                            vertical: 5,
                          ),
                          decoration: BoxDecoration(
                            color: AppTheme.card,
                            borderRadius: BorderRadius.circular(8),
                            border: Border.all(color: AppTheme.border),
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              const Icon(
                                Icons.speed_rounded,
                                size: 13,
                                color: AppTheme.primaryCyan,
                              ),
                              const SizedBox(width: 6),
                              Text(
                                'Processed in ${result.processingTimeMs} ms',
                                style: AppTheme.monoStyle.copyWith(
                                  color: AppTheme.textSecondary,
                                  fontSize: 11,
                                ),
                              ),
                            ],
                          ),
                        ),
                        const Spacer(),
                        TextButton.icon(
                          onPressed: () => Navigator.pop(context),
                          icon: const Icon(Icons.add_rounded, size: 16),
                          label: const Text('Decode Another'),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

// ── Encrypted Ciphertext Block ────────────────────────────────────────────────

class _EncryptedCipherBlock extends StatefulWidget {
  final String ciphertext;
  final Animation<double> scanProgress;

  const _EncryptedCipherBlock({
    required this.ciphertext,
    required this.scanProgress,
  });

  @override
  State<_EncryptedCipherBlock> createState() => _EncryptedCipherBlockState();
}

class _EncryptedCipherBlockState extends State<_EncryptedCipherBlock> {
  bool _copied = false;

  Future<void> _copy() async {
    await Clipboard.setData(ClipboardData(text: widget.ciphertext));
    setState(() => _copied = true);
    await Future.delayed(const Duration(seconds: 2));
    if (mounted) setState(() => _copied = false);
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
              decoration: BoxDecoration(
                color: AppTheme.warningYellow.withValues(alpha: 0.1),
                borderRadius: BorderRadius.circular(6),
                border: Border.all(
                  color: AppTheme.warningYellow.withValues(alpha: 0.4),
                ),
              ),
              child: const Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(Icons.lock_outline, color: AppTheme.warningYellow, size: 11),
                  SizedBox(width: 5),
                  Text(
                    'INTERCEPTED CIPHERTEXT',
                    style: TextStyle(
                      color: AppTheme.warningYellow,
                      fontSize: 9.5,
                      fontWeight: FontWeight.w800,
                      letterSpacing: 1.2,
                    ),
                  ),
                ],
              ),
            ),
            const Spacer(),
            Text(
              '${widget.ciphertext.length} chars',
              style: AppTheme.monoStyle.copyWith(
                color: AppTheme.textMuted,
                fontSize: 10.5,
              ),
            ),
            const SizedBox(width: 8),
            InkWell(
              onTap: _copy,
              borderRadius: BorderRadius.circular(6),
              child: Padding(
                padding: const EdgeInsets.all(4),
                child: Icon(
                  _copied ? Icons.check_rounded : Icons.copy_rounded,
                  size: 14,
                  color: _copied ? AppTheme.successGreen : AppTheme.textMuted,
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 8),
        ClipRRect(
          borderRadius: BorderRadius.circular(14),
          child: ScanSweepOverlay(
            progress: widget.scanProgress,
            child: Container(
              width: double.infinity,
              padding: const EdgeInsets.all(16),
              decoration: AppTheme.glassPanel(
                color: AppTheme.card,
                borderColor: AppTheme.warningYellow.withValues(alpha: 0.24),
                radius: 14,
              ),
              child: SelectableText(
                widget.ciphertext,
                style: AppTheme.monoStyle.copyWith(
                  fontSize: 13,
                  color: AppTheme.textSecondary,
                  height: 1.6,
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }
}

// ── Decrypted Divider ─────────────────────────────────────────────────────────

class _DecryptDivider extends StatelessWidget {
  final bool isMultilayerBreakthrough;
  const _DecryptDivider({required this.isMultilayerBreakthrough});

  @override
  Widget build(BuildContext context) {
    final color =
        isMultilayerBreakthrough ? AppTheme.purple : AppTheme.successGreen;
    final label =
        isMultilayerBreakthrough ? 'MULTI-LAYER BREAKTHROUGH' : 'DECRYPTED';

    return Row(
      children: [
        Expanded(
          child: Container(
            height: 1,
            decoration: BoxDecoration(
              gradient: LinearGradient(
                colors: [Colors.transparent, color.withValues(alpha: 0.45)],
              ),
            ),
          ),
        ),
        const SizedBox(width: 10),
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 5),
          decoration: BoxDecoration(
            color: color.withValues(alpha: 0.12),
            borderRadius: BorderRadius.circular(6),
            border: Border.all(color: color.withValues(alpha: 0.45)),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(
                isMultilayerBreakthrough
                    ? Icons.auto_awesome_rounded
                    : Icons.lock_open_rounded,
                color: color,
                size: 11,
              ),
              const SizedBox(width: 5),
              Text(
                label,
                style: TextStyle(
                  color: color,
                  fontSize: 9.5,
                  fontWeight: FontWeight.w800,
                  letterSpacing: 1.3,
                ),
              ),
            ],
          ),
        ),
        const SizedBox(width: 10),
        Expanded(
          child: Container(
            height: 1,
            decoration: BoxDecoration(
              gradient: LinearGradient(
                colors: [color.withValues(alpha: 0.45), Colors.transparent],
              ),
            ),
          ),
        ),
      ],
    );
  }
}

// ── Decoded Plaintext Hero Card ───────────────────────────────────────────────

class _DecodedHeroCard extends StatefulWidget {
  final CipherCandidate candidate;
  final Animation<double> scrambleProgress;
  final Animation<double> scoreProgress;
  final Animation<double> glowPulse;
  final bool isMultilayer;
  final VoidCallback onReplay;

  const _DecodedHeroCard({
    required this.candidate,
    required this.scrambleProgress,
    required this.scoreProgress,
    required this.glowPulse,
    required this.isMultilayer,
    required this.onReplay,
  });

  @override
  State<_DecodedHeroCard> createState() => _DecodedHeroCardState();
}

class _DecodedHeroCardState extends State<_DecodedHeroCard> {
  bool _copied = false;

  Future<void> _copy() async {
    await Clipboard.setData(ClipboardData(text: widget.candidate.plaintext));
    setState(() => _copied = true);
    await Future.delayed(const Duration(seconds: 2));
    if (mounted) setState(() => _copied = false);
  }

  @override
  Widget build(BuildContext context) {
    final c = widget.candidate;
    final accent = AppTheme.confidenceColor(c.confidence);
    final keyStr = c.formattedKey;

    return AnimatedBuilder(
      animation: widget.glowPulse,
      builder: (_, child) => Container(
        width: double.infinity,
        decoration: AppTheme.glassPanel(
          color: AppTheme.card,
          borderColor: accent.withValues(alpha: 0.45),
          borderWidth: 1.5,
          radius: 18,
          shadows: [
            BoxShadow(
              color: accent.withValues(alpha: 0.14),
              blurRadius: widget.glowPulse.value,
              spreadRadius: 1,
            ),
          ],
        ),
        child: child,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Header bar with mini rotor, title, confidence pill & radial score arc
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 14),
            decoration: BoxDecoration(
              color: accent.withValues(alpha: 0.08),
              borderRadius: const BorderRadius.vertical(top: Radius.circular(16)),
              border: Border(
                bottom: BorderSide(color: accent.withValues(alpha: 0.18)),
              ),
            ),
            child: Row(
              children: [
                const CipherRotorEmblem(state: RotorState.unlocked, size: 38),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        widget.isMultilayer
                            ? 'MULTI-LAYER SOLUTION'
                            : 'BEST DECRYPTION MATCH',
                        style: TextStyle(
                          color: accent,
                          fontSize: 10,
                          fontWeight: FontWeight.w800,
                          letterSpacing: 1.4,
                        ),
                      ),
                      const SizedBox(height: 3),
                      Text(
                        widget.isMultilayer
                            ? c.cipherType
                            : AppTheme.friendlyCipherName(c.cipherType),
                        style: const TextStyle(
                          color: AppTheme.textPrimary,
                          fontSize: 14.5,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 10),
                Column(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    _ConfidenceBadge(confidence: c.confidence),
                  ],
                ),
                const SizedBox(width: 12),
                AnimatedScoreArc(
                  score: c.languageScore,
                  color: accent,
                  progress: widget.scoreProgress,
                  size: 48,
                ),
              ],
            ),
          ),

          // Scramble-to-lock plaintext reveal
          Padding(
            padding: const EdgeInsets.fromLTRB(18, 18, 18, 14),
            child: ScrambleDecryptText(
              text: c.plaintext,
              progress: widget.scrambleProgress,
              style: AppTheme.monoStyle.copyWith(
                color: AppTheme.textPrimary,
                fontSize: 15.5,
                fontWeight: FontWeight.w500,
                height: 1.75,
              ),
            ),
          ),

          // Method, Key & Action Row
          Padding(
            padding: const EdgeInsets.fromLTRB(18, 0, 18, 16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                if (c.explanation.isNotEmpty) ...[
                  Text(
                    c.explanation,
                    style: const TextStyle(
                      color: AppTheme.textSecondary,
                      fontSize: 12.5,
                      height: 1.45,
                    ),
                  ),
                  const SizedBox(height: 12),
                ],
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    if (keyStr.isNotEmpty)
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 10,
                          vertical: 6,
                        ),
                        decoration: BoxDecoration(
                          color: AppTheme.primaryCyan.withValues(alpha: 0.1),
                          borderRadius: BorderRadius.circular(8),
                          border: Border.all(
                            color: AppTheme.primaryCyan.withValues(alpha: 0.35),
                          ),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            const Icon(
                              Icons.key_rounded,
                              size: 13,
                              color: AppTheme.primaryCyan,
                            ),
                            const SizedBox(width: 6),
                            Flexible(
                              child: Text(
                                'Key: $keyStr',
                                style: AppTheme.monoStyle.copyWith(
                                  color: AppTheme.cyanBright,
                                  fontSize: 11.5,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    _CopyPillButton(copied: _copied, onTap: _copy),
                    InkWell(
                      onTap: widget.onReplay,
                      borderRadius: BorderRadius.circular(8),
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 10,
                          vertical: 6,
                        ),
                        decoration: BoxDecoration(
                          color: AppTheme.cardElevated,
                          borderRadius: BorderRadius.circular(8),
                          border: Border.all(color: AppTheme.border),
                        ),
                        child: const Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(
                              Icons.replay_rounded,
                              size: 13,
                              color: AppTheme.textSecondary,
                            ),
                            SizedBox(width: 5),
                            Text(
                              'Replay',
                              style: TextStyle(
                                color: AppTheme.textSecondary,
                                fontSize: 11.5,
                                fontWeight: FontWeight.w500,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _CopyPillButton extends StatelessWidget {
  final bool copied;
  final VoidCallback onTap;
  const _CopyPillButton({required this.copied, required this.onTap});

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(8),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 200),
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
        decoration: BoxDecoration(
          color: copied
              ? AppTheme.successGreen.withValues(alpha: 0.14)
              : AppTheme.cardElevated,
          borderRadius: BorderRadius.circular(8),
          border: Border.all(
            color: copied
                ? AppTheme.successGreen.withValues(alpha: 0.5)
                : AppTheme.border,
          ),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              copied ? Icons.check_rounded : Icons.copy_rounded,
              size: 13,
              color: copied ? AppTheme.successGreen : AppTheme.textSecondary,
            ),
            const SizedBox(width: 6),
            Text(
              copied ? 'Copied!' : 'Copy Plaintext',
              style: TextStyle(
                color: copied ? AppTheme.successGreen : AppTheme.textSecondary,
                fontSize: 11.5,
                fontWeight: FontWeight.w600,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _ConfidenceBadge extends StatelessWidget {
  final String confidence;
  const _ConfidenceBadge({required this.confidence});

  @override
  Widget build(BuildContext context) {
    final color = AppTheme.confidenceColor(confidence);
    final label = AppTheme.confidenceLabel(confidence);

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 3),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: color.withValues(alpha: 0.4)),
      ),
      child: Text(
        label,
        style: TextStyle(
          color: color,
          fontSize: 10,
          fontWeight: FontWeight.w700,
        ),
      ),
    );
  }
}

// ── AI Cryptanalysis Explanation Card ─────────────────────────────────────────

class _AiExplanationCard extends StatefulWidget {
  final String explanation;
  const _AiExplanationCard({required this.explanation});

  @override
  State<_AiExplanationCard> createState() => _AiExplanationCardState();
}

class _AiExplanationCardState extends State<_AiExplanationCard> {
  bool _copied = false;

  Future<void> _copy() async {
    await Clipboard.setData(ClipboardData(text: widget.explanation));
    setState(() => _copied = true);
    await Future.delayed(const Duration(seconds: 2));
    if (mounted) setState(() => _copied = false);
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(18),
      decoration: AppTheme.glassPanel(
        color: const Color(0xFF111428),
        borderColor: AppTheme.purple.withValues(alpha: 0.45),
        radius: 16,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                padding: const EdgeInsets.all(6),
                decoration: BoxDecoration(
                  color: AppTheme.purple.withValues(alpha: 0.16),
                  borderRadius: BorderRadius.circular(8),
                ),
                child: const Icon(
                  Icons.psychology_rounded,
                  color: AppTheme.cyanBright,
                  size: 16,
                ),
              ),
              const SizedBox(width: 10),
              const Text(
                'AI MATHEMATICAL REASONING',
                style: TextStyle(
                  color: AppTheme.cyanBright,
                  fontSize: 11,
                  fontWeight: FontWeight.w800,
                  letterSpacing: 1.4,
                ),
              ),
              const Spacer(),
              IconButton(
                onPressed: _copy,
                tooltip: 'Copy explanation',
                icon: Icon(
                  _copied ? Icons.check_rounded : Icons.copy_rounded,
                  size: 15,
                  color: _copied ? AppTheme.successGreen : AppTheme.textMuted,
                ),
                constraints: const BoxConstraints(minWidth: 32, minHeight: 32),
                padding: EdgeInsets.zero,
              ),
            ],
          ),
          const SizedBox(height: 12),
          SelectableText(
            widget.explanation,
            style: const TextStyle(
              color: AppTheme.textPrimary,
              fontSize: 13.5,
              height: 1.65,
            ),
          ),
        ],
      ),
    );
  }
}

// ── Other Candidates Accordion ────────────────────────────────────────────────

class _OtherCandidatesAccordion extends StatelessWidget {
  final List<CipherCandidate> others;
  final bool expanded;
  final VoidCallback onToggle;

  const _OtherCandidatesAccordion({
    required this.others,
    required this.expanded,
    required this.onToggle,
  });

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Material(
          color: AppTheme.card,
          borderRadius: BorderRadius.circular(12),
          child: InkWell(
            onTap: onToggle,
            borderRadius: BorderRadius.circular(12),
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: AppTheme.border),
              ),
              child: Row(
                children: [
                  const Icon(
                    Icons.layers_outlined,
                    size: 16,
                    color: AppTheme.textSecondary,
                  ),
                  const SizedBox(width: 10),
                  const Text(
                    'Alternative Candidates',
                    style: TextStyle(
                      color: AppTheme.textPrimary,
                      fontSize: 13,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  const SizedBox(width: 8),
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 8,
                      vertical: 2,
                    ),
                    decoration: BoxDecoration(
                      color: AppTheme.purple.withValues(alpha: 0.16),
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: Text(
                      '${others.length}',
                      style: const TextStyle(
                        color: AppTheme.purple,
                        fontSize: 10.5,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ),
                  const Spacer(),
                  AnimatedRotation(
                    turns: expanded ? 0.5 : 0,
                    duration: const Duration(milliseconds: 220),
                    child: const Icon(
                      Icons.keyboard_arrow_down_rounded,
                      color: AppTheme.textSecondary,
                      size: 20,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
        AnimatedCrossFade(
          duration: const Duration(milliseconds: 280),
          sizeCurve: Curves.easeOutCubic,
          crossFadeState:
              expanded ? CrossFadeState.showSecond : CrossFadeState.showFirst,
          firstChild: const SizedBox.shrink(),
          secondChild: Padding(
            padding: const EdgeInsets.only(top: 10),
            child: Column(
              children: others.map((c) => _CandidateTile(candidate: c)).toList(),
            ),
          ),
        ),
      ],
    );
  }
}

class _CandidateTile extends StatefulWidget {
  final CipherCandidate candidate;
  const _CandidateTile({required this.candidate});

  @override
  State<_CandidateTile> createState() => _CandidateTileState();
}

class _CandidateTileState extends State<_CandidateTile> {
  bool _showFull = false;
  bool _copied = false;

  Future<void> _copy() async {
    await Clipboard.setData(ClipboardData(text: widget.candidate.plaintext));
    setState(() => _copied = true);
    await Future.delayed(const Duration(seconds: 2));
    if (mounted) setState(() => _copied = false);
  }

  @override
  Widget build(BuildContext context) {
    final c = widget.candidate;
    final accent = AppTheme.confidenceColor(c.confidence);
    final keyStr = c.formattedKey;
    final preview = !_showFull && c.plaintext.length > 120
        ? '${c.plaintext.substring(0, 120)}…'
        : c.plaintext;

    return Container(
      width: double.infinity,
      margin: const EdgeInsets.only(bottom: 8),
      padding: const EdgeInsets.all(14),
      decoration: AppTheme.glassPanel(
        color: AppTheme.cardElevated,
        borderColor: AppTheme.border,
        radius: 12,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Wrap(
                  spacing: 8,
                  runSpacing: 4,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    Text(
                      AppTheme.friendlyCipherName(c.cipherType),
                      style: const TextStyle(
                        color: AppTheme.textPrimary,
                        fontSize: 12.5,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    if (keyStr.isNotEmpty)
                      Text(
                        'key: $keyStr',
                        style: AppTheme.monoStyle.copyWith(
                          color: AppTheme.primaryCyan,
                          fontSize: 11,
                        ),
                      ),
                  ],
                ),
              ),
              Text(
                '${(c.languageScore * 100).round()}%',
                style: AppTheme.monoStyle.copyWith(
                  color: accent,
                  fontSize: 11.5,
                  fontWeight: FontWeight.w700,
                ),
              ),
              const SizedBox(width: 6),
              IconButton(
                onPressed: _copy,
                tooltip: 'Copy candidate text',
                icon: Icon(
                  _copied ? Icons.check_rounded : Icons.copy_rounded,
                  size: 14,
                  color: _copied ? AppTheme.successGreen : AppTheme.textMuted,
                ),
                constraints: const BoxConstraints(minWidth: 28, minHeight: 28),
                padding: EdgeInsets.zero,
              ),
            ],
          ),
          const SizedBox(height: 6),
          ClipRRect(
            borderRadius: BorderRadius.circular(2),
            child: LinearProgressIndicator(
              value: c.languageScore.clamp(0.0, 1.0),
              minHeight: 3,
              backgroundColor: AppTheme.border,
              valueColor: AlwaysStoppedAnimation(accent),
            ),
          ),
          const SizedBox(height: 10),
          GestureDetector(
            onTap: c.plaintext.length > 120
                ? () => setState(() => _showFull = !_showFull)
                : null,
            child: SelectableText(
              preview,
              style: AppTheme.monoStyle.copyWith(
                color: AppTheme.textSecondary,
                fontSize: 12.5,
                height: 1.55,
              ),
            ),
          ),
          if (c.explanation.isNotEmpty) ...[
            const SizedBox(height: 8),
            Text(
              c.explanation,
              style: const TextStyle(color: AppTheme.textMuted, fontSize: 11),
            ),
          ],
        ],
      ),
    );
  }
}

class _ActionGlowButton extends StatelessWidget {
  final String label;
  final IconData icon;
  final VoidCallback onTap;

  const _ActionGlowButton({
    required this.label,
    required this.icon,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 22, vertical: 13),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(10),
          gradient: const LinearGradient(
            colors: [AppTheme.purple, AppTheme.primaryCyan],
          ),
          boxShadow: [
            BoxShadow(
              color: AppTheme.purple.withValues(alpha: 0.35),
              blurRadius: 16,
              offset: const Offset(0, 4),
            ),
          ],
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, color: Colors.white, size: 16),
            const SizedBox(width: 8),
            Text(
              label,
              style: const TextStyle(
                color: Colors.white,
                fontWeight: FontWeight.w700,
                fontSize: 13,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
