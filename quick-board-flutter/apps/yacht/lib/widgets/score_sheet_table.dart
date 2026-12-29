import 'package:flutter/material.dart';
import '../models/yacht_category.dart';
import '../models/yacht_state.dart';
import '../theme/yacht_colors.dart';
import '../theme/yacht_responsive.dart';
import '../theme/yacht_text_styles.dart';
import '../l10n/app_localizations.dart';

class ScoreSheetTable extends StatelessWidget {
  const ScoreSheetTable({
    super.key,
    required this.state,
    required this.onCategoryTap,
  });

  final YachtState state;
  final void Function(int playerIndex, YachtCategory category) onCategoryTap;

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context)!;
    final players = state.players;
    final scale = YachtResponsive.scale(context);
    final categoryColWidth = 120 * scale;
    final playerColWidth = 70 * scale;
    final rowHeight = 44 * scale;

    final rows = [
      _headerRow(
        players,
        l,
        categoryColWidth,
        playerColWidth,
        rowHeight,
        scale,
      ),
      ...YachtCategory.values
          .where((c) => c.isUpper)
          .map(
            (cat) => _categoryRow(
              cat,
              players,
              l,
              context,
              categoryColWidth,
              playerColWidth,
              rowHeight,
              scale,
            ),
          ),
      _autoRow(
        l.upperSubtotal,
        players,
        (i) => state.upperSubtotal(i).toString(),
        categoryColWidth: categoryColWidth,
        playerColWidth: playerColWidth,
        rowHeight: rowHeight,
        scale: scale,
        isSubtotal: true,
      ),
      _autoRow(
        l.bonusLabel,
        players,
        (i) {
          final b = state.bonus(i);
          return b > 0 ? '+$b' : '0';
        },
        categoryColWidth: categoryColWidth,
        playerColWidth: playerColWidth,
        rowHeight: rowHeight,
        scale: scale,
        isBonus: true,
      ),
      const Divider(height: 1, thickness: 1, color: YachtColors.border),
      ...YachtCategory.values
          .where((c) => !c.isUpper)
          .map(
            (cat) => _categoryRow(
              cat,
              players,
              l,
              context,
              categoryColWidth,
              playerColWidth,
              rowHeight,
              scale,
            ),
          ),
    ];

    return SingleChildScrollView(
      scrollDirection: Axis.vertical,
      child: LayoutBuilder(
        builder: (context, constraints) => SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: ConstrainedBox(
            constraints: BoxConstraints(minWidth: constraints.maxWidth),
            child: Center(
              child: Column(mainAxisSize: MainAxisSize.min, children: rows),
            ),
          ),
        ),
      ),
    );
  }

  Widget _headerRow(
    List<String> players,
    AppLocalizations l,
    double categoryColWidth,
    double playerColWidth,
    double rowHeight,
    double scale,
  ) {
    return Container(
      color: YachtColors.card,
      child: Row(
        children: [
          _cell(
            l.headerCategory,
            width: categoryColWidth,
            height: rowHeight,
            style: YachtTextStyles.tableHeader,
            scale: scale,
          ),
          ...players.map(
            (name) => _cell(
              name,
              width: playerColWidth,
              height: rowHeight,
              style: YachtTextStyles.tableHeader,
              scale: scale,
              overflow: true,
            ),
          ),
        ],
      ),
    );
  }

  Widget _categoryRow(
    YachtCategory cat,
    List<String> players,
    AppLocalizations l,
    BuildContext context,
    double categoryColWidth,
    double playerColWidth,
    double rowHeight,
    double scale,
  ) {
    return Container(
      decoration: const BoxDecoration(
        border: Border(
          bottom: BorderSide(color: YachtColors.border, width: 0.5),
        ),
      ),
      child: Row(
        children: [
          _cell(
            _categoryName(cat, l),
            width: categoryColWidth,
            height: rowHeight,
            style: YachtTextStyles.categoryName,
            scale: scale,
          ),
          ...List.generate(players.length, (i) {
            final score = state.scores[i]?[cat];
            return GestureDetector(
              onTap: () => onCategoryTap(i, cat),
              child: _scoreCell(score, playerColWidth, rowHeight, scale),
            );
          }),
        ],
      ),
    );
  }

  Widget _autoRow(
    String label,
    List<String> players,
    String Function(int) getValue, {
    required double categoryColWidth,
    required double playerColWidth,
    required double rowHeight,
    required double scale,
    bool isSubtotal = false,
    bool isBonus = false,
  }) {
    Color bg = YachtColors.background;
    TextStyle style = YachtTextStyles.body;

    if (isSubtotal) {
      bg = const Color(0xFF1A1414);
      style = YachtTextStyles.bodyDim;
    } else if (isBonus) {
      bg = const Color(0xFF1A1500);
      style = YachtTextStyles.bonus;
    }

    return Container(
      color: bg,
      child: Row(
        children: [
          _cell(
            label,
            width: categoryColWidth,
            height: rowHeight,
            style: style,
            scale: scale,
          ),
          ...List.generate(players.length, (i) {
            return _cell(
              getValue(i),
              width: playerColWidth,
              height: rowHeight,
              style: style,
              scale: scale,
            );
          }),
        ],
      ),
    );
  }

  Widget _scoreCell(
    int? score,
    double playerColWidth,
    double rowHeight,
    double scale,
  ) {
    return SizedBox(
      width: playerColWidth,
      height: rowHeight,
      child: Padding(
        padding: EdgeInsets.symmetric(
          horizontal: 6 * scale,
          vertical: 8 * scale,
        ),
        child: Container(
          decoration: BoxDecoration(
            color: YachtColors.card,
            borderRadius: BorderRadius.circular(6),
            border: Border.all(color: YachtColors.border),
          ),
          alignment: Alignment.center,
          child: score == null
              ? Text(
                  '—',
                  style: YachtTextStyles.bodyDim.copyWith(fontSize: 14 * scale),
                )
              : Text(
                  '$score',
                  style: YachtTextStyles.score.copyWith(fontSize: 15 * scale),
                ),
        ),
      ),
    );
  }

  Widget _cell(
    String text, {
    required double width,
    required double height,
    required TextStyle style,
    required double scale,
    bool overflow = false,
  }) {
    return SizedBox(
      width: width,
      height: height,
      child: Padding(
        padding: EdgeInsets.symmetric(horizontal: 8 * scale),
        child: Align(
          alignment: Alignment.centerLeft,
          child: Text(
            text,
            style: style.copyWith(fontSize: (style.fontSize ?? 14) * scale),
            overflow: overflow ? TextOverflow.ellipsis : null,
            maxLines: 1,
          ),
        ),
      ),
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
