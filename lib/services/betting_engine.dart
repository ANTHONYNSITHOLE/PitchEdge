class BettingEngine {
  /// Calculates the recommended stake using the Fractional Kelly Criterion.
  ///
  /// [bankroll] - The user's current total money.
  /// [odds] - The decimal odds offered by the bookmaker (e.g., 2.10).
  /// [aiProbability] - The AI's calculated chance of winning (e.g., 0.55 for 55%).
  /// [riskProfile] - 'Conservative' (Quarter Kelly), 'Balanced' (Half Kelly), 'Aggressive' (Full Kelly).
  static double calculateStake({
    required double bankroll,
    required double odds,
    required double aiProbability,
    required String riskProfile,
  }) {
    // 1. Calculate the Edge
    // Implied probability of the bookmaker's odds
    final marketProbability = 1 / odds;
    final edge = aiProbability - marketProbability;

    // If there is no edge, recommend R0
    if (edge <= 0) return 0.0;

    // 2. Kelly Formula: f* = (bp - q) / b
    // where: b = odds - 1, p = aiProbability, q = 1 - p
    final b = odds - 1;
    final p = aiProbability;
    final q = 1 - p;

    final fullKelly = (b * p - q) / b;

    // 3. Apply Risk Profile Fraction
    double fraction = 0.5; // Default to Half Kelly (Balanced)
    if (riskProfile == 'Conservative') fraction = 0.25;
    if (riskProfile == 'Aggressive') fraction = 1.0;

    final recommendedFraction = fullKelly * fraction;

    // 4. Apply a hard cap (Never bet more than 10% of bankroll on one match)
    final maxStake = bankroll * 0.10;
    final calculatedStake = bankroll * recommendedFraction;

    return calculatedStake > maxStake ? maxStake : calculatedStake;
  }
}
