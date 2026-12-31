import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:quick_board_core/quick_board_core.dart';
import '../ads/score_reveal_ad.dart';
import '../l10n/app_localizations.dart';
import '../models/player_score.dart';
import '../models/skulking_state.dart';
import '../notifiers/skulking_notifier.dart';
import '../widgets/round_pips.dart';
import '../widgets/score_input_table.dart';
import '../widgets/scoreboard_table.dart';
import '../widgets/tricks_sum_indicator.dart';

class GameScreen extends ConsumerStatefulWidget {
  const GameScreen({super.key});

  @override
  ConsumerState<GameScreen> createState() => _GameScreenState();
}

class _GameScreenState extends ConsumerState<GameScreen> {
  bool _isShowingAd = false;

  @override
  void initState() {
    super.initState();
    ref.read(scoreRevealAdProvider).preload();
  }

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(skulkingProvider);
    final revealAd = ref.watch(scoreRevealAdProvider);
    final notifier = ref.read(skulkingProvider.notifier);
    final l = AppLocalizations.of(context)!;
    if (state.players.isEmpty) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) context.go('/');
      });
      return const SizedBox.shrink();
    }
    final r = state.currentRound;
    final isOnLatest = r == state.maxVisitedRound;
    final canAdvance = state.isSumValid && isOnLatest && r < kMaxRounds;

    final savedScores = <int, PlayerScore?>{
      for (var i = 0; i < state.players.length; i++) i: state.scores[i]?[r],
    };

    final totals = List.generate(state.players.length, state.totalScore);

    return Scaffold(
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            Card(
              color: AppColors.card,
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Row(
                      children: [
                        Text('$r / $kMaxRounds', style: AppTextStyles.heading),
                        const Spacer(),
                        IconButton(
                          onPressed: r > 1
                              ? () => notifier.goToRound(r - 1)
                              : null,
                          icon: const Icon(Icons.arrow_back_ios),
                          color: AppColors.gold,
                        ),
                        IconButton(
                          onPressed: r < state.maxVisitedRound
                              ? () => notifier.goToRound(r + 1)
                              : null,
                          icon: const Icon(Icons.arrow_forward_ios),
                          color: AppColors.gold,
                        ),
                      ],
                    ),
                    const SizedBox(height: 12),
                    RoundPips(
                      currentRound: r,
                      maxVisitedRound: state.maxVisitedRound,
                      hasDoneRound: (round) =>
                          state.scores.values.any((m) => m.containsKey(round)),
                      onTap: notifier.goToRound,
                    ),
                    const SizedBox(height: 16),
                    ScoreInputTable(
                      players: state.players,
                      currentRound: r,
                      savedScores: savedScores,
                      onScoreChanged: (i, score) =>
                          notifier.updateScore(i, r, score),
                    ),
                    const SizedBox(height: 12),
                    TricksSumIndicator(sum: state.actualWinsSum(), round: r),
                    const SizedBox(height: 16),
                    Wrap(
                      alignment: WrapAlignment.end,
                      spacing: 12,
                      runSpacing: 12,
                      children: [
                        if (canAdvance)
                          AppButton(
                            label: l.nextRound,
                            onPressed: notifier.advanceRound,
                          ),
                        AppButton(
                          label: _isShowingAd ? l.adLoading : l.endGame,
                          variant: AppButtonVariant.danger,
                          isEnabled: !_isShowingAd,
                          onPressed: () => _revealScores(revealAd, l),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 16),
            Card(
              color: AppColors.card,
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(l.cumulativeScore, style: AppTextStyles.subheading),
                    const SizedBox(height: 12),
                    ScoreboardTable(
                      players: state.players,
                      scores: state.scores,
                      currentRound: r,
                      totalScores: totals,
                      hideTotals: revealAd.isEnabled,
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _revealScores(ScoreRevealAd revealAd, AppLocalizations l) async {
    if (_isShowingAd) return;
    if (!revealAd.isEnabled) {
      context.go('/result');
      return;
    }

    setState(() => _isShowingAd = true);
    ScoreRevealOutcome outcome;
    try {
      outcome = await revealAd.show();
    } catch (error) {
      debugPrint('[AdMob] 리워드 표시 오류: $error');
      outcome = ScoreRevealOutcome.unavailable;
    }
    if (!mounted) return;
    setState(() => _isShowingAd = false);

    switch (outcome) {
      case ScoreRevealOutcome.rewarded:
      case ScoreRevealOutcome.unavailable:
        context.go('/result');
      case ScoreRevealOutcome.dismissed:
        ScaffoldMessenger.of(context)
          ..hideCurrentSnackBar()
          ..showSnackBar(SnackBar(content: Text(l.adNotCompleted)));
    }
  }
}
