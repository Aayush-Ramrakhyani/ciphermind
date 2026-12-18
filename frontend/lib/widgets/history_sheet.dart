/*
 * Analysis history sheet combining instant local playground history
 * and authenticated server-side analysis jobs.
 */

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import '../core/api_client.dart';
import '../core/theme.dart';
import '../models/analysis_result.dart';
import '../providers/session_provider.dart';
import 'auth_sheet.dart';

typedef OnOpenInlineResult = void Function(Map<String, dynamic> result);
typedef OnOpenJobId = void Function(String jobId);

Future<void> showHistorySheet(
  BuildContext context, {
  required OnOpenInlineResult onOpenInline,
  required OnOpenJobId onOpenJob,
}) {
  return showModalBottomSheet(
    context: context,
    isScrollControlled: true,
    backgroundColor: Colors.transparent,
    builder: (_) => _HistorySheet(
      onOpenInline: onOpenInline,
      onOpenJob: onOpenJob,
    ),
  );
}

class _HistorySheet extends ConsumerStatefulWidget {
  final OnOpenInlineResult onOpenInline;
  final OnOpenJobId onOpenJob;

  const _HistorySheet({
    required this.onOpenInline,
    required this.onOpenJob,
  });

  @override
  ConsumerState<_HistorySheet> createState() => _HistorySheetState();
}

class _HistorySheetState extends ConsumerState<_HistorySheet> {
  List<AnalysisJob> _cloudJobs = const [];
  bool _loadingCloud = false;
  String? _cloudError;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _loadCloud());
  }

  Future<void> _loadCloud() async {
    final auth = ref.read(authStateProvider);
    if (!auth.isAuthenticated) return;
    setState(() {
      _loadingCloud = true;
      _cloudError = null;
    });
    try {
      final list = await ref.read(apiClientProvider).listAnalysisJobs();
      if (!mounted) return;
      setState(() {
        _cloudJobs = list
            .whereType<Map>()
            .map((e) => AnalysisJob.fromJson(Map<String, dynamic>.from(e)))
            .toList();
      });
    } catch (e) {
      if (mounted) setState(() => _cloudError = ApiClient.formatError(e));
    } finally {
      if (mounted) setState(() => _loadingCloud = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final localHistory = ref.watch(localHistoryProvider);
    final auth = ref.watch(authStateProvider);

    return Align(
      alignment: Alignment.bottomCenter,
      heightFactor: 1.0,
      child: ConstrainedBox(
        constraints: BoxConstraints(
          maxWidth: 580,
          maxHeight: MediaQuery.of(context).size.height * 0.78,
        ),
        child: Container(
          margin: const EdgeInsets.all(16),
          padding: const EdgeInsets.all(20),
          decoration: AppTheme.glassPanel(
            color: AppTheme.surface,
            borderColor: AppTheme.borderStrong,
            radius: 20,
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  const Icon(Icons.history_rounded, color: AppTheme.primaryCyan, size: 20),
                  const SizedBox(width: 10),
                  const Text(
                    'Analysis History',
                    style: TextStyle(
                      color: AppTheme.textPrimary,
                      fontSize: 16,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const Spacer(),
                  if (localHistory.isNotEmpty)
                    TextButton(
                      onPressed: () => ref.read(localHistoryProvider.notifier).clear(),
                      child: const Text(
                        'Clear session',
                        style: TextStyle(color: AppTheme.textMuted, fontSize: 12),
                      ),
                    ),
                  IconButton(
                    onPressed: () => Navigator.pop(context),
                    icon: const Icon(Icons.close, color: AppTheme.textMuted),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              Flexible(
                child: ListView(
                  shrinkWrap: true,
                  children: [
                    if (localHistory.isNotEmpty) ...[
                      const _SectionLabel('THIS SESSION (PLAYGROUND)'),
                      const SizedBox(height: 8),
                      ...localHistory.map((entry) {
                        final res = entry.parsed;
                        final top = res.promotedMultilayerCandidate ??
                            res.candidates.firstOrNull;
                        final timeStr = DateFormat.Hm().format(entry.timestamp);
                        return _HistoryTile(
                          preview: entry.ciphertext,
                          subtitle: top != null
                              ? '${AppTheme.friendlyCipherName(top.cipherType)} · ${(top.languageScore * 100).round()}% · $timeStr'
                              : 'No candidates · $timeStr',
                          badgeColor: top != null
                              ? AppTheme.confidenceColor(top.confidence)
                              : AppTheme.textMuted,
                          badgeText: top?.confidence.toUpperCase() ?? 'NONE',
                          onTap: () {
                            Navigator.pop(context);
                            widget.onOpenInline(entry.rawResult);
                          },
                        );
                      }),
                      const SizedBox(height: 16),
                    ],
                    const _SectionLabel('CLOUD JOBS'),
                    const SizedBox(height: 8),
                    if (!auth.isAuthenticated)
                      Container(
                        padding: const EdgeInsets.all(14),
                        decoration: BoxDecoration(
                          color: AppTheme.cardElevated,
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(color: AppTheme.border),
                        ),
                        child: Row(
                          children: [
                            const Expanded(
                              child: Text(
                                'Sign in to sync deep analysis jobs across sessions.',
                                style: TextStyle(
                                  color: AppTheme.textSecondary,
                                  fontSize: 12.5,
                                ),
                              ),
                            ),
                            const SizedBox(width: 12),
                            TextButton(
                              onPressed: () {
                                Navigator.pop(context);
                                showAuthSheet(context);
                              },
                              child: const Text('Sign In'),
                            ),
                          ],
                        ),
                      )
                    else if (_loadingCloud)
                      const Padding(
                        padding: EdgeInsets.symmetric(vertical: 20),
                        child: Center(
                          child: CircularProgressIndicator(
                            strokeWidth: 2,
                            color: AppTheme.primaryCyan,
                          ),
                        ),
                      )
                    else if (_cloudError != null)
                      Text(
                        _cloudError!,
                        style: const TextStyle(color: AppTheme.errorRed, fontSize: 12),
                      )
                    else if (_cloudJobs.isEmpty)
                      const Text(
                        'No cloud analysis jobs yet.',
                        style: TextStyle(color: AppTheme.textMuted, fontSize: 12.5),
                      )
                    else
                      ..._cloudJobs.map((job) {
                        final dateStr = DateFormat.MMMd().add_Hm().format(job.createdAt.toLocal());
                        final color = job.isDone
                            ? AppTheme.successGreen
                            : (job.isFailed ? AppTheme.errorRed : AppTheme.primaryCyan);
                        return _HistoryTile(
                          preview: job.ciphertextPreview,
                          subtitle: 'Job ${job.status.toUpperCase()} · $dateStr',
                          badgeColor: color,
                          badgeText: job.status.toUpperCase(),
                          onTap: () {
                            Navigator.pop(context);
                            widget.onOpenJob(job.id);
                          },
                        );
                      }),
                    if (localHistory.isEmpty && !auth.isAuthenticated)
                      const Padding(
                        padding: EdgeInsets.only(top: 14),
                        child: Text(
                          'Run any decryption on the home screen to see it here.',
                          style: TextStyle(color: AppTheme.textMuted, fontSize: 12),
                        ),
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

class _SectionLabel extends StatelessWidget {
  final String text;
  const _SectionLabel(this.text);

  @override
  Widget build(BuildContext context) {
    return Text(
      text,
      style: const TextStyle(
        color: AppTheme.textMuted,
        fontSize: 10,
        fontWeight: FontWeight.w800,
        letterSpacing: 1.4,
      ),
    );
  }
}

class _HistoryTile extends StatelessWidget {
  final String preview;
  final String subtitle;
  final Color badgeColor;
  final String badgeText;
  final VoidCallback onTap;

  const _HistoryTile({
    required this.preview,
    required this.subtitle,
    required this.badgeColor,
    required this.badgeText,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Material(
        color: AppTheme.cardElevated,
        borderRadius: BorderRadius.circular(12),
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(12),
          child: Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: AppTheme.border),
            ),
            child: Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        preview.replaceAll('\n', ' '),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: AppTheme.monoStyle.copyWith(
                          color: AppTheme.textPrimary,
                          fontSize: 12.5,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        subtitle,
                        style: const TextStyle(
                          color: AppTheme.textSecondary,
                          fontSize: 11,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 10),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                  decoration: BoxDecoration(
                    color: badgeColor.withValues(alpha: 0.12),
                    borderRadius: BorderRadius.circular(6),
                    border: Border.all(color: badgeColor.withValues(alpha: 0.35)),
                  ),
                  child: Text(
                    badgeText,
                    style: TextStyle(
                      color: badgeColor,
                      fontSize: 9.5,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
