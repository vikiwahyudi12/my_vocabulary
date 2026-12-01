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

class SentenceMatchScreen extends ConsumerStatefulWidget {
  final List<Vocabulary> initialPool;
  final String title;

  const SentenceMatchScreen({
    super.key,
    required this.initialPool,
    this.title = 'Sambung Kalimat Grammar',
  });

  @override
  ConsumerState<SentenceMatchScreen> createState() => _SentenceMatchScreenState();
}

class _SentenceMatchScreenState extends ConsumerState<SentenceMatchScreen> {
  static const int pairsPerRound = 4;

  late List<SentenceMatchPair> _remainingPairs;
  final List<SentenceMatchPair> _retryQueue = [];
  final Set<int> _missedIdsInRound = {};
  List<SentenceMatchPair> _currentRoundPairs = [];

  List<MatchCardItem> _leftCards = []; // Opening Clause
  List<MatchCardItem> _rightCards = []; // Grammatical Continuation

  MatchCardItem? _selectedLeft;
  MatchCardItem? _selectedRight;

  bool _isChecking = false;
  int _score = 0;
  int _combo = 0;
  int _maxCombo = 0;
  int _currentRound = 1;
  int _matchedPairsCount = 0;
  int _wrongAttempts = 0;
  String? _lastMatchedCompleteSentence;
  String? _lastMatchedTranslation;

  Timer? _gameTimer;
  int _elapsedSeconds = 0;

  @override
  void initState() {
    super.initState();
    _remainingPairs = GrammarSentenceHelper.buildSentenceMatchPairs(widget.initialPool)
      ..shuffle(Random());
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

  void _startNewRound() {
    final chosen = <SentenceMatchPair>[];
    final chosenIds = <int>{};

    // 1. Prioritize missed pairs from _retryQueue first
    while (_retryQueue.isNotEmpty && chosen.length < pairsPerRound) {
      final item = _retryQueue.removeAt(0);
      if (chosenIds.add(item.vocabId)) {
        chosen.add(
          SentenceMatchPair(
            vocabId: item.vocabId,
            vocabulary: item.vocabulary,
            leftText: item.leftText,
            rightText: item.rightText,
            completeEnglish: item.completeEnglish,
            indonesianMeaning: item.indonesianMeaning,
            isRetry: true,
          ),
        );
      }
    }

    // 2. Fill remaining slots from _remainingPairs
    if (_remainingPairs.length < pairsPerRound - chosen.length) {
      final fresh = GrammarSentenceHelper.buildSentenceMatchPairs(widget.initialPool)
        ..shuffle(Random());
      for (final f in fresh) {
        if (!_remainingPairs.any((r) => r.vocabId == f.vocabId)) {
          _remainingPairs.add(f);
        }
      }
    }

    int idx = 0;
    while (chosen.length < pairsPerRound && idx < _remainingPairs.length) {
      final candidate = _remainingPairs[idx];
      if (chosenIds.add(candidate.vocabId)) {
        chosen.add(candidate);
        _remainingPairs.removeAt(idx);
      } else {
        idx++;
      }
    }

    _currentRoundPairs = chosen;
    _missedIdsInRound.clear();
    _matchedPairsCount = 0;
    _wrongAttempts = 0;
    _selectedLeft = null;
    _selectedRight = null;
    _isChecking = false;
    _lastMatchedCompleteSentence = null;
    _lastMatchedTranslation = null;

    final leftList = _currentRoundPairs.map((p) {
      return MatchCardItem(
        id: 'sl_${p.vocabId}',
        vocabId: p.vocabId,
        text: p.leftText,
        isLeft: true,
        vocabulary: p.vocabulary,
        fullSentence: p.completeEnglish,
        translationHint: p.indonesianMeaning,
        isRetry: p.isRetry,
      );
    }).toList()
      ..shuffle(Random());

    final rightList = _currentRoundPairs.map((p) {
      return MatchCardItem(
        id: 'sr_${p.vocabId}',
        vocabId: p.vocabId,
        text: p.rightText,
        isLeft: false,
        vocabulary: p.vocabulary,
        fullSentence: p.completeEnglish,
        translationHint: p.indonesianMeaning,
        isRetry: p.isRetry,
      );
    }).toList()
      ..shuffle(Random());

    setState(() {
      _leftCards = leftList;
      _rightCards = rightList;
    });
  }

  void _onCardTap(MatchCardItem card) {
    if (_isChecking || card.state == MatchCardState.matched) return;

    setState(() {
      if (card.isLeft) {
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

    if (_selectedLeft != null && _selectedRight != null) {
      _checkMatch(_selectedLeft!, _selectedRight!);
    }
  }

  Future<void> _checkMatch(MatchCardItem left, MatchCardItem right) async {
    _isChecking = true;

    final isMatch = left.vocabId == right.vocabId;

    if (isMatch) {
      final complete = left.fullSentence ?? '${left.text} ${right.text}';
      unawaited(TtsService.instance.speak(complete, rate: 0.88));

      setState(() {
        left.state = MatchCardState.matched;
        right.state = MatchCardState.matched;
        _combo++;
        if (_combo > _maxCombo) _maxCombo = _combo;
        _score += 120 + (_combo * 25);
        _matchedPairsCount++;
        _lastMatchedCompleteSentence = complete;
        _lastMatchedTranslation = left.translationHint;
        _selectedLeft = null;
        _selectedRight = null;
      });

      _isChecking = false;

      if (_matchedPairsCount >= _currentRoundPairs.length) {
        await Future.delayed(const Duration(milliseconds: 650));
        if (mounted) {
          _showRoundSuccessDialog();
        }
      }
    } else {
      // Wrong match -> record both pairs to retry in next rounds until matched cleanly!
      for (final p in _currentRoundPairs) {
        if (p.vocabId == left.vocabId || p.vocabId == right.vocabId) {
          _missedIdsInRound.add(p.vocabId);
          if (!_retryQueue.any((q) => q.vocabId == p.vocabId)) {
            _retryQueue.add(p);
          }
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
              ),
              child: SafeArea(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Container(
                      padding: const EdgeInsets.all(14),
                      decoration: BoxDecoration(
                        color: const Color(0xFFFFD166).withValues(alpha: 0.2),
                        shape: BoxShape.circle,
                      ),
                      child: const Icon(
                        Icons.military_tech_rounded,
                        color: Color(0xFFE5A100),
                        size: 40,
                      ),
                    ),
                    const SizedBox(height: 12),
                    Text(
                      'Ronde $_currentRound Selesai! 🎉',
                      style: TextStyle(
                        fontSize: 20,
                        fontWeight: FontWeight.w800,
                        color: isDark
                            ? AppColors.darkTextPrimary
                            : AppColors.lushTextPrimary,
                      ),
                    ),
                    const SizedBox(height: 6),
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
                          '🔁 ${_missedIdsInRound.length} kalimat yang sempat salah akan muncul lagi di ronde berikutnya!',
                          textAlign: TextAlign.center,
                          style: const TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w700,
                            color: Color(0xFFD97706),
                          ),
                        ),
                      )
                    else
                      Text(
                        'Semua kalimat tersambung dengan grammar yang tepat!',
                        style: TextStyle(
                          fontSize: 13,
                          color: isDark
                              ? AppColors.darkTextSecondary
                              : AppColors.lushTextSecondary,
                        ),
                        textAlign: TextAlign.center,
                      ),
                    const SizedBox(height: 18),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                      children: [
                        _buildStatBox(Icons.timer_outlined, 'Waktu',
                            _formatTime(_elapsedSeconds), isDark),
                        _buildStatBox(
                            Icons.stars_rounded, 'Skor', '$_score', isDark),
                        _buildStatBox(Icons.whatshot_rounded, 'Combo',
                            '${_maxCombo}x', isDark),
                        _buildStatBox(Icons.check_circle_outline_rounded,
                            'Akurasi', '$accuracy%', isDark),
                      ],
                    ),
                    const SizedBox(height: 18),
                    Container(
                      width: double.infinity,
                      decoration: BoxDecoration(
                        color: isDark
                            ? AppColors.darkPrimary.withValues(alpha: 0.12)
                            : AppColors.lushPrimaryLight,
                        borderRadius: BorderRadius.circular(16),
                        border: Border.all(
                          color: isDark
                              ? AppColors.darkPrimary
                              : AppColors.lushPrimary,
                        ),
                      ),
                      child: Material(
                        color: Colors.transparent,
                        child: InkWell(
                          onTap: markedDone
                              ? null
                              : () async {
                                  for (final p in _currentRoundPairs) {
                                    if (p.vocabulary.id != null &&
                                        !p.vocabulary.isMastered) {
                                      await ref
                                          .read(vocabularyNotifierProvider.notifier)
                                          .toggleMastered(p.vocabulary.id!, false);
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
                            padding: const EdgeInsets.symmetric(
                                horizontal: 16, vertical: 12),
                            child: Row(
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: [
                                Icon(
                                  markedDone
                                      ? Icons.verified_rounded
                                      : Icons.check_circle_rounded,
                                  color: isDark
                                      ? AppColors.darkPrimary
                                      : AppColors.lushPrimary,
                                  size: 20,
                                ),
                                const SizedBox(width: 8),
                                Flexible(
                                  child: Text(
                                    markedDone
                                        ? '✓ ${_currentRoundPairs.length} Kosakata Ditandai Sudah Ingat!'
                                        : 'Tandai ${_currentRoundPairs.length} Kosakata Ini "Sudah Ingat"',
                                    style: TextStyle(
                                      fontWeight: FontWeight.w700,
                                      fontSize: 12.5,
                                      color: isDark
                                          ? AppColors.darkPrimary
                                          : AppColors.lushPrimary,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(height: 14),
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
                              backgroundColor: isDark
                                  ? AppColors.darkPrimary
                                  : AppColors.lushPrimary,
                              foregroundColor:
                                  isDark ? Colors.black : Colors.white,
                              padding: const EdgeInsets.symmetric(vertical: 14),
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(14),
                              ),
                            ),
                            icon: const Icon(Icons.arrow_forward_rounded,
                                size: 20),
                            label: Text(
                              _retryQueue.isNotEmpty
                                  ? 'Ronde Berikutnya (🔁 ${_retryQueue.length} Ulang)'
                                  : 'Ronde Berikutnya',
                              style:
                                  const TextStyle(fontWeight: FontWeight.w700),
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

  Widget _buildStatBox(
      IconData icon, String label, String value, bool isDark) {
    return Column(
      children: [
        Icon(icon,
            size: 18,
            color: isDark ? AppColors.darkPrimary : AppColors.lushPrimary),
        const SizedBox(height: 4),
        Text(
          value,
          style: TextStyle(
            fontSize: 15,
            fontWeight: FontWeight.w800,
            color:
                isDark ? AppColors.darkTextPrimary : AppColors.lushTextPrimary,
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

    if (_currentRoundPairs.isEmpty) {
      return Scaffold(
        backgroundColor:
            isDark ? AppColors.darkBackground : AppColors.lushBackground,
        appBar: AppBar(title: Text(widget.title)),
        body: const Center(
          child: Padding(
            padding: EdgeInsets.all(24),
            child: Text(
              'Dibutuhkan minimal 4 kosakata dengan contoh kalimat lengkap untuk bermain.',
              textAlign: TextAlign.center,
            ),
          ),
        ),
      );
    }

    return Scaffold(
      backgroundColor:
          isDark ? AppColors.darkBackground : AppColors.lushBackground,
      appBar: AppBar(
        title: Column(
          children: [
            Text(
              widget.title,
              style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 15.5),
            ),
            Text(
              'Ronde $_currentRound • $_matchedPairsCount/${_currentRoundPairs.length} Kalimat',
              style: TextStyle(
                fontSize: 12,
                color: isDark
                    ? AppColors.darkTextSecondary
                    : AppColors.lushTextSecondary,
              ),
            ),
          ],
        ),
        centerTitle: true,
      ),
      body: SafeArea(
        child: ResponsiveContentWrapper(
          maxWidth: 960,
          child: Column(
            children: [
              // HUD
              Padding(
                padding: EdgeInsets.symmetric(
                  horizontal: isWide ? 24 : 16,
                  vertical: 10,
                ),
                child: Row(
                  children: [
                    Container(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 10, vertical: 6),
                      decoration: BoxDecoration(
                        color: isDark ? AppColors.darkCard : Colors.white,
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(
                          color: isDark
                              ? AppColors.darkBorder
                              : AppColors.lushBorder,
                        ),
                      ),
                      child: Row(
                        children: [
                          Icon(Icons.timer_outlined,
                              size: 15,
                              color: isDark
                                  ? AppColors.darkPrimary
                                  : AppColors.lushPrimary),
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
                    if (_combo > 1) ...[
                      Container(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 10, vertical: 6),
                        decoration: BoxDecoration(
                          gradient: const LinearGradient(
                            colors: [Color(0xFFFF9F1C), Color(0xFFFF4081)],
                          ),
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: Text(
                          '🔥 ${_combo}x COMBO!',
                          style: const TextStyle(
                            fontSize: 11.5,
                            fontWeight: FontWeight.w900,
                            color: Colors.white,
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                    ],
                    Container(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 12, vertical: 6),
                      decoration: BoxDecoration(
                        color: isDark ? AppColors.darkCard : Colors.white,
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(
                          color: isDark
                              ? AppColors.darkBorder
                              : AppColors.lushBorder,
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

              Padding(
                padding: EdgeInsets.symmetric(horizontal: isWide ? 24 : 16),
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(6),
                  child: LinearProgressIndicator(
                    value: _currentRoundPairs.isNotEmpty
                        ? _matchedPairsCount / _currentRoundPairs.length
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

              const SizedBox(height: 10),

              if (_lastMatchedCompleteSentence != null)
                Container(
                  margin: EdgeInsets.symmetric(horizontal: isWide ? 24 : 16),
                  padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                  decoration: BoxDecoration(
                    color: isDark
                        ? const Color(0xFF132F20)
                        : const Color(0xFFE8F5E9),
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(
                      color: const Color(0xFF4CAF50).withValues(alpha: 0.4),
                    ),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        '✓ $_lastMatchedCompleteSentence',
                        style: TextStyle(
                          fontSize: 12.5,
                          fontWeight: FontWeight.w700,
                          color: isDark
                              ? const Color(0xFFA5D6A7)
                              : const Color(0xFF2E7D32),
                        ),
                      ),
                      if (_lastMatchedTranslation != null) ...[
                        const SizedBox(height: 2),
                        Text(
                          _lastMatchedTranslation!,
                          style: TextStyle(
                            fontSize: 11.5,
                            color: isDark
                                ? AppColors.darkTextSecondary
                                : AppColors.lushTextSecondary,
                          ),
                        ),
                      ],
                    ],
                  ),
                )
              else
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 16),
                  child: Text(
                    'Cocokkan bagian awal kalimat (kiri) dengan lanjutan grammar yang tepat (kanan):',
                    style: TextStyle(
                      fontSize: 12,
                      color: isDark
                          ? AppColors.darkTextMuted
                          : AppColors.lushTextMuted,
                    ),
                    textAlign: TextAlign.center,
                  ),
                ),

              const SizedBox(height: 10),

              // Two-column sentence half matching
              Expanded(
                child: Padding(
                  padding: EdgeInsets.symmetric(horizontal: isWide ? 24 : 12),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Expanded(
                        child: Column(
                          children: [
                            Padding(
                              padding: const EdgeInsets.symmetric(vertical: 4),
                              child: Text(
                                'AWAL KALIMAT',
                                style: TextStyle(
                                  fontSize: 11,
                                  fontWeight: FontWeight.w800,
                                  letterSpacing: 0.8,
                                  color: isDark
                                      ? AppColors.darkPrimary
                                      : AppColors.lushPrimary,
                                ),
                              ),
                            ),
                            Expanded(
                              child: ListView.separated(
                                physics: const BouncingScrollPhysics(),
                                itemCount: _leftCards.length,
                                separatorBuilder: (_, _) =>
                                    const SizedBox(height: 10),
                                itemBuilder: (context, index) {
                                  final item = _leftCards[index];
                                  return _buildSentenceCard(item, isDark);
                                },
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          children: [
                            Padding(
                              padding: const EdgeInsets.symmetric(vertical: 4),
                              child: Text(
                                'LANJUTAN GRAMMAR',
                                style: TextStyle(
                                  fontSize: 11,
                                  fontWeight: FontWeight.w800,
                                  letterSpacing: 0.8,
                                  color: isDark
                                      ? const Color(0xFF81C784)
                                      : const Color(0xFF2E7D32),
                                ),
                              ),
                            ),
                            Expanded(
                              child: ListView.separated(
                                physics: const BouncingScrollPhysics(),
                                itemCount: _rightCards.length,
                                separatorBuilder: (_, _) =>
                                    const SizedBox(height: 10),
                                itemBuilder: (context, index) {
                                  final item = _rightCards[index];
                                  return _buildSentenceCard(item, isDark);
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

  Widget _buildSentenceCard(MatchCardItem item, bool isDark) {
    Color backgroundColor;
    Color borderColor;
    Color textColor;

    switch (item.state) {
      case MatchCardState.matched:
        backgroundColor = isDark
            ? const Color(0xFF132F20)
            : const Color(0xFFE8F5E9);
        borderColor =
            isDark ? const Color(0xFF2E7D32) : const Color(0xFF4CAF50);
        textColor =
            isDark ? const Color(0xFFA5D6A7) : const Color(0xFF2E7D32);
        break;
      case MatchCardState.selected:
        backgroundColor = isDark
            ? AppColors.darkPrimary.withValues(alpha: 0.18)
            : AppColors.lushPrimaryLight;
        borderColor = isDark ? AppColors.darkPrimary : AppColors.lushPrimary;
        textColor = isDark ? AppColors.darkPrimary : AppColors.lushPrimary;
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
        textColor =
            isDark ? AppColors.darkTextPrimary : AppColors.lushTextPrimary;
        break;
    }

    final isMatched = item.state == MatchCardState.matched;

    return AnimatedContainer(
      duration: const Duration(milliseconds: 220),
      width: double.infinity,
      constraints: const BoxConstraints(minHeight: 74),
      decoration: BoxDecoration(
        color: backgroundColor,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: borderColor,
          width: item.state == MatchCardState.selected ? 2.2 : 1.2,
        ),
      ),
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: isMatched ? null : () => _onCardTap(item),
          borderRadius: BorderRadius.circular(16),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                if (item.isRetry && !isMatched)
                  Container(
                    margin: const EdgeInsets.only(bottom: 4),
                    padding:
                        const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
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
                          fontSize: 12.5,
                          height: 1.35,
                          fontWeight:
                              item.isLeft ? FontWeight.w700 : FontWeight.w500,
                          color: isMatched
                              ? textColor.withValues(alpha: 0.65)
                              : textColor,
                          decoration:
                              isMatched ? TextDecoration.lineThrough : null,
                        ),
                      ),
                    ),
                    if (isMatched) ...[
                      const SizedBox(width: 6),
                      Icon(Icons.check_circle_rounded,
                          color: borderColor, size: 18),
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
