import 'dart:async';
import 'dart:math';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../core/constants/app_colors.dart';
import '../../core/responsive/responsive_layout.dart';
import '../../core/services/tts_service.dart';
import '../../models/vocabulary_model.dart';
import '../../providers/vocabulary_provider.dart';
import 'models/game_models.dart';

class WordMatchScreen extends ConsumerStatefulWidget {
  final List<Vocabulary> initialPool;
  final String title;

  const WordMatchScreen({
    super.key,
    required this.initialPool,
    this.title = 'Cocokkan Pasangan Kata',
  });

  @override
  ConsumerState<WordMatchScreen> createState() => _WordMatchScreenState();
}

class _WordMatchScreenState extends ConsumerState<WordMatchScreen> {
  static const int pairsPerRound = 5;

  late List<Vocabulary> _remainingPool;
  final List<Vocabulary> _retryQueue = [];
  final Set<int> _missedIdsInRound = {};
  List<Vocabulary> _currentRoundVocabs = [];

  List<MatchCardItem> _leftCards = []; // English cards
  List<MatchCardItem> _rightCards = []; // Indonesian cards

  MatchCardItem? _selectedLeft;
  MatchCardItem? _selectedRight;

  bool _isChecking = false;
  int _score = 0;
  int _combo = 0;
  int _maxCombo = 0;
  int _currentRound = 1;
  int _matchedPairsCount = 0;
  int _wrongAttempts = 0;

  Timer? _gameTimer;
  int _elapsedSeconds = 0;

  @override
  void initState() {
    super.initState();
    _remainingPool = List<Vocabulary>.from(widget.initialPool)..shuffle(Random());
    _startTimer();
    _startNewRound();
  }

  @override
  void dispose() {
    _gameTimer?.cancel();
    super.dispose();
  }

  void _startTimer() {
    _gameTimer = Timer.periodic(const Duration(seconds: 1), (timer) {
      if (mounted) {
        setState(() {
          _elapsedSeconds++;
        });
      }
    });
  }

  String _formatTime(int totalSeconds) {
    final minutes = totalSeconds ~/ 60;
    final seconds = totalSeconds % 60;
    return '${minutes.toString().padLeft(2, '0')}:${seconds.toString().padLeft(2, '0')}';
  }

  int _vocabKey(Vocabulary v) => v.id ?? v.word.hashCode;

  void _startNewRound() {
    final chosen = <Vocabulary>[];
    final chosenKeys = <int>{};
    final retryKeys = <int>{};

    // 1. Prioritize words that were missed in previous rounds
    while (_retryQueue.isNotEmpty && chosen.length < pairsPerRound) {
      final v = _retryQueue.removeAt(0);
      final k = _vocabKey(v);
      if (chosenKeys.add(k)) {
        chosen.add(v);
        retryKeys.add(k);
      }
    }

    // 2. Fill remaining slots from _remainingPool
    if (_remainingPool.length < pairsPerRound - chosen.length) {
      final fresh = List<Vocabulary>.from(widget.initialPool)..shuffle(Random());
      for (final f in fresh) {
        if (!_remainingPool.any((r) => _vocabKey(r) == _vocabKey(f))) {
          _remainingPool.add(f);
        }
      }
    }

    int idx = 0;
    while (chosen.length < pairsPerRound && idx < _remainingPool.length) {
      final candidate = _remainingPool[idx];
      if (chosenKeys.add(_vocabKey(candidate))) {
        chosen.add(candidate);
        _remainingPool.removeAt(idx);
      } else {
        idx++;
      }
    }

    _currentRoundVocabs = chosen;
    _missedIdsInRound.clear();
    _matchedPairsCount = 0;
    _wrongAttempts = 0;
    _selectedLeft = null;
    _selectedRight = null;
    _isChecking = false;

    // Create English cards (Left)
    final englishList = _currentRoundVocabs.map((v) {
      final k = _vocabKey(v);
      return MatchCardItem(
        id: 'en_${v.id ?? v.word}',
        vocabId: k,
        text: v.word,
        isLeft: true,
        vocabulary: v,
        isRetry: retryKeys.contains(k),
      );
    }).toList()
      ..shuffle(Random());

    // Create Indonesian cards (Right)
    final indoList = _currentRoundVocabs.map((v) {
      final k = _vocabKey(v);
      return MatchCardItem(
        id: 'id_${v.id ?? v.word}',
        vocabId: k,
        text: v.meaning,
        isLeft: false,
        vocabulary: v,
        isRetry: retryKeys.contains(k),
      );
    }).toList()
      ..shuffle(Random());

    setState(() {
      _leftCards = englishList;
      _rightCards = indoList;
    });
  }

  void _onCardTap(MatchCardItem card) {
    if (_isChecking || card.state == MatchCardState.matched) return;

    setState(() {
      if (card.isEnglish) {
        if (_selectedLeft == card) {
          _selectedLeft!.state = MatchCardState.idle;
          _selectedLeft = null;
        } else {
          if (_selectedLeft != null) {
            _selectedLeft!.state = MatchCardState.idle;
          }
          _selectedLeft = card;
          _selectedLeft!.state = MatchCardState.selected;
        }
      } else {
        if (_selectedRight == card) {
          _selectedRight!.state = MatchCardState.idle;
          _selectedRight = null;
        } else {
          if (_selectedRight != null) {
            _selectedRight!.state = MatchCardState.idle;
          }
          _selectedRight = card;
          _selectedRight!.state = MatchCardState.selected;
        }
      }
    });

    // Check match if both sides are selected
    if (_selectedLeft != null && _selectedRight != null) {
      _checkMatch(_selectedLeft!, _selectedRight!);
    }
  }

  Future<void> _checkMatch(MatchCardItem left, MatchCardItem right) async {
    _isChecking = true;

    final isMatch = left.vocabId == right.vocabId;

    if (isMatch) {
      // Speak the English word automatically on match!
      unawaited(TtsService.instance.speak(left.text, rate: 0.82));

      setState(() {
        left.state = MatchCardState.matched;
        right.state = MatchCardState.matched;
        _combo++;
        if (_combo > _maxCombo) _maxCombo = _combo;
        _score += 100 + (_combo * 20);
        _matchedPairsCount++;
        _selectedLeft = null;
        _selectedRight = null;
      });

      _isChecking = false;

      // Check if round is complete
      if (_matchedPairsCount >= _currentRoundVocabs.length) {
        await Future.delayed(const Duration(milliseconds: 600));
        if (mounted) {
          _showRoundSuccessDialog();
        }
      }
    } else {
      // Wrong match -> enqueue both involved words to reappear more frequently
      for (final v in [left.vocabulary, right.vocabulary]) {
        final k = _vocabKey(v);
        _missedIdsInRound.add(k);
        if (!_retryQueue.any((q) => _vocabKey(q) == k)) {
          _retryQueue.add(v);
        }
      }

      setState(() {
        left.state = MatchCardState.error;
        right.state = MatchCardState.error;
        _combo = 0;
        _wrongAttempts++;
      });

      await Future.delayed(const Duration(milliseconds: 650));
      if (mounted) {
        setState(() {
          left.state = MatchCardState.idle;
          right.state = MatchCardState.idle;
          _selectedLeft = null;
          _selectedRight = null;
          _isChecking = false;
        });
      }
    }
  }

  void _showRoundSuccessDialog() {
    final accuracy = (_matchedPairsCount + _wrongAttempts > 0)
        ? ((_matchedPairsCount / (_matchedPairsCount + _wrongAttempts)) * 100).round()
        : 100;

    showModalBottomSheet(
      context: context,
      isDismissible: false,
      enableDrag: false,
      backgroundColor: Colors.transparent,
      builder: (ctx) {
        final isDark = Theme.of(ctx).brightness == Brightness.dark;
        bool markedDone = false;

        return StatefulBuilder(
          builder: (dialogCtx, setDialogState) {
            return Container(
              padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 28),
              decoration: BoxDecoration(
                color: isDark ? AppColors.darkSurface : Colors.white,
                borderRadius: const BorderRadius.vertical(top: Radius.circular(28)),
                boxShadow: const [
                  BoxShadow(
                    color: Color(0x33000000),
                    blurRadius: 24,
                    offset: Offset(0, -6),
                  ),
                ],
              ),
              child: SafeArea(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    // Trophy / Star Badge
                    Container(
                      padding: const EdgeInsets.all(16),
                      decoration: BoxDecoration(
                        color: const Color(0xFFFFD166).withValues(alpha: 0.2),
                        shape: BoxShape.circle,
                      ),
                      child: const Icon(
                        Icons.military_tech_rounded,
                        color: Color(0xFFE5A100),
                        size: 42,
                      ),
                    ),
                    const SizedBox(height: 12),

                    Text(
                      'Ronde $_currentRound Selesai! 🎉',
                      style: TextStyle(
                        fontSize: 22,
                        fontWeight: FontWeight.w800,
                        color: isDark ? AppColors.darkTextPrimary : AppColors.lushTextPrimary,
                      ),
                    ),
                    const SizedBox(height: 4),
                    if (_missedIdsInRound.isNotEmpty)
                      Container(
                        margin: const EdgeInsets.only(top: 4),
                        padding: const EdgeInsets.symmetric(
                            horizontal: 12, vertical: 6),
                        decoration: BoxDecoration(
                          color: const Color(0xFFFF9F1C).withValues(alpha: 0.16),
                          borderRadius: BorderRadius.circular(10),
                        ),
                        child: Text(
                          '🔁 ${_missedIdsInRound.length} kata yang sempat salah akan muncul lebih sering di ronde berikutnya!',
                          style: const TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w700,
                            color: Color(0xFFD97706),
                          ),
                          textAlign: TextAlign.center,
                        ),
                      )
                    else
                      Text(
                        'Semua pasangan kata berhasil dicocokkan dengan hebat!',
                        style: TextStyle(
                          fontSize: 13,
                          color: isDark ? AppColors.darkTextSecondary : AppColors.lushTextSecondary,
                        ),
                        textAlign: TextAlign.center,
                      ),

                    const SizedBox(height: 18),

                    // Stats Row
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                      children: [
                        _buildStatBox(
                          icon: Icons.timer_outlined,
                          label: 'Waktu',
                          value: _formatTime(_elapsedSeconds),
                          isDark: isDark,
                        ),
                        _buildStatBox(
                          icon: Icons.stars_rounded,
                          label: 'Skor Total',
                          value: '$_score',
                          isDark: isDark,
                        ),
                        _buildStatBox(
                          icon: Icons.whatshot_rounded,
                          label: 'Combo Maks',
                          value: '${_maxCombo}x',
                          isDark: isDark,
                        ),
                        _buildStatBox(
                          icon: Icons.check_circle_outline_rounded,
                          label: 'Akurasi',
                          value: '$accuracy%',
                          isDark: isDark,
                        ),
                      ],
                    ),

                    const SizedBox(height: 20),

                    // Action: Mark all round words as Mastered (Sudah Ingat)
                    Container(
                      width: double.infinity,
                      decoration: BoxDecoration(
                        color: isDark
                            ? AppColors.darkPrimary.withValues(alpha: 0.12)
                            : AppColors.lushPrimaryLight,
                        borderRadius: BorderRadius.circular(16),
                        border: Border.all(
                          color: isDark ? AppColors.darkPrimary : AppColors.lushPrimary,
                          width: 1,
                        ),
                      ),
                      child: Material(
                        color: Colors.transparent,
                        child: InkWell(
                          onTap: markedDone
                              ? null
                              : () async {
                                  for (final v in _currentRoundVocabs) {
                                    if (v.id != null && !v.isMastered) {
                                      await ref
                                          .read(vocabularyNotifierProvider.notifier)
                                          .toggleMastered(v.id!, false);
                                    }
                                  }
                                  if (dialogCtx.mounted) {
                                    setDialogState(() {
                                      markedDone = true;
                                    });
                                  }
                                },
                          borderRadius: BorderRadius.circular(16),
                          child: Padding(
                            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                            child: Row(
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: [
                                Icon(
                                  markedDone
                                      ? Icons.verified_rounded
                                      : Icons.check_circle_rounded,
                                  color: isDark ? AppColors.darkPrimary : AppColors.lushPrimary,
                                  size: 20,
                                ),
                                const SizedBox(width: 8),
                                Flexible(
                                  child: Text(
                                    markedDone
                                        ? '✓ ${_pairsCountText()} Ditandai Sudah Ingat!'
                                        : 'Tandai ${_currentRoundVocabs.length} Kata Ini "Sudah Ingat"',
                                    style: TextStyle(
                                      fontWeight: FontWeight.w700,
                                      fontSize: 13,
                                      color: isDark ? AppColors.darkPrimary : AppColors.lushPrimary,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),
                    ),

                    const SizedBox(height: 16),

                    // Navigation Buttons: Next Round / Back to Hub
                    Row(
                      children: [
                        Expanded(
                          child: OutlinedButton(
                            onPressed: () {
                              Navigator.pop(ctx);
                              Navigator.pop(context);
                            },
                            style: OutlinedButton.styleFrom(
                              padding: const EdgeInsets.symmetric(vertical: 14),
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(14),
                              ),
                            ),
                            child: const Text('Menu Game'),
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          flex: 2,
                          child: FilledButton.icon(
                            onPressed: () {
                              Navigator.pop(ctx);
                              setState(() {
                                _currentRound++;
                              });
                              _startNewRound();
                            },
                            style: FilledButton.styleFrom(
                              backgroundColor:
                                  isDark ? AppColors.darkPrimary : AppColors.lushPrimary,
                              foregroundColor: isDark ? Colors.black : Colors.white,
                              padding: const EdgeInsets.symmetric(vertical: 14),
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(14),
                              ),
                            ),
                            icon: const Icon(Icons.arrow_forward_rounded, size: 20),
                            label: const Text(
                              'Ronde Berikutnya',
                              style: TextStyle(fontWeight: FontWeight.w700),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            );
          },
        );
      },
    );
  }

  String _pairsCountText() => '${_currentRoundVocabs.length} kata';

  Widget _buildStatBox({
    required IconData icon,
    required String label,
    required String value,
    required bool isDark,
  }) {
    return Column(
      children: [
        Icon(
          icon,
          size: 18,
          color: isDark ? AppColors.darkPrimary : AppColors.lushPrimary,
        ),
        const SizedBox(height: 4),
        Text(
          value,
          style: TextStyle(
            fontSize: 15,
            fontWeight: FontWeight.w800,
            color: isDark ? AppColors.darkTextPrimary : AppColors.lushTextPrimary,
          ),
        ),
        Text(
          label,
          style: TextStyle(
            fontSize: 11,
            color: isDark ? AppColors.darkTextMuted : AppColors.lushTextMuted,
          ),
        ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final isWide = Responsive.isWide(context);

    return Scaffold(
      backgroundColor: isDark ? AppColors.darkBackground : AppColors.lushBackground,
      appBar: AppBar(
        title: Column(
          children: [
            Text(
              widget.title,
              style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 16),
            ),
            Text(
              'Ronde $_currentRound • $_matchedPairsCount/${_currentRoundVocabs.length} Pasangan',
              style: TextStyle(
                fontSize: 12,
                color: isDark ? AppColors.darkTextSecondary : AppColors.lushTextSecondary,
                fontWeight: FontWeight.w500,
              ),
            ),
          ],
        ),
        centerTitle: true,
        actions: [
          // Audio speaker test / hint
          IconButton(
            tooltip: 'Panduan',
            icon: const Icon(Icons.help_outline_rounded),
            onPressed: () {
              showDialog(
                context: context,
                builder: (ctx) => AlertDialog(
                  title: const Text('Cara Bermain'),
                  content: const Text(
                    '1. Pilih kata bahasa Inggris di kolom kiri.\n'
                    '2. Pilih artinya di kolom kanan.\n'
                    '3. Jika cocok, Anda akan mendengar pelafalan suaranya secara otomatis!\n'
                    '4. Dapatkan combo untuk skor ekstra tinggi!',
                  ),
                  actions: [
                    TextButton(
                      onPressed: () => Navigator.pop(ctx),
                      child: const Text('Mengerti'),
                    ),
                  ],
                ),
              );
            },
          ),
        ],
      ),
      body: SafeArea(
        child: ResponsiveContentWrapper(
          maxWidth: 900,
          child: Column(
            children: [
              // 1. Top HUD: Score, Streak Combo, and Timer
              Padding(
                padding: EdgeInsets.symmetric(
                  horizontal: isWide ? 24 : 16,
                  vertical: 10,
                ),
                child: Row(
                  children: [
                    // Timer Badge
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                      decoration: BoxDecoration(
                        color: isDark ? AppColors.darkCard : Colors.white,
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(
                          color: isDark ? AppColors.darkBorder : AppColors.lushBorder,
                        ),
                      ),
                      child: Row(
                        children: [
                          Icon(
                            Icons.timer_outlined,
                            size: 15,
                            color: isDark ? AppColors.darkPrimary : AppColors.lushPrimary,
                          ),
                          const SizedBox(width: 5),
                          Text(
                            _formatTime(_elapsedSeconds),
                            style: TextStyle(
                              fontSize: 12.5,
                              fontWeight: FontWeight.w700,
                              color: isDark
                                  ? AppColors.darkTextPrimary
                                  : AppColors.lushTextPrimary,
                            ),
                          ),
                        ],
                      ),
                    ),

                    if (_retryQueue.isNotEmpty) ...[
                      const SizedBox(width: 8),
                      Container(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 9, vertical: 5),
                        decoration: BoxDecoration(
                          color: const Color(0xFFFF9F1C).withValues(alpha: 0.16),
                          borderRadius: BorderRadius.circular(10),
                        ),
                        child: Text(
                          '🔁 ${_retryQueue.length} ulang',
                          style: const TextStyle(
                            fontSize: 11.5,
                            fontWeight: FontWeight.w800,
                            color: Color(0xFFD97706),
                          ),
                        ),
                      ),
                    ],

                    const Spacer(),

                    // Combo Multiplier
                    if (_combo > 1) ...[
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                        decoration: BoxDecoration(
                          gradient: const LinearGradient(
                            colors: [Color(0xFFFF9F1C), Color(0xFFFF4081)],
                          ),
                          borderRadius: BorderRadius.circular(12),
                          boxShadow: [
                            BoxShadow(
                              color: const Color(0xFFFF9F1C).withValues(alpha: 0.35),
                              blurRadius: 8,
                              offset: const Offset(0, 2),
                            ),
                          ],
                        ),
                        child: Row(
                          children: [
                            const Icon(Icons.local_fire_department_rounded,
                                size: 16, color: Colors.white),
                            const SizedBox(width: 4),
                            Text(
                              '${_combo}x COMBO!',
                              style: const TextStyle(
                                fontSize: 12,
                                fontWeight: FontWeight.w900,
                                color: Colors.white,
                                letterSpacing: 0.5,
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(width: 8),
                    ],

                    // Score Badge
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                      decoration: BoxDecoration(
                        color: isDark ? AppColors.darkCard : Colors.white,
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(
                          color: isDark ? AppColors.darkBorder : AppColors.lushBorder,
                        ),
                      ),
                      child: Row(
                        children: [
                          const Icon(Icons.stars_rounded,
                              size: 16, color: Color(0xFFF4B400)),
                          const SizedBox(width: 5),
                          Text(
                            '$_score',
                            style: TextStyle(
                              fontSize: 13,
                              fontWeight: FontWeight.w800,
                              color: isDark
                                  ? AppColors.darkTextPrimary
                                  : AppColors.lushTextPrimary,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),

              // Progress Bar of Current Round
              Padding(
                padding: EdgeInsets.symmetric(horizontal: isWide ? 24 : 16),
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(6),
                  child: LinearProgressIndicator(
                    value: _currentRoundVocabs.isNotEmpty
                        ? _matchedPairsCount / _currentRoundVocabs.length
                        : 0.0,
                    minHeight: 6,
                    backgroundColor: isDark
                        ? AppColors.darkBorder
                        : AppColors.lushBorder.withValues(alpha: 0.5),
                    valueColor: AlwaysStoppedAnimation<Color>(
                      isDark ? AppColors.darkPrimary : AppColors.lushPrimary,
                    ),
                  ),
                ),
              ),

              const SizedBox(height: 12),

              // Subtitle instructions
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 16),
                child: Text(
                  'Sentuh kata bahasa Inggris, lalu sentuh arti bahasa Indonesianya yang cocok:',
                  style: TextStyle(
                    fontSize: 12,
                    color: isDark ? AppColors.darkTextMuted : AppColors.lushTextMuted,
                  ),
                  textAlign: TextAlign.center,
                ),
              ),

              const SizedBox(height: 12),

              // 2. Interactive Two-Column Match Field
              Expanded(
                child: Padding(
                  padding: EdgeInsets.symmetric(
                    horizontal: isWide ? 24 : 12,
                  ),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      // Left Column: English Words
                      Expanded(
                        child: Column(
                          children: [
                            Container(
                              padding: const EdgeInsets.symmetric(vertical: 6),
                              alignment: Alignment.center,
                              child: Text(
                                'ENGLISH',
                                style: TextStyle(
                                  fontSize: 11,
                                  fontWeight: FontWeight.w800,
                                  letterSpacing: 1.0,
                                  color: isDark
                                      ? AppColors.darkPrimary
                                      : AppColors.lushPrimary,
                                ),
                              ),
                            ),
                            const SizedBox(height: 6),
                            Expanded(
                              child: ListView.separated(
                                physics: const BouncingScrollPhysics(),
                                itemCount: _leftCards.length,
                                separatorBuilder: (_, _) => const SizedBox(height: 10),
                                itemBuilder: (context, index) {
                                  final item = _leftCards[index];
                                  return _buildMatchCard(
                                    item: item,
                                    isDark: isDark,
                                    onTap: () => _onCardTap(item),
                                  );
                                },
                              ),
                            ),
                          ],
                        ),
                      ),

                      const SizedBox(width: 12),

                      // Right Column: Indonesian Meanings
                      Expanded(
                        child: Column(
                          children: [
                            Container(
                              padding: const EdgeInsets.symmetric(vertical: 6),
                              alignment: Alignment.center,
                              child: Text(
                                'INDONESIA',
                                style: TextStyle(
                                  fontSize: 11,
                                  fontWeight: FontWeight.w800,
                                  letterSpacing: 1.0,
                                  color: isDark
                                      ? const Color(0xFF81C784)
                                      : const Color(0xFF2E7D32),
                                ),
                              ),
                            ),
                            const SizedBox(height: 6),
                            Expanded(
                              child: ListView.separated(
                                physics: const BouncingScrollPhysics(),
                                itemCount: _rightCards.length,
                                separatorBuilder: (_, _) => const SizedBox(height: 10),
                                itemBuilder: (context, index) {
                                  final item = _rightCards[index];
                                  return _buildMatchCard(
                                    item: item,
                                    isDark: isDark,
                                    onTap: () => _onCardTap(item),
                                  );
                                },
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildMatchCard({
    required MatchCardItem item,
    required bool isDark,
    required VoidCallback onTap,
  }) {
    Color backgroundColor;
    Color borderColor;
    Color textColor;
    double elevation = 0;

    switch (item.state) {
      case MatchCardState.matched:
        backgroundColor = isDark
            ? const Color(0xFF132F20)
            : const Color(0xFFE8F5E9);
        borderColor = isDark ? const Color(0xFF2E7D32) : const Color(0xFF4CAF50);
        textColor = isDark ? const Color(0xFFA5D6A7) : const Color(0xFF2E7D32);
        break;
      case MatchCardState.selected:
        backgroundColor = isDark
            ? AppColors.darkPrimary.withValues(alpha: 0.18)
            : AppColors.lushPrimaryLight;
        borderColor = isDark ? AppColors.darkPrimary : AppColors.lushPrimary;
        textColor = isDark ? AppColors.darkPrimary : AppColors.lushPrimary;
        elevation = 3;
        break;
      case MatchCardState.error:
        backgroundColor = isDark
            ? const Color(0xFF381A1A)
            : const Color(0xFFFFEBEE);
        borderColor = Colors.redAccent;
        textColor = Colors.redAccent;
        break;
      case MatchCardState.idle:
        backgroundColor = isDark ? AppColors.darkCard : Colors.white;
        borderColor = isDark ? AppColors.darkBorder : AppColors.lushBorder;
        textColor = isDark ? AppColors.darkTextPrimary : AppColors.lushTextPrimary;
        break;
    }

    final isMatched = item.state == MatchCardState.matched;

    return AnimatedContainer(
      duration: const Duration(milliseconds: 220),
      curve: Curves.easeOutCubic,
      width: double.infinity,
      constraints: const BoxConstraints(minHeight: 64),
      decoration: BoxDecoration(
        color: backgroundColor,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: borderColor,
          width: item.state == MatchCardState.selected ? 2.2 : 1.2,
        ),
        boxShadow: elevation > 0
            ? [
                BoxShadow(
                  color: (isDark ? AppColors.darkPrimary : AppColors.lushPrimary)
                      .withValues(alpha: 0.25),
                  blurRadius: 10,
                  offset: const Offset(0, 3),
                )
              ]
            : null,
      ),
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: isMatched ? null : onTap,
          borderRadius: BorderRadius.circular(16),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                if (item.isRetry && !isMatched && item.isEnglish)
                  Container(
                    margin: const EdgeInsets.only(bottom: 4),
                    padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                    decoration: BoxDecoration(
                      color: const Color(0xFFFF9F1C).withValues(alpha: 0.18),
                      borderRadius: BorderRadius.circular(6),
                    ),
                    child: const Text(
                      '🔁 Ulangi',
                      style: TextStyle(
                        fontSize: 9.5,
                        fontWeight: FontWeight.w800,
                        color: Color(0xFFD97706),
                      ),
                    ),
                  ),
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        item.text,
                        style: TextStyle(
                          fontSize: item.isEnglish ? 14 : 12.5,
                          fontWeight: item.isEnglish ? FontWeight.w700 : FontWeight.w500,
                          color: isMatched
                              ? textColor.withValues(alpha: 0.6)
                              : textColor,
                          decoration: isMatched ? TextDecoration.lineThrough : null,
                        ),
                        maxLines: 3,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                    if (isMatched) ...[
                      const SizedBox(width: 6),
                      Icon(
                        Icons.check_circle_rounded,
                        color: borderColor,
                        size: 18,
                      ),
                    ] else if (item.isEnglish) ...[
                      // Audio Pronunciation button on English card
                      IconButton(
                        icon: Icon(
                          Icons.volume_up_rounded,
                          size: 18,
                          color: item.state == MatchCardState.selected
                              ? (isDark ? AppColors.darkPrimary : AppColors.lushPrimary)
                              : (isDark ? AppColors.darkTextMuted : AppColors.lushTextMuted),
                        ),
                        padding: EdgeInsets.zero,
                        constraints: const BoxConstraints(),
                        tooltip: 'Dengarkan',
                        onPressed: () {
                          TtsService.instance.speak(item.text, rate: 0.82);
                        },
                      ),
                    ],
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
