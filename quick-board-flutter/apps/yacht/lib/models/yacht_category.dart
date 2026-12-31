enum YachtCategory {
  aces,
  duals,
  triples,
  quads,
  penta,
  hexa,
  choice,
  poker,
  fullHouse,
  smallStraight,
  largeStraight,
  yacht,
}

extension YachtCategoryX on YachtCategory {
  bool get isUpper => index < 6;

  int get maxScore => switch (this) {
    YachtCategory.aces => 5,
    YachtCategory.duals => 10,
    YachtCategory.triples => 15,
    YachtCategory.quads => 20,
    YachtCategory.penta => 25,
    YachtCategory.hexa => 30,
    YachtCategory.choice => 30,
    YachtCategory.poker => 24,
    YachtCategory.fullHouse => 28,
    YachtCategory.smallStraight => 15,
    YachtCategory.largeStraight => 30,
    YachtCategory.yacht => 50,
  };

  List<int>? get scoreOptions => switch (this) {
    YachtCategory.aces => [0, 1, 2, 3, 4, 5],
    YachtCategory.duals => [0, 2, 4, 6, 8, 10],
    YachtCategory.triples => [0, 3, 6, 9, 12, 15],
    YachtCategory.quads => [0, 4, 8, 12, 16, 20],
    YachtCategory.penta => [0, 5, 10, 15, 20, 25],
    YachtCategory.hexa => [0, 6, 12, 18, 24, 30],
    YachtCategory.poker => [0, 4, 8, 12, 16, 20, 24],
    _ => null,
  };

  int? get fixedScore => switch (this) {
    YachtCategory.smallStraight => 15,
    YachtCategory.largeStraight => 30,
    YachtCategory.yacht => 50,
    _ => null,
  };
}
