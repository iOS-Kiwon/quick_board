import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../ads/score_reveal_ad.dart';
import '../l10n/app_localizations.dart';
import '../models/yacht_category.dart';
import '../models/yacht_state.dart';
import '../notifiers/yacht_notifier.dart';
import '../theme/yacht_colors.dart';
import '../theme/yacht_responsive.dart';
import '../theme/yacht_text_styles.dart';
import '../widgets/score_sheet_table.dart';
import '../widgets/score_input_bottom_sheet.dart';
import '../widgets/yacht_button.dart';

class ScoreScreen extends ConsumerStatefulWidget {
  const ScoreScreen({super.key});

  @override
  ConsumerState<ScoreScreen> createState() => _ScoreScreenState();
}

class _ScoreScreenState extends ConsumerState<ScoreScreen> {
  bool _isShowingAd = false;

  @override
  void initState() {
    super.initState();
    ref.read(scoreRevealAdProvider).preload();
  }

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context)!;
    final scale = YachtResponsive.scale(context);
    final state = ref.watch(yachtProvider);
    final revealAd = ref.watch(scoreRevealAdProvider);

    if (state.players.isEmpty) {
      WidgetsBinding.instance.addPostFrameCallback((_) => context.go('/'));
      return const SizedBox.shrink();
    }

    return Scaffold(
      backgroundColor: YachtColors.background,
      appBar: AppBar(
        title: Text(
          l.appName,
          style: YachtTextStyles.heading.copyWith(fontSize: 22 * scale),
        ),
        backgroundColor: YachtColors.background,
        elevation: 0,
      ),
      body: SafeArea(
        top: false,
        child: Column(
          children: [
            Expanded(
              child: ScoreSheetTable(
                state: state,
                onCategoryTap: (playerIndex, category) =>
                    _openScoreInput(context, state, playerIndex, category, l),
              ),
            ),
            Padding(
              padding: EdgeInsets.fromLTRB(
                16 * scale,
                16 * scale,
                16 * scale,
                10,
              ),
              child: YachtButton(
                label: _isShowingAd
                    ? l.adLoading
                    : (revealAd.isEnabled ? l.endGameWithAd : l.endGame),
                onPressed: _isShowingAd ? null : () => _revealScores(revealAd, l),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _revealScores(ScoreRevealAd revealAd, AppLocalizations l) async {
    if (!revealAd.isEnabled) {
      context.go('/result');
      return;
    }

    setState(() => _isShowingAd = true);
    final outcome = await revealAd.show();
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

  int _countFilled(YachtState state) {
    int count = 0;
    for (int i = 0; i < state.players.length; i++) {
      count += (state.scores[i]?.length ?? 0);
    }
    return count;
  }

  void _openScoreInput(
    BuildContext context,
    YachtState state,
    int playerIndex,
    YachtCategory category,
    AppLocalizations l,
  ) {
    final categoryName = _categoryName(category, l);
    final currentScore = state.scores[playerIndex]?[category];

    ScoreInputBottomSheet.show(
      context: context,
      category: category,
      categoryName: '${state.players[playerIndex]} - $categoryName',
      currentScore: currentScore,
      onConfirm: (score) {
        ref
            .read(yachtProvider.notifier)
            .enterScore(playerIndex, category, score);
      },
    );
  }

  String _categoryName(YachtCategory cat, AppLocalizations l) => switch (cat) {
    YachtCategory.aces => l.catAces,
    YachtCategory.duals => l.catDuals,
    YachtCategory.triples => l.catTriples,
    YachtCategory.quads => l.catQuads,
    YachtCategory.penta => l.catPenta,
    YachtCategory.hexa => l.catHexa,
    YachtCategory.choice => l.catChoice,
    YachtCategory.poker => l.catPoker,
    YachtCategory.fullHouse => l.catFullHouse,
    YachtCategory.smallStraight => l.catSmallStraight,
    YachtCategory.largeStraight => l.catLargeStraight,
    YachtCategory.yacht => l.catYacht,
  };
}
