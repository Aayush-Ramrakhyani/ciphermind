/*
 * CipherMind bespoke cryptanalysis animations:
 *   - CipherFieldBackground: atmospheric aurora + reactive lattice & faint crypto glyphs
 *   - CipherRotorEmblem: smooth delta-time dual-rotor cipher dial (idle/focused/cracking/unlocked)
 *   - ScanSweepOverlay: LayoutBuilder-measured full-card spectral scan beam
 *   - ScrambleDecryptText: left-to-right cipher-glyph scramble-to-plaintext lock-in wave
 *   - AnimatedScoreArc: radial confidence/language-score dial
 *   - CrackingStageStepper: live solver pipeline telemetry indicator
 */

import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';

import '../core/theme.dart';

// ── 1. Ambient Cryptographic Field Background ─────────────────────────────────

class CipherFieldBackground extends StatefulWidget {
  final double intensity; // 0.25 idle, 0.6 focused, 1.0 cracking

  const CipherFieldBackground({super.key, this.intensity = 0.35});

  @override
  State<CipherFieldBackground> createState() => _CipherFieldBackgroundState();
}

class _CipherFieldBackgroundState extends State<CipherFieldBackground>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(seconds: 12),
    )..repeat();
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return RepaintBoundary(
      child: AnimatedBuilder(
        animation: _controller,
        builder: (_, __) => CustomPaint(
          painter: _CipherFieldPainter(
            phase: _controller.value,
            intensity: widget.intensity,
          ),
        ),
      ),
    );
  }
}

class _CipherFieldPainter extends CustomPainter {
  final double phase;
  final double intensity;

  static const _glyphs = ['0x', 'Δ', '⊕', 'λ', 'Σ', '≡', 'A7', 'π'];

  _CipherFieldPainter({required this.phase, required this.intensity});

  @override
  void paint(Canvas canvas, Size size) {
    final angle = phase * math.pi * 2;

    // Subtle atmospheric aurora washes
    final topCenter = Offset(
      size.width * (0.5 + 0.08 * math.sin(angle)),
      size.height * (0.14 + 0.03 * math.cos(angle)),
    );
    final violetGlow = Paint()
      ..shader = RadialGradient(
        colors: [
          AppTheme.purple.withValues(alpha: 0.14 * (0.6 + 0.4 * intensity)),
          AppTheme.purple.withValues(alpha: 0.0),
        ],
      ).createShader(Rect.fromCircle(
        center: topCenter,
        radius: math.max(size.width, size.height) * 0.55,
      ));
    canvas.drawRect(Offset.zero & size, violetGlow);

    final bottomCenter = Offset(
      size.width * (0.78 - 0.07 * math.cos(angle)),
      size.height * (0.85 + 0.04 * math.sin(angle)),
    );
    final cyanGlow = Paint()
      ..shader = RadialGradient(
        colors: [
          AppTheme.primaryCyan.withValues(alpha: 0.09 * (0.6 + 0.4 * intensity)),
          AppTheme.primaryCyan.withValues(alpha: 0.0),
        ],
      ).createShader(Rect.fromCircle(
        center: bottomCenter,
        radius: math.max(size.width, size.height) * 0.48,
      ));
    canvas.drawRect(Offset.zero & size, cyanGlow);

    // Coordinate dot lattice with radial pulse wave
    const spacing = 44.0;
    final dotPaint = Paint()..style = PaintingStyle.fill;
    final cx = size.width * 0.5;
    final cy = size.height * 0.28;

    int col = 0;
    for (double x = 22; x <= size.width; x += spacing) {
      int row = 0;
      for (double y = 22; y <= size.height; y += spacing) {
        final dx = x - cx;
        final dy = y - cy;
        final dist = math.sqrt(dx * dx + dy * dy);
        final wave = math.sin(dist / 95.0 - angle * 2.0) * 0.5 + 0.5;
        final baseAlpha = 0.025 + wave * 0.065 * (0.55 + 0.65 * intensity);
        final isAccentNode = (col + row) % 7 == 0;
        dotPaint.color = (isAccentNode ? AppTheme.primaryCyan : AppTheme.purple)
            .withValues(alpha: baseAlpha.clamp(0.0, 0.22));
        canvas.drawCircle(Offset(x, y), isAccentNode ? 1.6 : 1.1, dotPaint);

        // Sparse ultra-subtle cryptographic glyphs at wide intervals
        if ((col * 3 + row * 5) % 23 == 0 && wave > 0.68) {
          final glyph = _glyphs[(col + row) % _glyphs.length];
          final tp = TextPainter(
            text: TextSpan(
              text: glyph,
              style: TextStyle(
                fontFamily: 'monospace',
                fontSize: 9,
                color: AppTheme.primaryCyan
                    .withValues(alpha: ((wave - 0.68) * 0.18 * intensity).clamp(0.0, 0.09)),
              ),
            ),
            textDirection: TextDirection.ltr,
          )..layout();
          tp.paint(canvas, Offset(x + 4, y - 5));
        }
        row++;
      }
      col++;
    }
  }

  @override
  bool shouldRepaint(_CipherFieldPainter old) =>
      old.phase != phase || old.intensity != intensity;
}

// ── 2. Concentric Cryptographic Rotor Emblem ──────────────────────────────────

enum RotorState { idle, focused, cracking, unlocked }

class CipherRotorEmblem extends StatefulWidget {
  final RotorState state;
  final double size;

  const CipherRotorEmblem({
    super.key,
    this.state = RotorState.idle,
    this.size = 92,
  });

  @override
  State<CipherRotorEmblem> createState() => _CipherRotorEmblemState();
}

class _CipherRotorEmblemState extends State<CipherRotorEmblem>
    with SingleTickerProviderStateMixin {
  late final Ticker _ticker;
  Duration _lastElapsed = Duration.zero;
  double _outerAngle = 0;
  double _innerAngle = 0;
  double _pulsePhase = 0;
  double _currentSpeed = 0.22;

  @override
  void initState() {
    super.initState();
    _currentSpeed = _targetSpeed(widget.state);
    _ticker = createTicker(_onTick)..start();
  }

  double _targetSpeed(RotorState s) {
    switch (s) {
      case RotorState.idle:
        return 0.22;
      case RotorState.focused:
        return 0.55;
      case RotorState.cracking:
        return 2.6;
      case RotorState.unlocked:
        return 0.14;
    }
  }

  void _onTick(Duration elapsed) {
    final dt = (_lastElapsed == Duration.zero)
        ? 0.016
        : ((elapsed - _lastElapsed).inMicroseconds / 1000000.0).clamp(0.0, 0.05);
    _lastElapsed = elapsed;

    final target = _targetSpeed(widget.state);
    // Smooth exponential velocity damping so transitions never snap
    _currentSpeed += (target - _currentSpeed) * (1.0 - math.exp(-dt * 5.0));

    setState(() {
      _outerAngle = (_outerAngle + dt * _currentSpeed) % (math.pi * 2);
      _innerAngle = (_innerAngle - dt * _currentSpeed * 1.45) % (math.pi * 2);
      _pulsePhase = (_pulsePhase + dt * (widget.state == RotorState.cracking ? 3.2 : 1.4)) %
          (math.pi * 2);
    });
  }

  @override
  void dispose() {
    _ticker.dispose();
    super.dispose();
  }

  Color get _accentColor {
    switch (widget.state) {
      case RotorState.idle:
        return AppTheme.purple;
      case RotorState.focused:
        return AppTheme.primaryCyan;
      case RotorState.cracking:
        return AppTheme.cyanBright;
      case RotorState.unlocked:
        return AppTheme.successGreen;
    }
  }

  IconData get _centerIcon {
    switch (widget.state) {
      case RotorState.idle:
        return Icons.lock_outline_rounded;
      case RotorState.focused:
        return Icons.key_rounded;
      case RotorState.cracking:
        return Icons.radar_rounded;
      case RotorState.unlocked:
        return Icons.lock_open_rounded;
    }
  }

  @override
  Widget build(BuildContext context) {
    final accent = _accentColor;
    final pulse = 0.5 + 0.5 * math.sin(_pulsePhase);

    return RepaintBoundary(
      child: SizedBox(
        width: widget.size,
        height: widget.size,
        child: Stack(
          alignment: Alignment.center,
          children: [
            // Ambient glow behind rotor
            AnimatedContainer(
              duration: const Duration(milliseconds: 350),
              width: widget.size * 0.72,
              height: widget.size * 0.72,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                boxShadow: [
                  BoxShadow(
                    color: accent.withValues(alpha: 0.22 + pulse * 0.18),
                    blurRadius: widget.size * (0.28 + pulse * 0.12),
                    spreadRadius: 2,
                  ),
                ],
              ),
            ),
            // Custom-painted dual cipher rings
            CustomPaint(
              size: Size.square(widget.size),
              painter: _RotorPainter(
                outerAngle: _outerAngle,
                innerAngle: _innerAngle,
                accent: accent,
                secondary: widget.state == RotorState.unlocked
                    ? AppTheme.primaryCyan
                    : AppTheme.purple,
                pulse: pulse,
              ),
            ),
            // Core badge & smooth icon switch
            AnimatedContainer(
              duration: const Duration(milliseconds: 300),
              width: widget.size * 0.46,
              height: widget.size * 0.46,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: AppTheme.cardElevated,
                border: Border.all(
                  color: accent.withValues(alpha: 0.55),
                  width: 1.4,
                ),
              ),
              child: AnimatedSwitcher(
                duration: const Duration(milliseconds: 260),
                transitionBuilder: (child, anim) => ScaleTransition(
                  scale: anim,
                  child: FadeTransition(opacity: anim, child: child),
                ),
                child: Icon(
                  _centerIcon,
                  key: ValueKey(_centerIcon),
                  color: accent,
                  size: widget.size * 0.23,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _RotorPainter extends CustomPainter {
  final double outerAngle;
  final double innerAngle;
  final Color accent;
  final Color secondary;
  final double pulse;

  _RotorPainter({
    required this.outerAngle,
    required this.innerAngle,
    required this.accent,
    required this.secondary,
    required this.pulse,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height / 2);
    final rOuter = size.width * 0.47;
    final rMid = size.width * 0.37;
    final rInner = size.width * 0.30;

    // 1. 26-tick alphabet wheel (outer)
    final tickPaint = Paint()
      ..strokeCap = StrokeCap.round
      ..style = PaintingStyle.stroke;

    const totalTicks = 26;
    for (int i = 0; i < totalTicks; i++) {
      final theta = outerAngle + (i / totalTicks) * math.pi * 2;
      final isMajor = i % 5 == 0;
      final innerLen = isMajor ? rOuter - 6.5 : rOuter - 3.5;
      tickPaint.strokeWidth = isMajor ? 1.8 : 1.0;
      tickPaint.color = (isMajor ? accent : secondary)
          .withValues(alpha: isMajor ? 0.85 : 0.32);

      canvas.drawLine(
        Offset(center.dx + math.cos(theta) * innerLen,
            center.dy + math.sin(theta) * innerLen),
        Offset(center.dx + math.cos(theta) * rOuter,
            center.dy + math.sin(theta) * rOuter),
        tickPaint,
      );
    }

    // 2. Sweeping twin precision arcs (middle)
    final arcPaint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round
      ..strokeWidth = 2.0
      ..color = accent.withValues(alpha: 0.72 + pulse * 0.2);

    final rectMid = Rect.fromCircle(center: center, radius: rMid);
    canvas.drawArc(rectMid, innerAngle, math.pi * 0.42, false, arcPaint);
    canvas.drawArc(
      rectMid,
      innerAngle + math.pi,
      math.pi * 0.42,
      false,
      arcPaint..color = secondary.withValues(alpha: 0.65),
    );

    // Orbiting signal dot on middle arc tip
    final dotTheta = innerAngle + math.pi * 0.42;
    canvas.drawCircle(
      Offset(center.dx + math.cos(dotTheta) * rMid,
          center.dy + math.sin(dotTheta) * rMid),
      2.6,
      Paint()..color = accent,
    );

    // 3. Subtle inner reticle ring
    final innerRingPaint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 0.8
      ..color = accent.withValues(alpha: 0.22);
    canvas.drawCircle(center, rInner, innerRingPaint);
  }

  @override
  bool shouldRepaint(_RotorPainter old) =>
      old.outerAngle != outerAngle ||
      old.innerAngle != innerAngle ||
      old.accent != accent ||
      old.pulse != pulse;
}

// ── 3. LayoutBuilder-measured Full-Card Spectral Scan Sweep ───────────────────

class ScanSweepOverlay extends StatelessWidget {
  final Widget child;
  final Animation<double> progress;
  final Color beamColor;

  const ScanSweepOverlay({
    super.key,
    required this.child,
    required this.progress,
    this.beamColor = AppTheme.primaryCyan,
  });

  @override
  Widget build(BuildContext context) {
    return Stack(
      children: [
        child,
        Positioned.fill(
          child: IgnorePointer(
            child: LayoutBuilder(
              builder: (_, constraints) {
                final maxH = constraints.maxHeight;
                return AnimatedBuilder(
                  animation: progress,
                  builder: (_, __) {
                    final t = progress.value;
                    if (t <= 0.0 || t >= 1.0) {
                      return const SizedBox.shrink();
                    }
                    // Smooth fade in and out at scan edges
                    double opacity = 1.0;
                    if (t < 0.1) {
                      opacity = t / 0.1;
                    } else if (t > 0.82) {
                      opacity = (1.0 - t) / 0.18;
                    }
                    opacity = opacity.clamp(0.0, 1.0);

                    const trailHeight = 52.0;
                    final y = t * maxH;

                    return ClipRect(
                      child: Opacity(
                        opacity: opacity,
                        child: Stack(
                          children: [
                            // Phosphor trail above beam
                            Positioned(
                              top: y - trailHeight,
                              left: 0,
                              right: 0,
                              height: trailHeight,
                              child: DecoratedBox(
                                decoration: BoxDecoration(
                                  gradient: LinearGradient(
                                    begin: Alignment.topCenter,
                                    end: Alignment.bottomCenter,
                                    colors: [
                                      beamColor.withValues(alpha: 0.0),
                                      beamColor.withValues(alpha: 0.18),
                                    ],
                                  ),
                                ),
                              ),
                            ),
                            // Crisp leading laser line
                            Positioned(
                              top: y - 1.5,
                              left: 0,
                              right: 0,
                              height: 3,
                              child: DecoratedBox(
                                decoration: BoxDecoration(
                                  gradient: LinearGradient(
                                    colors: [
                                      Colors.transparent,
                                      beamColor,
                                      Colors.white.withValues(alpha: 0.9),
                                      AppTheme.purple,
                                      Colors.transparent,
                                    ],
                                    stops: const [0.0, 0.2, 0.5, 0.8, 1.0],
                                  ),
                                  boxShadow: [
                                    BoxShadow(
                                      color: beamColor.withValues(alpha: 0.65),
                                      blurRadius: 10,
                                      spreadRadius: 1,
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    );
                  },
                );
              },
            ),
          ),
        ),
      ],
    );
  }
}

// ── 4. Scramble-to-Plaintext Decryption Reveal ───────────────────────────────

class ScrambleDecryptText extends StatelessWidget {
  final String text;
  final Animation<double> progress;
  final TextStyle style;
  final Color frontierColor;
  final Color scrambleColor;

  static const _glyphPool = 'ABCDEFGHIJKLMNOPQRSTUVWXYZ0123456789#%@&*§ΔΣ';

  const ScrambleDecryptText({
    super.key,
    required this.text,
    required this.progress,
    required this.style,
    this.frontierColor = AppTheme.cyanBright,
    this.scrambleColor = AppTheme.purple,
  });

  @override
  Widget build(BuildContext context) {
    if (text.isEmpty) {
      return const SizedBox.shrink();
    }

    return AnimatedBuilder(
      animation: progress,
      builder: (_, __) {
        final t = progress.value.clamp(0.0, 1.0);
        if (t >= 1.0) {
          return SelectableText(text, style: style);
        }

        final len = text.length;
        final waveSpan = (len * 0.14).clamp(4.0, 16.0);
        final head = t * (len + waveSpan);
        final lockIndex = _safeBoundary(text, (head - waveSpan).floor().clamp(0, len));
        final frontierIndex = math.max(
          lockIndex,
          _safeBoundary(text, (head - waveSpan * 0.55).floor().clamp(0, len)),
        );
        final visibleLimit = (head + 24).floor().clamp(0, len);
        final tick = (t * 48).floor();

        // Build contiguous spans (O(1) TextSpans) for crisp 60fps performance
        final lockedPart = text.substring(0, lockIndex);
        final frontierPart = text.substring(lockIndex, frontierIndex);

        final scrambleEnd = math.max(
          frontierIndex,
          _safeBoundary(text, math.min(head.floor(), len)),
        );
        final scrambleBuf = StringBuffer();
        for (int i = frontierIndex; i < scrambleEnd; i++) {
          final ch = text[i];
          if (ch == ' ' || ch == '\n' || ch == '\t' || ch == '\r') {
            scrambleBuf.write(ch);
          } else {
            final idx = (tick + i * 7) % _glyphPool.length;
            scrambleBuf.write(_glyphPool[idx]);
          }
        }

        // Dim encrypted lookahead tail (bounded for long texts so card height grows gracefully)
        final tailEnd = len <= 280 ? len : math.max(scrambleEnd, visibleLimit);
        final tailBuf = StringBuffer();
        for (int i = scrambleEnd; i < tailEnd; i++) {
          final ch = text[i];
          if (ch == ' ' || ch == '\n' || ch == '\t' || ch == '\r') {
            tailBuf.write(ch);
          } else {
            final idx = (i * 11 + 3) % _glyphPool.length;
            tailBuf.write(_glyphPool[idx]);
          }
        }

        return RichText(
          text: TextSpan(
            style: style,
            children: [
              if (lockedPart.isNotEmpty) TextSpan(text: lockedPart),
              if (frontierPart.isNotEmpty)
                TextSpan(
                  text: frontierPart,
                  style: style.copyWith(
                    color: frontierColor,
                    shadows: [
                      Shadow(
                        color: frontierColor.withValues(alpha: 0.7),
                        blurRadius: 8,
                      ),
                    ],
                  ),
                ),
              if (scrambleBuf.isNotEmpty)
                TextSpan(
                  text: scrambleBuf.toString(),
                  style: style.copyWith(
                    color: scrambleColor.withValues(alpha: 0.85),
                  ),
                ),
              if (tailBuf.isNotEmpty)
                TextSpan(
                  text: tailBuf.toString(),
                  style: style.copyWith(
                    color: AppTheme.textMuted.withValues(alpha: 0.28),
                  ),
                ),
            ],
          ),
        );
      },
    );
  }

  /// Avoids splitting UTF-16 surrogate pairs mid-animation.
  static int _safeBoundary(String s, int idx) {
    if (idx <= 0 || idx >= s.length) return idx;
    final unit = s.codeUnitAt(idx);
    if (unit >= 0xDC00 && unit <= 0xDFFF) {
      return idx - 1;
    }
    return idx;
  }
}

// ── 5. Animated Radial Language-Score Dial ────────────────────────────────────

class AnimatedScoreArc extends StatelessWidget {
  final double score; // 0.0 .. 1.0
  final Color color;
  final Animation<double> progress;
  final double size;

  const AnimatedScoreArc({
    super.key,
    required this.score,
    required this.color,
    required this.progress,
    this.size = 56,
  });

  @override
  Widget build(BuildContext context) {
    final clamped = score.clamp(0.0, 1.0);
    return AnimatedBuilder(
      animation: progress,
      builder: (_, __) {
        final current = clamped * progress.value;
        final pct = (current * 100).round();
        return SizedBox(
          width: size,
          height: size,
          child: CustomPaint(
            painter: _ScoreArcPainter(value: current, color: color),
            child: Center(
              child: Text(
                '$pct%',
                style: AppTheme.monoStyle.copyWith(
                  color: color,
                  fontSize: size * 0.23,
                  fontWeight: FontWeight.w800,
                ),
              ),
            ),
          ),
        );
      },
    );
  }
}

class _ScoreArcPainter extends CustomPainter {
  final double value;
  final Color color;

  _ScoreArcPainter({required this.value, required this.color});

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height / 2);
    final radius = size.width / 2 - 4;
    final rect = Rect.fromCircle(center: center, radius: radius);

    final trackPaint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 4.0
      ..color = AppTheme.borderStrong;
    canvas.drawArc(rect, 0, math.pi * 2, false, trackPaint);

    if (value > 0.001) {
      final sweepPaint = Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 4.5
        ..strokeCap = StrokeCap.round
        ..color = color;
      canvas.drawArc(
        rect,
        -math.pi / 2,
        math.pi * 2 * value,
        false,
        sweepPaint,
      );
    }
  }

  @override
  bool shouldRepaint(_ScoreArcPainter old) =>
      old.value != value || old.color != color;
}

// ── 6. Live Solver Pipeline Stepper (Loading / Cracking Chamber) ──────────────

class CrackingStageStepper extends StatefulWidget {
  final String ciphertextPreview;
  final bool isPollingJob;

  const CrackingStageStepper({
    super.key,
    required this.ciphertextPreview,
    this.isPollingJob = false,
  });

  @override
  State<CrackingStageStepper> createState() => _CrackingStageStepperState();
}

class _CrackingStageStepperState extends State<CrackingStageStepper>
    with SingleTickerProviderStateMixin {
  late final AnimationController _ctrl;

  static const _stages = [
    ('Statistical Telemetry', 'Computing IoC, χ², bigram & trigram profile'),
    ('Encoding Probes', 'Scanning Base64, Hex, 8-bit Binary, Morse & URL'),
    ('Cipher Solver Swarm', 'Running 9 classical & simulated annealing solvers'),
    ('Multi-Layer Search', 'Traversing chained transforms & ranking plaintext'),
  ];

  @override
  void initState() {
    super.initState();
    _ctrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 2200),
    )..repeat();
  }

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _ctrl,
      builder: (_, __) {
        final activeIdx = (_ctrl.value * _stages.length).floor() % _stages.length;
        final scrambleTick = (_ctrl.value * 36).floor();
        final preview = widget.ciphertextPreview.trim();
        final snippet = preview.length > 48 ? '${preview.substring(0, 48)}…' : preview;

        return Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const CipherRotorEmblem(state: RotorState.cracking, size: 104),
            const SizedBox(height: 22),
            Text(
              widget.isPollingJob
                  ? 'Deep Cryptanalysis Running…'
                  : 'Cracking Ciphertext…',
              style: const TextStyle(
                color: AppTheme.textPrimary,
                fontSize: 18,
                fontWeight: FontWeight.w700,
                letterSpacing: 0.3,
              ),
            ),
            const SizedBox(height: 6),
            Text(
              _stages[activeIdx].$2,
              style: const TextStyle(color: AppTheme.textSecondary, fontSize: 13),
              textAlign: TextAlign.center,
            ),
            if (snippet.isNotEmpty) ...[
              const SizedBox(height: 18),
              Container(
                constraints: const BoxConstraints(maxWidth: 440),
                padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                decoration: AppTheme.glassPanel(
                  color: AppTheme.cardElevated,
                  borderColor: AppTheme.primaryCyan.withValues(alpha: 0.3),
                  radius: 10,
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(
                      Icons.terminal_rounded,
                      size: 14,
                      color: AppTheme.primaryCyan.withValues(alpha: 0.8),
                    ),
                    const SizedBox(width: 8),
                    Flexible(
                      child: Text(
                        _corruptSnippet(snippet, scrambleTick),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: AppTheme.monoStyle.copyWith(
                          color: AppTheme.cyanBright,
                          fontSize: 12,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ],
            const SizedBox(height: 24),
            ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 380),
              child: Column(
                children: List.generate(_stages.length, (i) {
                  final isDone = i < activeIdx;
                  final isActive = i == activeIdx;
                  final color = isActive
                      ? AppTheme.primaryCyan
                      : (isDone ? AppTheme.successGreen : AppTheme.textMuted);

                  return Padding(
                    padding: const EdgeInsets.symmetric(vertical: 5),
                    child: Row(
                      children: [
                        AnimatedContainer(
                          duration: const Duration(milliseconds: 220),
                          width: 20,
                          height: 20,
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            color: color.withValues(alpha: isActive ? 0.2 : 0.1),
                            border: Border.all(
                              color: color.withValues(alpha: isActive ? 0.9 : 0.4),
                            ),
                          ),
                          child: Center(
                            child: isDone
                                ? const Icon(Icons.check, size: 12, color: AppTheme.successGreen)
                                : Container(
                                    width: isActive ? 7 : 5,
                                    height: isActive ? 7 : 5,
                                    decoration: BoxDecoration(
                                      shape: BoxShape.circle,
                                      color: color,
                                    ),
                                  ),
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Text(
                            _stages[i].$1,
                            style: TextStyle(
                              color: isActive
                                  ? AppTheme.textPrimary
                                  : (isDone ? AppTheme.textSecondary : AppTheme.textMuted),
                              fontSize: 12.5,
                              fontWeight: isActive ? FontWeight.w600 : FontWeight.w400,
                            ),
                          ),
                        ),
                        if (isActive)
                          SizedBox(
                            width: 12,
                            height: 12,
                            child: CircularProgressIndicator(
                              strokeWidth: 1.8,
                              color: AppTheme.primaryCyan,
                            ),
                          ),
                      ],
                    ),
                  );
                }),
              ),
            ),
          ],
        );
      },
    );
  }

  String _corruptSnippet(String s, int tick) {
    const glyphs = 'ABCDEFGHIJKLMNOPQRSTUVWXYZ0123456789#%*';
    final buf = StringBuffer();
    for (int i = 0; i < s.length; i++) {
      final ch = s[i];
      if (ch == ' ') {
        buf.write(' ');
      } else if ((i + tick) % 5 == 0) {
        buf.write(glyphs[(i * 3 + tick) % glyphs.length]);
      } else {
        buf.write(ch);
      }
    }
    return buf.toString();
  }
}
