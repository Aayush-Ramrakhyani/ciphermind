/*
 * Statistical telemetry widgets & multi-layer transformation visualizers.
 * Surfaces IoC spectrum, chi-squared, bigram log-prob, letter frequency
 * comparison chart (via fl_chart), and multi-layer DFS chains.
 */

import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../core/theme.dart';
import '../models/analysis_result.dart';

// Reference English unigram probabilities matching backend statistical/frequency.py
const Map<String, double> _englishRefFreq = {
  'a': 0.08167, 'b': 0.01492, 'c': 0.02782, 'd': 0.04253,
  'e': 0.12702, 'f': 0.02228, 'g': 0.02015, 'h': 0.06094,
  'i': 0.06966, 'j': 0.00153, 'k': 0.00772, 'l': 0.04025,
  'm': 0.02406, 'n': 0.06749, 'o': 0.07507, 'p': 0.01929,
  'q': 0.00095, 'r': 0.05987, 's': 0.06327, 't': 0.09056,
  'u': 0.02758, 'v': 0.00978, 'w': 0.02360, 'x': 0.00150,
  'y': 0.01974, 'z': 0.00074,
};

class StatisticalTelemetryCard extends StatelessWidget {
  final Map<String, dynamic> summary;
  final List<String> detectedEncodings;
  final Animation<double> progress;

  const StatisticalTelemetryCard({
    super.key,
    required this.summary,
    required this.detectedEncodings,
    required this.progress,
  });

  @override
  Widget build(BuildContext context) {
    final ioc = (summary['index_of_coincidence'] as num?)?.toDouble() ?? 0.0;
    final chi2 = (summary['chi_squared'] as num?)?.toDouble();
    final blp = (summary['bigram_log_probability'] as num?)?.toDouble();
    final length = (summary['length'] as num?)?.toInt() ?? 0;
    final alphaCount = (summary['alpha_count'] as num?)?.toInt() ?? 0;
    final hint = summary['cipher_type_hint'] as String? ?? 'unknown';
    final rawFreq = (summary['letter_frequencies'] as Map?)?.cast<String, dynamic>() ?? {};
    final repeated = (summary['top_repeated_sequences'] as List?) ?? const [];

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(18),
      decoration: AppTheme.glassPanel(
        color: AppTheme.card,
        borderColor: AppTheme.border,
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
                  color: AppTheme.primaryCyan.withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(8),
                ),
                child: const Icon(
                  Icons.analytics_outlined,
                  color: AppTheme.primaryCyan,
                  size: 16,
                ),
              ),
              const SizedBox(width: 10),
              const Text(
                'STATISTICAL TELEMETRY',
                style: TextStyle(
                  color: AppTheme.textPrimary,
                  fontSize: 11,
                  fontWeight: FontWeight.w800,
                  letterSpacing: 1.5,
                ),
              ),
              const Spacer(),
              _HintBadge(hint: hint),
            ],
          ),

          const SizedBox(height: 18),

          // IoC Spectrum Gauge
          _IoCSpectrumGauge(ioc: ioc, progress: progress),

          const SizedBox(height: 16),

          // Telemetry Metrics Grid
          Wrap(
            spacing: 10,
            runSpacing: 10,
            children: [
              _MetricTile(
                label: 'IoC',
                value: ioc.toStringAsFixed(4),
                accent: AppTheme.primaryCyan,
              ),
              _MetricTile(
                label: 'Chi-Squared (χ²)',
                value: chi2 != null && chi2.isFinite ? chi2.toStringAsFixed(2) : '—',
                accent: AppTheme.purple,
              ),
              _MetricTile(
                label: 'Bigram Log-P',
                value: blp != null ? blp.toStringAsFixed(2) : '—',
                accent: AppTheme.cyanBright,
              ),
              _MetricTile(
                label: 'Alpha / Chars',
                value: '$alphaCount / $length',
                accent: AppTheme.textSecondary,
              ),
            ],
          ),

          if (detectedEncodings.isNotEmpty) ...[
            const SizedBox(height: 14),
            Wrap(
              spacing: 8,
              runSpacing: 6,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                const Text(
                  'ENCODINGS:',
                  style: TextStyle(
                    color: AppTheme.textMuted,
                    fontSize: 10,
                    fontWeight: FontWeight.w700,
                    letterSpacing: 1.2,
                  ),
                ),
                ...detectedEncodings.map(
                  (e) => Container(
                    padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
                    decoration: BoxDecoration(
                      color: AppTheme.successGreen.withValues(alpha: 0.12),
                      borderRadius: BorderRadius.circular(6),
                      border: Border.all(
                        color: AppTheme.successGreen.withValues(alpha: 0.35),
                      ),
                    ),
                    child: Text(
                      e.toUpperCase(),
                      style: const TextStyle(
                        color: AppTheme.successGreen,
                        fontSize: 10,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ],

          if (rawFreq.isNotEmpty) ...[
            const SizedBox(height: 20),
            Row(
              children: [
                const Text(
                  'LETTER FREQUENCY PROFILE',
                  style: TextStyle(
                    color: AppTheme.textSecondary,
                    fontSize: 10,
                    fontWeight: FontWeight.w700,
                    letterSpacing: 1.3,
                  ),
                ),
                const Spacer(),
                _LegendDot(color: AppTheme.primaryCyan, label: 'Ciphertext'),
                const SizedBox(width: 12),
                _LegendDot(color: AppTheme.textMuted, label: 'English Ref'),
              ],
            ),
            const SizedBox(height: 12),
            SizedBox(
              height: 145,
              child: AnimatedBuilder(
                animation: progress,
                builder: (_, __) => _FrequencyBarChart(
                  frequencies: rawFreq,
                  animFactor: progress.value,
                ),
              ),
            ),
          ],

          if (repeated.isNotEmpty) ...[
            const SizedBox(height: 16),
            const Text(
              'KASISKI REPEATED SEQUENCES',
              style: TextStyle(
                color: AppTheme.textSecondary,
                fontSize: 10,
                fontWeight: FontWeight.w700,
                letterSpacing: 1.3,
              ),
            ),
            const SizedBox(height: 8),
            Wrap(
              spacing: 8,
              runSpacing: 6,
              children: repeated.take(5).map((item) {
                final pair = item is List && item.length >= 2
                    ? '${item[0].toString().toUpperCase()} ×${item[1]}'
                    : item.toString();
                return Container(
                  padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
                  decoration: BoxDecoration(
                    color: AppTheme.cardElevated,
                    borderRadius: BorderRadius.circular(6),
                    border: Border.all(color: AppTheme.borderStrong),
                  ),
                  child: Text(
                    pair,
                    style: AppTheme.monoStyle.copyWith(
                      color: AppTheme.purple,
                      fontSize: 11,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                );
              }).toList(),
            ),
          ],
        ],
      ),
    );
  }
}

class _HintBadge extends StatelessWidget {
  final String hint;
  const _HintBadge({required this.hint});

  @override
  Widget build(BuildContext context) {
    final String label;
    final Color color;
    switch (hint) {
      case 'monoalphabetic':
        label = 'Monoalphabetic Signal';
        color = AppTheme.successGreen;
        break;
      case 'polyalphabetic':
        label = 'Polyalphabetic Signal';
        color = AppTheme.primaryCyan;
        break;
      case 'random_or_transposition':
        label = 'Flat / Transposition';
        color = AppTheme.warningYellow;
        break;
      default:
        label = hint;
        color = AppTheme.textSecondary;
    }

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.1),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: color.withValues(alpha: 0.35)),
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

class _IoCSpectrumGauge extends StatelessWidget {
  final double ioc;
  final Animation<double> progress;

  const _IoCSpectrumGauge({required this.ioc, required this.progress});

  @override
  Widget build(BuildContext context) {
    const minVal = 0.025;
    const maxVal = 0.080;
    final normTarget = ((ioc - minVal) / (maxVal - minVal)).clamp(0.0, 1.0);
    final randomPos = (0.0385 - minVal) / (maxVal - minVal);
    final englishPos = (0.0665 - minVal) / (maxVal - minVal);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            const Text(
              'Index of Coincidence Spectrum',
              style: TextStyle(color: AppTheme.textSecondary, fontSize: 11.5),
            ),
            const Spacer(),
            Text(
              ioc.toStringAsFixed(4),
              style: AppTheme.monoStyle.copyWith(
                color: AppTheme.primaryCyan,
                fontSize: 12,
                fontWeight: FontWeight.w700,
              ),
            ),
          ],
        ),
        const SizedBox(height: 8),
        AnimatedBuilder(
          animation: progress,
          builder: (_, __) {
            final currentPos = normTarget * progress.value;
            return LayoutBuilder(
              builder: (_, constraints) {
                final w = constraints.maxWidth;
                return SizedBox(
                  height: 28,
                  child: Stack(
                    clipBehavior: Clip.none,
                    children: [
                      // Gradient spectrum bar
                      Positioned(
                        top: 8,
                        left: 0,
                        right: 0,
                        height: 8,
                        child: DecoratedBox(
                          decoration: BoxDecoration(
                            borderRadius: BorderRadius.circular(4),
                            gradient: const LinearGradient(
                              colors: [
                                AppTheme.warningYellow,
                                AppTheme.purple,
                                AppTheme.primaryCyan,
                                AppTheme.successGreen,
                              ],
                            ),
                          ),
                        ),
                      ),
                      // Random reference tick (0.0385)
                      Positioned(
                        left: (randomPos * w).clamp(0.0, w - 2),
                        top: 4,
                        child: Container(
                          width: 1.5,
                          height: 16,
                          color: Colors.white.withValues(alpha: 0.45),
                        ),
                      ),
                      // English reference tick (0.0665)
                      Positioned(
                        left: (englishPos * w).clamp(0.0, w - 2),
                        top: 4,
                        child: Container(
                          width: 1.5,
                          height: 16,
                          color: Colors.white.withValues(alpha: 0.65),
                        ),
                      ),
                      // Animated IoC indicator needle
                      Positioned(
                        left: (currentPos * w - 7).clamp(0.0, (w - 14).clamp(0.0, w)),
                        top: 5,
                        child: Container(
                          width: 14,
                          height: 14,
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            color: AppTheme.textPrimary,
                            border: Border.all(color: AppTheme.bg, width: 2.5),
                            boxShadow: [
                              BoxShadow(
                                color: AppTheme.cyanBright.withValues(alpha: 0.8),
                                blurRadius: 8,
                              ),
                            ],
                          ),
                        ),
                      ),
                    ],
                  ),
                );
              },
            );
          },
        ),
        const Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Text(
              'Random / Poly (~0.0385)',
              style: TextStyle(color: AppTheme.textMuted, fontSize: 9.5),
            ),
            Text(
              'English (~0.0665)',
              style: TextStyle(color: AppTheme.textMuted, fontSize: 9.5),
            ),
          ],
        ),
      ],
    );
  }
}

class _MetricTile extends StatelessWidget {
  final String label;
  final String value;
  final Color accent;

  const _MetricTile({
    required this.label,
    required this.value,
    required this.accent,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
      decoration: BoxDecoration(
        color: AppTheme.cardElevated,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: AppTheme.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            label,
            style: const TextStyle(
              color: AppTheme.textMuted,
              fontSize: 10,
              fontWeight: FontWeight.w600,
            ),
          ),
          const SizedBox(height: 3),
          Text(
            value,
            style: AppTheme.monoStyle.copyWith(
              color: accent,
              fontSize: 13.5,
              fontWeight: FontWeight.w700,
            ),
          ),
        ],
      ),
    );
  }
}

class _LegendDot extends StatelessWidget {
  final Color color;
  final String label;
  const _LegendDot({required this.color, required this.label});

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: 7,
          height: 7,
          decoration: BoxDecoration(color: color, borderRadius: BorderRadius.circular(2)),
        ),
        const SizedBox(width: 5),
        Text(label, style: const TextStyle(color: AppTheme.textMuted, fontSize: 10)),
      ],
    );
  }
}

class _FrequencyBarChart extends StatelessWidget {
  final Map<String, dynamic> frequencies;
  final double animFactor;

  const _FrequencyBarChart({
    required this.frequencies,
    required this.animFactor,
  });

  @override
  Widget build(BuildContext context) {
    final entries = frequencies.entries
        .map((e) => MapEntry(e.key.toLowerCase(), (e.value as num).toDouble()))
        .where((e) => e.value > 0)
        .take(10)
        .toList();

    if (entries.isEmpty) {
      return const Center(
        child: Text(
          'No alphabetic frequency data',
          style: TextStyle(color: AppTheme.textMuted, fontSize: 12),
        ),
      );
    }

    double maxY = 0.14;
    for (final e in entries) {
      if (e.value > maxY) maxY = e.value;
      final eng = _englishRefFreq[e.key] ?? 0.0;
      if (eng > maxY) maxY = eng;
    }
    maxY = (maxY * 1.18).clamp(0.15, 1.0);

    return BarChart(
      BarChartData(
        maxY: maxY,
        gridData: FlGridData(
          show: true,
          drawVerticalLine: false,
          horizontalInterval: maxY / 3,
          getDrawingHorizontalLine: (_) => FlLine(
            color: AppTheme.border.withValues(alpha: 0.6),
            strokeWidth: 0.8,
          ),
        ),
        borderData: FlBorderData(show: false),
        barTouchData: BarTouchData(
          touchTooltipData: BarTouchTooltipData(
            getTooltipColor: (_) => AppTheme.cardElevated,
            getTooltipItem: (group, groupIndex, rod, rodIndex) {
              final letter = entries[groupIndex].key.toUpperCase();
              final pct = (rod.toY * 100).toStringAsFixed(1);
              final label = rodIndex == 0 ? 'Cipher' : 'English';
              return BarTooltipItem(
                '$letter ($label)\n$pct%',
                const TextStyle(
                  color: AppTheme.textPrimary,
                  fontSize: 11,
                  fontWeight: FontWeight.w600,
                ),
              );
            },
          ),
        ),
        titlesData: FlTitlesData(
          topTitles: const AxisTitles(sideTitles: SideTitles(showTitles: false)),
          rightTitles: const AxisTitles(sideTitles: SideTitles(showTitles: false)),
          leftTitles: AxisTitles(
            sideTitles: SideTitles(
              showTitles: true,
              reservedSize: 34,
              interval: maxY / 2,
              getTitlesWidget: (val, _) => Text(
                '${(val * 100).round()}%',
                style: const TextStyle(color: AppTheme.textMuted, fontSize: 9.5),
              ),
            ),
          ),
          bottomTitles: AxisTitles(
            sideTitles: SideTitles(
              showTitles: true,
              getTitlesWidget: (val, _) {
                final idx = val.toInt();
                if (idx < 0 || idx >= entries.length) return const SizedBox.shrink();
                return Padding(
                  padding: const EdgeInsets.only(top: 6),
                  child: Text(
                    entries[idx].key.toUpperCase(),
                    style: AppTheme.monoStyle.copyWith(
                      color: AppTheme.textSecondary,
                      fontSize: 10.5,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                );
              },
            ),
          ),
        ),
        barGroups: List.generate(entries.length, (i) {
          final e = entries[i];
          final eng = _englishRefFreq[e.key] ?? 0.0;
          return BarChartGroupData(
            x: i,
            barsSpace: 3,
            barRods: [
              BarChartRodData(
                toY: e.value * animFactor,
                width: 8,
                borderRadius: const BorderRadius.vertical(top: Radius.circular(3)),
                gradient: const LinearGradient(
                  begin: Alignment.bottomCenter,
                  end: Alignment.topCenter,
                  colors: [AppTheme.purple, AppTheme.primaryCyan],
                ),
              ),
              BarChartRodData(
                toY: eng * animFactor,
                width: 6,
                borderRadius: const BorderRadius.vertical(top: Radius.circular(3)),
                color: AppTheme.textMuted.withValues(alpha: 0.35),
              ),
            ],
          );
        }),
      ),
    );
  }
}

// ── Multi-Layer Transformation Chain Card ─────────────────────────────────────

class MultilayerChainsSection extends StatelessWidget {
  final List<MultilayerChain> chains;
  final Animation<double> progress;

  const MultilayerChainsSection({
    super.key,
    required this.chains,
    required this.progress,
  });

  @override
  Widget build(BuildContext context) {
    if (chains.isEmpty) return const SizedBox.shrink();

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(18),
      decoration: AppTheme.glassPanel(
        color: AppTheme.card,
        borderColor: AppTheme.purple.withValues(alpha: 0.38),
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
                  color: AppTheme.purple.withValues(alpha: 0.14),
                  borderRadius: BorderRadius.circular(8),
                ),
                child: const Icon(
                  Icons.account_tree_outlined,
                  color: AppTheme.purple,
                  size: 16,
                ),
              ),
              const SizedBox(width: 10),
              const Text(
                'MULTI-LAYER DECRYPTION CHAINS',
                style: TextStyle(
                  color: AppTheme.textPrimary,
                  fontSize: 11,
                  fontWeight: FontWeight.w800,
                  letterSpacing: 1.5,
                ),
              ),
              const Spacer(),
              Text(
                '${chains.length} found',
                style: const TextStyle(color: AppTheme.purple, fontSize: 11, fontWeight: FontWeight.w600),
              ),
            ],
          ),
          const SizedBox(height: 14),
          ...chains.take(3).map((chain) => _ChainCard(chain: chain, progress: progress)),
        ],
      ),
    );
  }
}

class _ChainCard extends StatefulWidget {
  final MultilayerChain chain;
  final Animation<double> progress;

  const _ChainCard({required this.chain, required this.progress});

  @override
  State<_ChainCard> createState() => _ChainCardState();
}

class _ChainCardState extends State<_ChainCard> {
  bool _copied = false;

  Future<void> _copy() async {
    await Clipboard.setData(ClipboardData(text: widget.chain.plaintext));
    setState(() => _copied = true);
    await Future.delayed(const Duration(seconds: 2));
    if (mounted) setState(() => _copied = false);
  }

  @override
  Widget build(BuildContext context) {
    final confColor = AppTheme.confidenceColor(widget.chain.confidence);

    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: AppTheme.cardElevated,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: AppTheme.borderStrong),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Animated sequential transform steps
          AnimatedBuilder(
            animation: widget.progress,
            builder: (_, __) {
              return Wrap(
                spacing: 6,
                runSpacing: 8,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  for (int i = 0; i < widget.chain.steps.length; i++) ...[
                    _AnimatedStepPill(
                      step: widget.chain.steps[i],
                      index: i,
                      total: widget.chain.steps.length,
                      progress: widget.progress.value,
                    ),
                    if (i < widget.chain.steps.length - 1)
                      const Icon(
                        Icons.arrow_forward_rounded,
                        size: 14,
                        color: AppTheme.textMuted,
                      ),
                  ],
                  const Icon(
                    Icons.arrow_forward_rounded,
                    size: 14,
                    color: AppTheme.successGreen,
                  ),
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
                    decoration: BoxDecoration(
                      color: confColor.withValues(alpha: 0.14),
                      borderRadius: BorderRadius.circular(20),
                      border: Border.all(color: confColor.withValues(alpha: 0.4)),
                    ),
                    child: Text(
                      '${(widget.chain.finalScore * 100).round()}% score',
                      style: AppTheme.monoStyle.copyWith(
                        color: confColor,
                        fontSize: 10.5,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                ],
              );
            },
          ),
          const SizedBox(height: 10),
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: SelectableText(
                  widget.chain.plaintext,
                  style: AppTheme.monoStyle.copyWith(
                    color: AppTheme.textPrimary,
                    fontSize: 13,
                    height: 1.5,
                  ),
                ),
              ),
              const SizedBox(width: 8),
              IconButton(
                onPressed: _copy,
                tooltip: 'Copy chain output',
                icon: Icon(
                  _copied ? Icons.check_rounded : Icons.copy_rounded,
                  size: 16,
                  color: _copied ? AppTheme.successGreen : AppTheme.textSecondary,
                ),
                constraints: const BoxConstraints(minWidth: 32, minHeight: 32),
                padding: EdgeInsets.zero,
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _AnimatedStepPill extends StatelessWidget {
  final MultilayerStep step;
  final int index;
  final int total;
  final double progress;

  const _AnimatedStepPill({
    required this.step,
    required this.index,
    required this.total,
    required this.progress,
  });

  @override
  Widget build(BuildContext context) {
    final start = (index / (total + 1)) * 0.7;
    final localT = ((progress - start) / 0.35).clamp(0.0, 1.0);

    return Opacity(
      opacity: localT,
      child: Transform.translate(
        offset: Offset((1 - localT) * -10, 0),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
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
              Text(
                step.transform.toUpperCase(),
                style: const TextStyle(
                  color: AppTheme.cyanBright,
                  fontSize: 10.5,
                  fontWeight: FontWeight.w800,
                ),
              ),
              if (step.keyDisplay.isNotEmpty &&
                  step.keyDisplay.toLowerCase() != step.transform.toLowerCase()) ...[
                const SizedBox(width: 5),
                Text(
                  '(${step.keyDisplay})',
                  style: AppTheme.monoStyle.copyWith(
                    color: AppTheme.textSecondary,
                    fontSize: 10,
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}
