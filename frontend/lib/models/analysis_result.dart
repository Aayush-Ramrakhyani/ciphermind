/*
 * CipherMind analysis data models.
 */

class CipherCandidate {
  final String cipherType;
  final String plaintext;
  final dynamic key;
  final String confidence;
  final double languageScore;
  final String explanation;
  final Map<String, dynamic> metadata;

  const CipherCandidate({
    required this.cipherType,
    required this.plaintext,
    required this.key,
    required this.confidence,
    required this.languageScore,
    required this.explanation,
    this.metadata = const {},
  });

  factory CipherCandidate.fromJson(Map<String, dynamic> json) => CipherCandidate(
        cipherType: json['cipher_type'] as String? ?? 'unknown',
        plaintext: json['plaintext'] as String? ?? '',
        key: json['key'],
        confidence: json['confidence'] as String? ?? 'none',
        languageScore: (json['language_score'] as num?)?.toDouble() ?? 0.0,
        explanation: json['explanation'] as String? ?? '',
        metadata: json['metadata'] is Map
            ? Map<String, dynamic>.from(json['metadata'] as Map)
            : const {},
      );

  /// Formats key neatly for display across integer shifts, maps, and strings.
  String get formattedKey {
    if (key == null) return '';
    if (key is Map) {
      final m = key as Map;
      if (m.containsKey('a') && m.containsKey('b')) {
        return 'a=${m['a']}, b=${m['b']}';
      }
      if (m.containsKey('cols') && m.containsKey('order')) {
        return '${m['cols']} cols ${m['order']}';
      }
      return m.entries.map((e) => '${e.key}→${e.value}').take(8).join(', ');
    }
    final raw = key.toString().trim();
    if (raw.startsWith('{') && raw.length > 48) {
      return '26-letter substitution map';
    }
    return raw;
  }

  String get confidenceEmoji {
    switch (confidence) {
      case 'high':
        return '✅';
      case 'likely':
        return '🔵';
      case 'possible':
        return '🟡';
      default:
        return '⚪';
    }
  }
}

class MultilayerStep {
  final String transform;
  final String keyDisplay;
  final String outputPreview;
  final double score;

  const MultilayerStep({
    required this.transform,
    required this.keyDisplay,
    required this.outputPreview,
    required this.score,
  });

  factory MultilayerStep.fromJson(Map<String, dynamic> json) => MultilayerStep(
        transform: json['transform'] as String? ?? '',
        keyDisplay: json['key']?.toString() ?? '',
        outputPreview: json['output_preview'] as String? ?? '',
        score: (json['score'] as num?)?.toDouble() ?? 0.0,
      );
}

class MultilayerChain {
  final List<MultilayerStep> steps;
  final double finalScore;
  final String confidence;
  final String plaintext;

  const MultilayerChain({
    required this.steps,
    required this.finalScore,
    required this.confidence,
    required this.plaintext,
  });

  factory MultilayerChain.fromJson(Map<String, dynamic> json) => MultilayerChain(
        steps: (json['steps'] as List<dynamic>? ?? [])
            .whereType<Map>()
            .map((e) => MultilayerStep.fromJson(Map<String, dynamic>.from(e)))
            .toList(),
        finalScore: (json['final_score'] as num?)?.toDouble() ?? 0.0,
        confidence: json['confidence'] as String? ?? 'none',
        plaintext: json['plaintext'] as String? ?? '',
      );
}

class AnalysisResult {
  final String ciphertext;
  final List<CipherCandidate> candidates;
  final List<String> detectedEncodings;
  final Map<String, dynamic> statisticalSummary;
  final List<dynamic> multilayerChains;
  final String? aiExplanation;
  final int processingTimeMs;

  const AnalysisResult({
    required this.ciphertext,
    required this.candidates,
    required this.detectedEncodings,
    required this.statisticalSummary,
    required this.multilayerChains,
    this.aiExplanation,
    required this.processingTimeMs,
  });

  factory AnalysisResult.fromJson(Map<String, dynamic> json) => AnalysisResult(
        ciphertext: json['ciphertext'] as String? ?? '',
        candidates: (json['candidates'] as List<dynamic>? ?? [])
            .whereType<Map>()
            .map((e) => CipherCandidate.fromJson(Map<String, dynamic>.from(e)))
            .toList(),
        detectedEncodings: (json['detected_encodings'] as List<dynamic>? ?? [])
            .map((e) => e.toString())
            .toList(),
        statisticalSummary: json['statistical_summary'] is Map
            ? Map<String, dynamic>.from(json['statistical_summary'] as Map)
            : const {},
        multilayerChains: (json['multilayer_chains'] as List<dynamic>?) ?? [],
        aiExplanation: json['ai_explanation'] as String?,
        processingTimeMs: (json['processing_time_ms'] as num?)?.toInt() ?? 0,
      );

  List<MultilayerChain> get parsedChains => multilayerChains
      .whereType<Map>()
      .map((e) => MultilayerChain.fromJson(Map<String, dynamic>.from(e)))
      .toList();

  /// Returns a synthetic CipherCandidate when a multi-layer chain strictly beats
  /// the best single-layer candidate (e.g. Base64 -> Caesar).
  CipherCandidate? get promotedMultilayerCandidate {
    final chains = parsedChains;
    if (chains.isEmpty) return null;
    final bestChain = chains.first;
    final topSingleScore = candidates.isNotEmpty ? candidates.first.languageScore : 0.0;
    if (bestChain.plaintext.isEmpty || bestChain.finalScore <= topSingleScore + 0.05) {
      return null;
    }
    final stepNames = bestChain.steps.map((s) => s.transform.toUpperCase()).join(' → ');
    final stepKeys = bestChain.steps
        .map((s) => '${s.transform}(${s.keyDisplay})')
        .join(' → ');
    return CipherCandidate(
      cipherType: stepNames,
      plaintext: bestChain.plaintext,
      key: stepKeys,
      confidence: bestChain.confidence,
      languageScore: bestChain.finalScore,
      explanation:
          'Multi-layer DFS uncovered a ${bestChain.steps.length}-stage chain ($stepKeys) scoring ${(bestChain.finalScore * 100).round()}% English match.',
      metadata: const {'multilayer': true},
    );
  }
}

class AnalysisJob {
  final String id;
  final String ciphertextPreview;
  final String status;
  final DateTime createdAt;
  final AnalysisResult? result;

  const AnalysisJob({
    required this.id,
    required this.ciphertextPreview,
    required this.status,
    required this.createdAt,
    this.result,
  });

  factory AnalysisJob.fromJson(Map<String, dynamic> json) => AnalysisJob(
        id: json['id'] as String,
        ciphertextPreview: json['ciphertext_preview'] as String? ?? '',
        status: json['status'] as String,
        createdAt: DateTime.parse(json['created_at'] as String),
        result: json['result'] is Map
            ? AnalysisResult.fromJson(Map<String, dynamic>.from(json['result'] as Map))
            : null,
      );

  bool get isDone => status == 'done';
  bool get isFailed => status == 'failed';
  bool get isPending => status == 'pending' || status == 'running';
}
