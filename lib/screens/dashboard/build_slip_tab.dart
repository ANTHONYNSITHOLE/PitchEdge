import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../core/theme/app_colors.dart';
import '../../widgets/pitch_edge_logo.dart';

class BuildSlipTab extends StatefulWidget {
  final Function(List<Map<String, dynamic>>) onSlipGenerated;

  const BuildSlipTab({super.key, required this.onSlipGenerated});

  @override
  State<BuildSlipTab> createState() => _BuildSlipTabState();
}

class _BuildSlipTabState extends State<BuildSlipTab> {
  static const double kFixedPickOdds = 1.15;
  static const int kHistoryLimit = 15;
  static const int kSlipVariationsPerMarket = 4;

  final _oddsController = TextEditingController();
  bool _isGenerating = false;
  bool _isLoadingMatches = true;
  List<Map<String, dynamic>> _liveMatches = [];
  String _selectedLeague = 'All';
  List<String> _leagues = ['All'];

  @override
  void initState() {
    super.initState();
    _oddsController.text = kFixedPickOdds.toStringAsFixed(2);
    _fetchLiveMatches();
  }

  @override
  void dispose() {
    _oddsController.dispose();
    super.dispose();
  }

  Future<void> _fetchLiveMatches() async {
    setState(() => _isLoadingMatches = true);
    try {
      final now = DateTime.now().toUtc();
      final from = now.subtract(const Duration(hours: 3)).toIso8601String();
      final to = now.add(const Duration(days: 2)).toIso8601String();

      final response = await Supabase.instance.client
          .from('fixtures')
          .select()
          .gte('match_date', from)
          .lte('match_date', to)
          .order('match_date', ascending: true);

      final matches = List<Map<String, dynamic>>.from(response);
      final leagueSet = <String>{'All'};
      for (final m in matches) {
        final l = (m['league_name'] ?? '').toString().trim();
        if (l.isNotEmpty) leagueSet.add(l);
      }

      if (!mounted) return;
      setState(() {
        _liveMatches = matches;
        _leagues = leagueSet.toList();
        if (!_leagues.contains(_selectedLeague)) _selectedLeague = 'All';
        _isLoadingMatches = false;
      });
    } catch (e) {
      debugPrint('Error fetching matches: $e');
      if (mounted) setState(() => _isLoadingMatches = false);
    }
  }

  List<Map<String, dynamic>> get _filteredMatches {
    if (_selectedLeague == 'All') return _liveMatches;
    return _liveMatches
        .where((m) => m['league_name'] == _selectedLeague)
        .toList();
  }

  String _matchKey(Map<String, dynamic> m) =>
      (m['id'] ?? m['api_fixture_id'] ?? '${m['home_team']}__${m['away_team']}')
          .toString();

  String _safe(String? s) => (s ?? '').replaceAll('"', '\\"');

  Future<List<Map<String, dynamic>>> _fetchTeamHistory(String team) async {
    if (team.trim().isEmpty) return [];
    final t = _safe(team);
    final response = await Supabase.instance.client
        .from('match_history')
        .select()
        .or('home_team.eq."$t",away_team.eq."$t"')
        .order('match_date', ascending: false)
        .limit(kHistoryLimit);
    return List<Map<String, dynamic>>.from(response);
  }

  int? _firstInt(Map<String, dynamic> g, List<String> keys) {
    for (final k in keys) {
      final v = g[k];
      if (v is num) return v.toInt();
      if (v is String) {
        final p = int.tryParse(v);
        if (p != null) return p;
      }
    }
    return null;
  }

  double? _firstDouble(Map<String, dynamic> g, List<String> keys) {
    for (final k in keys) {
      final v = g[k];
      if (v is num) return v.toDouble();
      if (v is String) {
        final p = double.tryParse(v);
        if (p != null) return p;
      }
    }
    return null;
  }

  double _poisson(int k, double lambda) {
    if (lambda <= 0) return k == 0 ? 1.0 : 0.0;
    double p = math.exp(-lambda);
    for (int i = 1; i <= k; i++) {
      p *= lambda / i;
    }
    return p;
  }

  // Team-specific stats from that team's last 15 games
  Map<String, dynamic> _teamStats(
    List<Map<String, dynamic>> games,
    String team,
  ) {
    int w = 0, d = 0, l = 0;
    double scored = 0, conceded = 0;
    int used = 0;

    for (final g in games) {
      final hg = _firstInt(g, ['home_goals']) ?? 0;
      final ag = _firstInt(g, ['away_goals']) ?? 0;
      final isHome = g['home_team']?.toString() == team;
      final gf = isHome ? hg : ag;
      final ga = isHome ? ag : hg;

      scored += gf;
      conceded += ga;
      used++;
      if (gf > ga) {
        w++;
      } else if (gf == ga) {
        d++;
      } else {
        l++;
      }
    }

    return {
      'games': used,
      'w': w,
      'd': d,
      'l': l,
      'scoredAvg': used > 0 ? scored / used : 1.3,
      'concededAvg': used > 0 ? conceded / used : 1.2,
    };
  }

  Map<String, dynamic> _buildProfile({
    required List<Map<String, dynamic>> homeHistory,
    required List<Map<String, dynamic>> awayHistory,
    required String homeTeam,
    required String awayTeam,
  }) {
    final hStats = _teamStats(homeHistory, homeTeam);
    final aStats = _teamStats(awayHistory, awayTeam);

    final hasHistory =
        (hStats['games'] as int) >= 3 && (aStats['games'] as int) >= 3;

    // Expected goals from team attack + opponent defense
    double lambdaHome =
        ((hStats['scoredAvg'] as double) * 0.6 +
            (aStats['concededAvg'] as double) * 0.4) *
        1.10;
    double lambdaAway =
        ((aStats['scoredAvg'] as double) * 0.6 +
            (hStats['concededAvg'] as double) * 0.4) *
        0.90;

    lambdaHome = lambdaHome.clamp(0.2, 4.5);
    lambdaAway = lambdaAway.clamp(0.2, 4.5);

    double pHome = 0.40, pDraw = 0.27, pAway = 0.33;
    double pOver05 = 0.80, pOver15 = 0.72, pOver25 = 0.50;
    double pUnder25 = 0.50, pUnder35 = 0.70, pBtts = 0.52;
    double pHomeMinus1 = 0.25, pAwayMinus1 = 0.20;

    if (hasHistory) {
      double sum = 0;
      pHome = 0;
      pDraw = 0;
      pAway = 0;
      pOver05 = 0;
      pOver15 = 0;
      pOver25 = 0;
      pUnder25 = 0;
      pUnder35 = 0;
      pBtts = 0;
      pHomeMinus1 = 0;
      pAwayMinus1 = 0;

      const maxG = 7;
      for (int h = 0; h <= maxG; h++) {
        final ph = _poisson(h, lambdaHome);
        for (int a = 0; a <= maxG; a++) {
          final pa = _poisson(a, lambdaAway);
          final p = ph * pa;
          sum += p;
          final total = h + a;

          if (h > a) {
            pHome += p;
          } else if (h == a) {
            pDraw += p;
          } else {
            pAway += p;
          }

          if (total > 0) pOver05 += p;
          if (total > 1) pOver15 += p;
          if (total > 2) pOver25 += p;
          if (total < 3) pUnder25 += p;
          if (total < 4) pUnder35 += p;
          if (h > 0 && a > 0) pBtts += p;
          if (h - a >= 2) pHomeMinus1 += p;
          if (a - h >= 2) pAwayMinus1 += p;
        }
      }

      if (sum > 0) {
        pHome /= sum;
        pDraw /= sum;
        pAway /= sum;
        pOver05 /= sum;
        pOver15 /= sum;
        pOver25 /= sum;
        pUnder25 /= sum;
        pUnder35 /= sum;
        pBtts /= sum;
        pHomeMinus1 /= sum;
        pAwayMinus1 /= sum;
      }
    }

    // Combined games for corners & half-time draws
    final seen = <String>{};
    final games = <Map<String, dynamic>>[];
    for (final g in [...homeHistory, ...awayHistory]) {
      final key =
          g['id']?.toString() ??
          '${g['match_date']}|${g['home_team']}|${g['away_team']}';
      if (seen.add(key)) games.add(g);
    }

    double cornersSum = 0;
    int cornersN = 0;
    int htN = 0, htDraw = 0, shN = 0, shDraw = 0;
    const cornerLines = <double>[7.5, 8.5, 9.5, 10.5];
    final cornerOverCount = List<int>.filled(cornerLines.length, 0);

    for (final g in games) {
      final corners = _firstDouble(g, ['total_corners', 'corners_total']);
      if (corners != null) {
        cornersSum += corners;
        cornersN++;
        for (int i = 0; i < cornerLines.length; i++) {
          if (corners > cornerLines[i]) cornerOverCount[i]++;
        }
      }

      final hg = _firstInt(g, ['home_goals']) ?? 0;
      final ag = _firstInt(g, ['away_goals']) ?? 0;
      final htH = _firstInt(g, ['ht_home_goals', 'half_time_home_goals']);
      final htA = _firstInt(g, ['ht_away_goals', 'half_time_away_goals']);
      if (htH != null && htA != null) {
        htN++;
        if (htH == htA) htDraw++;
        shN++;
        if ((hg - htH) == (ag - htA)) shDraw++;
      }
    }

    final double avgCorners = cornersN > 0 ? cornersSum / cornersN : 9.5;
    final Map<double, double> cornerOverProb = {
      for (int i = 0; i < cornerLines.length; i++)
        cornerLines[i]: cornersN > 0 ? cornerOverCount[i] / cornersN : 0.50,
    };

    final double pHtDraw = htN > 0 ? htDraw / htN : 0.33;
    final double pShDraw = shN > 0 ? shDraw / shN : 0.30;

    final reasons = <String>[];
    if (hasHistory) {
      reasons.add(
        'Home ${hStats['w']}W-${hStats['d']}D-${hStats['l']}L • '
        '${(hStats['scoredAvg'] as double).toStringAsFixed(2)} scored / '
        '${(hStats['concededAvg'] as double).toStringAsFixed(2)} conceded per game (last 15).',
      );
      reasons.add(
        'Away ${aStats['w']}W-${aStats['d']}D-${aStats['l']}L • '
        '${(aStats['scoredAvg'] as double).toStringAsFixed(2)} scored / '
        '${(aStats['concededAvg'] as double).toStringAsFixed(2)} conceded per game (last 15).',
      );
      reasons.add(
        'Model expected goals: $homeTeam ${lambdaHome.toStringAsFixed(2)} – '
        '${lambdaAway.toStringAsFixed(2)} $awayTeam.',
      );
      reasons.add(
        'Outcome: Home ${(pHome * 100).toStringAsFixed(0)}% • Draw ${(pDraw * 100).toStringAsFixed(0)}% • '
        'Away ${(pAway * 100).toStringAsFixed(0)}%.',
      );
    } else {
      reasons.add(
        'Not enough history (need 3+ games per team). Using neutral fallback probabilities.',
      );
    }
    reasons.add(
      'Goals: Over 1.5 ${(pOver15 * 100).toStringAsFixed(0)}% • '
      'Over 2.5 ${(pOver25 * 100).toStringAsFixed(0)}% • '
      'Under 3.5 ${(pUnder35 * 100).toStringAsFixed(0)}% • BTTS ${(pBtts * 100).toStringAsFixed(0)}%.',
    );
    reasons.add(
      'Corners avg ${avgCorners.toStringAsFixed(1)} per game • '
      '1st Half Draw ${(pHtDraw * 100).toStringAsFixed(0)}% • '
      '2nd Half Draw ${(pShDraw * 100).toStringAsFixed(0)}%.',
    );

    return {
      'pHome': pHome,
      'pDraw': pDraw,
      'pAway': pAway,
      'pOver05': pOver05,
      'pOver15': pOver15,
      'pOver25': pOver25,
      'pUnder25': pUnder25,
      'pUnder35': pUnder35,
      'pBtts': pBtts,
      'pHomeMinus1': pHomeMinus1,
      'pAwayMinus1': pAwayMinus1,
      'cornerOver': cornerOverProb,
      'avgCorners': avgCorners,
      'pHtDraw': pHtDraw,
      'pShDraw': pShDraw,
      'reasons': reasons,
      'hasHistory': hasHistory,
    };
  }

  Future<void> _generateSlip() async {
    if (_isGenerating) return;

    final targetOdds = double.tryParse(_oddsController.text.trim()) ?? 0.0;
    final matches = _filteredMatches;

    if (targetOdds <= 1.0) {
      _snack('Enter a target odds greater than 1.00');
      return;
    }
    if (matches.isEmpty) {
      _snack('No matches available for this league.');
      return;
    }

    setState(() => _isGenerating = true);

    try {
      final analyzed = <Map<String, dynamic>>[];

      for (final match in matches) {
        final homeTeam = (match['home_team'] ?? 'Home').toString();
        final awayTeam = (match['away_team'] ?? 'Away').toString();

        List<Map<String, dynamic>> homeHistory = [];
        List<Map<String, dynamic>> awayHistory = [];
        try {
          final results = await Future.wait([
            _fetchTeamHistory(homeTeam),
            _fetchTeamHistory(awayTeam),
          ]);
          homeHistory = results[0];
          awayHistory = results[1];
        } catch (e) {
          debugPrint('History fetch failed: $e');
        }

        final p = _buildProfile(
          homeHistory: homeHistory,
          awayHistory: awayHistory,
          homeTeam: homeTeam,
          awayTeam: awayTeam,
        );

        final pHome = p['pHome'] as double;
        final pDraw = p['pDraw'] as double;
        final pAway = p['pAway'] as double;
        final pOver05 = p['pOver05'] as double;
        final pOver15 = p['pOver15'] as double;
        final pOver25 = p['pOver25'] as double;
        final pUnder25 = p['pUnder25'] as double;
        final pUnder35 = p['pUnder35'] as double;
        final cornerOver = p['cornerOver'] as Map<double, double>;
        final pHtDraw = p['pHtDraw'] as double;
        final pShDraw = p['pShDraw'] as double;
        final reasons = p['reasons'] as List<String>;

        void addPick(String market, String pick, double prob) {
          analyzed.add({
            ...match,
            'market_type': market,
            'best_pick': pick,
            'pick_odds': kFixedPickOdds,
            'ai_probability': prob.clamp(0.02, 0.99).toDouble(),
            'reasoning': reasons,
          });
        }

        // Match Result
        addPick('Match Result', '$homeTeam Win', pHome);
        addPick('Match Result', 'Draw', pDraw);
        addPick('Match Result', '$awayTeam Win', pAway);

        // Double Chance (Win/Draw)
        addPick('Double Chance', '$homeTeam or Draw', pHome + pDraw);
        addPick('Double Chance', '$homeTeam or $awayTeam', pHome + pAway);
        addPick('Double Chance', 'Draw or $awayTeam', pDraw + pAway);

        // Handicap
        addPick(
          'Handicap',
          '$homeTeam -1 Handicap',
          p['pHomeMinus1'] as double,
        );
        addPick('Handicap', '$homeTeam +1 Handicap', pHome + pDraw);
        addPick(
          'Handicap',
          '$awayTeam -1 Handicap',
          p['pAwayMinus1'] as double,
        );
        addPick('Handicap', '$awayTeam +1 Handicap', pAway + pDraw);

        // Goals Over / Under
        addPick('Goals', 'Over 0.5 Goals', pOver05);
        addPick('Goals', 'Over 1.5 Goals', pOver15);
        addPick('Goals', 'Over 2.5 Goals', pOver25);
        addPick('Goals', 'Under 2.5 Goals', pUnder25);
        addPick('Goals', 'Under 3.5 Goals', pUnder35);

        // Corners
        double cOver(double line, double fb) => cornerOver[line] ?? fb;
        addPick('Corners', 'Over 7.5 Corners', cOver(7.5, 0.60));
        addPick('Corners', 'Over 8.5 Corners', cOver(8.5, 0.52));
        addPick('Corners', 'Over 9.5 Corners', cOver(9.5, 0.45));
        addPick('Corners', 'Under 10.5 Corners', 1 - cOver(10.5, 0.40));

        // Half-time
        addPick('Half-Time', '1st Half Draw', pHtDraw);
        addPick('Half-Time', '2nd Half Draw', pShDraw);
      }

      analyzed.sort(
        (a, b) => (b['ai_probability'] as double).compareTo(
          a['ai_probability'] as double,
        ),
      );

      final slips = <Map<String, dynamic>>[];

      // Recommended
      final recCombo = <Map<String, dynamic>>[];
      double recOdds = 1.0;
      for (final m in analyzed) {
        if (recOdds >= targetOdds) break;
        if (recCombo.any((x) => _matchKey(x) == _matchKey(m))) continue;
        recCombo.add(m);
        recOdds *= (m['pick_odds'] as double);
      }
      if (recCombo.isNotEmpty) {
        slips.add({
          'matches': recCombo,
          'totalOdds': recOdds,
          'type': 'Recommended',
        });
      }

      // Alternatives per market
      const marketTypes = <String>[
        'Match Result',
        'Double Chance',
        'Handicap',
        'Goals',
        'Corners',
        'Half-Time',
      ];

      for (final market in marketTypes) {
        final marketMatches = analyzed
            .where((m) => m['market_type'] == market)
            .toList();

        for (var i = 0; i < kSlipVariationsPerMarket; i++) {
          final combo = <Map<String, dynamic>>[];
          double odds = 1.0;
          final variations = marketMatches.skip(i).toList();

          for (final m in variations) {
            if (odds >= targetOdds) break;
            if (combo.any((x) => _matchKey(x) == _matchKey(m))) continue;
            combo.add(m);
            odds *= (m['pick_odds'] as double);
          }

          if (combo.isNotEmpty && odds > 1.0) {
            slips.add({
              'matches': combo,
              'totalOdds': odds,
              'type': 'Alternative ($market ${i + 1})',
            });
          }
        }
      }

      widget.onSlipGenerated(slips);
      _snack('AI generated ${slips.length} slips from team history!');
    } catch (e, stack) {
      debugPrint('AI Error: $e\n$stack');
      if (mounted) _snack('Failed to generate slips: $e');
    } finally {
      if (mounted) setState(() => _isGenerating = false);
    }
  }

  void _snack(String msg) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(msg), backgroundColor: AppColors.primary),
    );
  }

  @override
  Widget build(BuildContext context) {
    final matches = _filteredMatches;

    return SingleChildScrollView(
      padding: const EdgeInsets.all(24),
      child: Column(
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Row(
                children: const [
                  Text(
                    'PITCH',
                    style: TextStyle(
                      fontSize: 24,
                      fontWeight: FontWeight.w900,
                      color: AppColors.textPrimary,
                      letterSpacing: 1.0,
                    ),
                  ),
                  Text(
                    'EDGE',
                    style: TextStyle(
                      fontSize: 24,
                      fontWeight: FontWeight.w900,
                      color: AppColors.primary,
                      letterSpacing: 1.0,
                    ),
                  ),
                ],
              ),
              const PitchEdgeLogo(scale: 0.8),
            ],
          ),
          const SizedBox(height: 32),
          const Text(
            'Build Your Prediction Slip',
            style: TextStyle(
              fontSize: 24,
              fontWeight: FontWeight.bold,
              color: AppColors.textPrimary,
            ),
          ),
          const SizedBox(height: 8),
          if (_isLoadingMatches)
            const Text(
              'Fetching live matches...',
              style: TextStyle(
                color: AppColors.primary,
                fontSize: 14,
                fontWeight: FontWeight.bold,
              ),
            )
          else
            Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Container(
                  width: 8,
                  height: 8,
                  decoration: const BoxDecoration(
                    color: Colors.green,
                    shape: BoxShape.circle,
                  ),
                ),
                const SizedBox(width: 8),
                Text(
                  '${matches.length} Live Matches Analysed',
                  style: const TextStyle(
                    color: AppColors.textSecondary,
                    fontSize: 13,
                  ),
                ),
              ],
            ),
          const SizedBox(height: 20),

          if (_leagues.length > 1) ...[
            Align(
              alignment: Alignment.centerLeft,
              child: const Text(
                'League',
                style: TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.bold,
                  color: AppColors.textPrimary,
                ),
              ),
            ),
            const SizedBox(height: 10),
            SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: Row(
                children: _leagues
                    .map(
                      (league) => Padding(
                        padding: const EdgeInsets.only(right: 8),
                        child: GestureDetector(
                          onTap: () => setState(() => _selectedLeague = league),
                          child: Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 14,
                              vertical: 8,
                            ),
                            decoration: BoxDecoration(
                              color: _selectedLeague == league
                                  ? AppColors.primary
                                  : Colors.white,
                              borderRadius: BorderRadius.circular(20),
                              border: Border.all(
                                color: _selectedLeague == league
                                    ? AppColors.primary
                                    : AppColors.border,
                              ),
                            ),
                            child: Text(
                              league,
                              style: TextStyle(
                                color: _selectedLeague == league
                                    ? Colors.white
                                    : AppColors.textPrimary,
                                fontWeight: FontWeight.bold,
                                fontSize: 12,
                              ),
                            ),
                          ),
                        ),
                      ),
                    )
                    .toList(),
              ),
            ),
            const SizedBox(height: 20),
          ],

          Container(
            padding: const EdgeInsets.all(24),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(20),
              border: Border.all(color: AppColors.border),
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withValues(alpha: 0.05),
                  blurRadius: 15,
                  offset: const Offset(0, 5),
                ),
              ],
            ),
            child: Column(
              children: [
                const Icon(
                  Icons.auto_awesome,
                  size: 40,
                  color: AppColors.primary,
                ),
                const SizedBox(height: 16),
                const Text(
                  'Target Odds',
                  style: TextStyle(
                    color: AppColors.textSecondary,
                    fontSize: 14,
                  ),
                ),
                const SizedBox(height: 8),
                TextField(
                  controller: _oddsController,
                  keyboardType: const TextInputType.numberWithOptions(
                    decimal: true,
                  ),
                  textAlign: TextAlign.center,
                  style: const TextStyle(
                    fontSize: 48,
                    fontWeight: FontWeight.bold,
                    color: AppColors.primary,
                  ),
                  decoration: const InputDecoration(
                    hintText: 'Enter odds',
                    hintStyle: TextStyle(color: AppColors.border, fontSize: 16),
                    border: InputBorder.none,
                  ),
                ),
                const SizedBox(height: 8),
                Text(
                  'Every pick is priced at ${kFixedPickOdds.toStringAsFixed(2)} • '
                  'set 1.15 for single-bet slips',
                  textAlign: TextAlign.center,
                  style: const TextStyle(
                    color: AppColors.textSecondary,
                    fontSize: 11,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 32),

          Row(
            children: [
              Expanded(
                flex: 3,
                child: ElevatedButton(
                  onPressed:
                      (_isGenerating || _isLoadingMatches || matches.isEmpty)
                      ? null
                      : _generateSlip,
                  style: ElevatedButton.styleFrom(
                    backgroundColor: AppColors.primary,
                    foregroundColor: Colors.white,
                    padding: const EdgeInsets.symmetric(vertical: 16),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                    elevation: 0,
                    disabledBackgroundColor: AppColors.border,
                  ),
                  child: _isGenerating
                      ? const SizedBox(
                          height: 20,
                          width: 20,
                          child: CircularProgressIndicator(
                            color: Colors.white,
                            strokeWidth: 2,
                          ),
                        )
                      : const Text(
                          'GENERATE SLIP',
                          style: TextStyle(
                            fontWeight: FontWeight.bold,
                            fontSize: 16,
                          ),
                        ),
                ),
              ),
              const SizedBox(width: 16),
              SizedBox(
                width: 110,
                child: OutlinedButton(
                  onPressed: () {
                    _oddsController.text = kFixedPickOdds.toStringAsFixed(2);
                  },
                  style: OutlinedButton.styleFrom(
                    foregroundColor: AppColors.danger,
                    side: const BorderSide(color: AppColors.danger, width: 2),
                    padding: const EdgeInsets.symmetric(vertical: 16),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                  ),
                  child: const Text(
                    'CLEAR',
                    style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16),
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
