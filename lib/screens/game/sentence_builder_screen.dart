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

class SentenceBuilderScreen extends ConsumerStatefulWidget {
  final List<Vocabulary> pool;
  final String title;
  final SentenceLengthMode initialMode;

  const SentenceBuilderScreen({
    super.key,
    required this.pool,
    this.title = 'Susun 1–2 Kalimat Grammar',
    this.initialMode = SentenceLengthMode.mixed,
  });

  @override
  ConsumerState<SentenceBuilderScreen> createState() => _SentenceBuilderScreenState();
}

class _SentenceBuilderScreenState extends ConsumerState<SentenceBuilderScreen> {
  late SentenceLengthMode _lengthMode;
  late List<SentenceChallenge> _challenges;
  final Set<String> _conqueredIds = {};
  int _totalInitialChallenges = 0;
  int _totalRetriesTriggered = 0;

  int _currentIndex = 0;
  int _score = 0;
  int _streak = 0;
  int _maxStreak = 0;
  bool _finished = false;

  // Interactive chunk state for the current challenge
  List<SentenceChunkItem> _bankChunks = [];
  List<SentenceChunkItem> _placedChunks = [];
  bool _checked = false;
  bool _isCurrentCorrect = false;
  bool _markedMastered = false;

  Timer? _timer;
  int _elapsedSeconds = 0;

  @override
  void initState() {
    super.initState();
    _lengthMode = widget.initialMode;
    _initSession();
    _startTimer();
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  void _startTimer() {
    _timer?.cancel();
    _timer = Timer.periodic(const Duration(seconds: 1), (timer) {
      if (mounted && !_finished) {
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

  void _initSession() {
    final shuffled = List<Vocabulary>.from(widget.pool)..shuffle(Random());
    _challenges = GrammarSentenceHelper.buildSentenceChallenges(
      shuffled,
      mode: _lengthMode,
      maxChallenges: 8,
    );
    _conqueredIds.clear();
    _totalInitialChallenges = _challenges.length;
    _totalRetriesTriggered = 0;
    _currentIndex = 0;
    _score = 0;
    _streak = 0;
    _maxStreak = 0;
    _finished = _challenges.isEmpty;
    _markedMastered = false;

    if (_challenges.isNotEmpty) {
      _loadCurrentChallenge();
    }
  }

  void _loadCurrentChallenge() {
    final challenge = _challenges[_currentIndex];
    final items = List.generate(
      challenge.orderedChunks.length,
      (i) => SentenceChunkItem(
        id: '${challenge.id}_$i',
        text: challenge.orderedChunks[i],
        originalIndex: i,
      ),
    )..shuffle(Random());

    // Avoid accidentally starting completely solved if > 1 chunk
    if (items.length > 1 &&
        items.map((e) => e.text).join(' ') == challenge.targetEnglish) {
      final first = items.removeAt(0);
      items.add(first);
    }

    _bankChunks = items;
    _placedChunks = [];
    _checked = false;
    _isCurrentCorrect = false;
  }

  void _onTapBankChunk(SentenceChunkItem item) {
    if (_checked) return;
    setState(() {
      _bankChunks.remove(item);
      _placedChunks.add(item);
    });
  }

  void _onTapPlacedChunk(SentenceChunkItem item) {
    if (_checked) return;
    setState(() {
      _placedChunks.remove(item);
      _bankChunks.add(item);
    });
  }

  void _resetCurrentChunks() {
    if (_checked) return;
    setState(() {
      _bankChunks.addAll(_placedChunks);
      _placedChunks.clear();
    });
  }

  void _useHintNextChunk() {
    if (_checked) return;
    final challenge = _challenges[_currentIndex];
    // Find first mismatch index in _placedChunks or next position
    int targetPos = _placedChunks.length;
    for (int i = 0; i < _placedChunks.length; i++) {
      if (_placedChunks[i].text != challenge.orderedChunks[i]) {
        // Return misplaced tail back to bank first
        final tail = _placedChunks.sublist(i);
        _bankChunks.addAll(tail);
        _placedChunks.removeRange(i, _placedChunks.length);
        targetPos = i;
        break;
      }
    }

    if (targetPos < challenge.orderedChunks.length) {
      final neededText = challenge.orderedChunks[targetPos];
      final bankMatchIdx = _bankChunks.indexWhere((c) => c.text == neededText);
      if (bankMatchIdx != -1) {
        setState(() {
          final chunk = _bankChunks.removeAt(bankMatchIdx);
          _placedChunks.add(chunk);
        });
      }
    }
  }

  void _checkAnswer() {
    if (_checked || _placedChunks.isEmpty) return;

    final challenge = _challenges[_currentIndex];
    final userSentence = _placedChunks.map((c) => c.text).join(' ').trim();
    final isCorrect = userSentence == challenge.targetEnglish;

    setState(() {
      _checked = true;
      _isCurrentCorrect = isCorrect;

      if (isCorrect) {
        _streak++;
        if (_streak > _maxStreak) _maxStreak = _streak;
        _score += (challenge.sentenceCount == 2 ? 180 : 120) + (_streak * 25);
        final baseId = challenge.id.split('_retry_').first;
        _conqueredIds.add(baseId);
        unawaited(TtsService.instance.speak(challenge.targetEnglish, rate: 0.88));
      } else {
        _streak = 0;
        _totalRetriesTriggered++;
        // Re-queue this exact sentence 2 steps later (or at the end) until solved!
        final retryItem = challenge.copyAsRetry();
        final insertIdx = min(_currentIndex + 3, _challenges.length);
        _challenges.insert(insertIdx, retryItem);
      }
    });
  }

  void _nextChallenge() {
    if (_currentIndex < _challenges.length - 1) {
      setState(() {
        _currentIndex++;
        _loadCurrentChallenge();
      });
    } else {
      setState(() {
        _finished = true;
      });
      _timer?.cancel();
    }
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final isWide = Responsive.isWide(context);

    if (_challenges.isEmpty) {
      return Scaffold(
        backgroundColor: isDark ? AppColors.darkBackground : AppColors.lushBackground,
        appBar: AppBar(title: Text(widget.title)),
        body: const Center(
          child: Padding(
            padding: EdgeInsets.all(24),
            child: Text(
              'Belum ada kosakata dengan contoh kalimat yang cukup pada filter ini.',
              textAlign: TextAlign.center,
            ),
          ),
        ),
      );
    }

    if (_finished) {
      return _buildResultScreen(isDark, isWide);
    }

    final challenge = _challenges[_currentIndex];
    final allPlaced = _bankChunks.isEmpty && _placedChunks.isNotEmpty;

    return Scaffold(
      backgroundColor: isDark ? AppColors.darkBackground : AppColors.lushBackground,
      appBar: AppBar(
        title: Column(
          children: [
            Text(
              widget.title,
              style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 15.5),
            ),
            Text(
              '${_conqueredIds.length}/$_totalInitialChallenges Kalimat Ditaklukkan',
              style: TextStyle(
                fontSize: 11.5,
                color: isDark ? AppColors.darkTextSecondary : AppColors.lushTextSecondary,
              ),
            ),
          ],
        ),
        centerTitle: true,
        actions: [
          IconButton(
            tooltip: 'Dengarkan Contoh Kalimat',
            icon: const Icon(Icons.volume_up_rounded),
            onPressed: () {
              TtsService.instance.speak(challenge.targetEnglish, rate: 0.88);
            },
          ),
        ],
      ),
      body: SafeArea(
        child: ResponsiveContentWrapper(
          maxWidth: 780,
          child: Column(
            children: [
              // 1. Mode Selector & HUD
              Padding(
                padding: EdgeInsets.symmetric(
                  horizontal: isWide ? 24 : 16,
                  vertical: 8,
                ),
                child: Column(
                  children: [
                    // Mode pills: Campuran / 1 Kalimat / 2 Kalimat
                    SingleChildScrollView(
                      scrollDirection: Axis.horizontal,
                      child: Row(
                        children: SentenceLengthMode.values.map((m) {
                          final selected = _lengthMode == m;
                          return Padding(
                            padding: const EdgeInsets.only(right: 8),
                            child: InkWell(
                              onTap: () {
                                if (_lengthMode != m) {
                                  setState(() {
                                    _lengthMode = m;
                                    _elapsedSeconds = 0;
                                    _initSession();
                                    _startTimer();
                                  });
                                }
                              },
                              borderRadius: BorderRadius.circular(18),
                              child: Container(
                                padding: const EdgeInsets.symmetric(
                                    horizontal: 12, vertical: 6),
                                decoration: BoxDecoration(
                                  color: selected
                                      ? (isDark ? AppColors.darkPrimary : AppColors.lushPrimary)
                                      : (isDark ? AppColors.darkCard : Colors.white),
                                  borderRadius: BorderRadius.circular(18),
                                  border: Border.all(
                                    color: selected
                                        ? Colors.transparent
                                        : (isDark ? AppColors.darkBorder : AppColors.lushBorder),
                                  ),
                                ),
                                child: Text(
                                  m.label,
                                  style: TextStyle(
                                    fontSize: 11.5,
                                    fontWeight: FontWeight.w700,
                                    color: selected
                                        ? (isDark ? Colors.black : Colors.white)
                                        : (isDark
                                            ? AppColors.darkTextPrimary
                                            : AppColors.lushTextPrimary),
                                  ),
                                ),
                              ),
                            ),
                          );
                        }).toList(),
                      ),
                    ),
                    const SizedBox(height: 10),

                    // HUD Row: Timer, Streak, Score
                    Row(
                      children: [
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                          decoration: BoxDecoration(
                            color: isDark ? AppColors.darkCard : Colors.white,
                            borderRadius: BorderRadius.circular(10),
                            border: Border.all(
                              color: isDark ? AppColors.darkBorder : AppColors.lushBorder,
                            ),
                          ),
                          child: Row(
                            children: [
                              Icon(Icons.timer_outlined,
                                  size: 14,
                                  color: isDark
                                      ? AppColors.darkPrimary
                                      : AppColors.lushPrimary),
                              const SizedBox(width: 4),
                              Text(
                                _formatTime(_elapsedSeconds),
                                style: TextStyle(
                                  fontSize: 12,
                                  fontWeight: FontWeight.w700,
                                  color: isDark
                                      ? AppColors.darkTextPrimary
                                      : AppColors.lushTextPrimary,
                                ),
                              ),
                            ],
                          ),
                        ),
                        const Spacer(),
                        if (_streak > 1) ...[
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                            decoration: BoxDecoration(
                              gradient: const LinearGradient(
                                colors: [Color(0xFFFF9F1C), Color(0xFFFF4081)],
                              ),
                              borderRadius: BorderRadius.circular(10),
                            ),
                            child: Text(
                              '🔥 ${_streak}x',
                              style: const TextStyle(
                                fontSize: 12,
                                fontWeight: FontWeight.w900,
                                color: Colors.white,
                              ),
                            ),
                          ),
                          const SizedBox(width: 8),
                        ],
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 5),
                          decoration: BoxDecoration(
                            color: isDark ? AppColors.darkCard : Colors.white,
                            borderRadius: BorderRadius.circular(10),
                            border: Border.all(
                              color: isDark ? AppColors.darkBorder : AppColors.lushBorder,
                            ),
                          ),
                          child: Row(
                            children: [
                              const Icon(Icons.stars_rounded,
                                  size: 15, color: Color(0xFFF4B400)),
                              const SizedBox(width: 4),
                              Text(
                                '$_score',
                                style: TextStyle(
                                  fontSize: 12.5,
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
                  ],
                ),
              ),

              // Progress Bar
              Padding(
                padding: EdgeInsets.symmetric(horizontal: isWide ? 24 : 16),
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(6),
                  child: LinearProgressIndicator(
                    value: _totalInitialChallenges > 0
                        ? (_conqueredIds.length / _totalInitialChallenges).clamp(0.0, 1.0)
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

              // 2. Main Scrollable Workspace
              Expanded(
                child: ListView(
                  padding: EdgeInsets.symmetric(horizontal: isWide ? 24 : 16),
                  children: [
                    // Clue Card (Indonesian meaning + target vocab + 1/2 sentence badge)
                    Container(
                      padding: const EdgeInsets.all(18),
                      decoration: BoxDecoration(
                        color: isDark ? AppColors.darkCard : Colors.white,
                        borderRadius: BorderRadius.circular(20),
                        border: Border.all(
                          color: isDark ? AppColors.darkBorder : AppColors.lushBorder,
                        ),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Wrap(
                            spacing: 8,
                            runSpacing: 6,
                            children: [
                              Container(
                                padding: const EdgeInsets.symmetric(
                                    horizontal: 9, vertical: 3),
                                decoration: BoxDecoration(
                                  color: challenge.sentenceCount == 2
                                      ? const Color(0xFF7C3AED).withValues(alpha: 0.14)
                                      : (isDark
                                          ? const Color(0xFF1E3528)
                                          : AppColors.lushPrimaryLight),
                                  borderRadius: BorderRadius.circular(8),
                                ),
                                child: Text(
                                  challenge.sentenceCount == 2
                                      ? '📝📝 Susun 2 Kalimat'
                                      : '📝 Susun 1 Kalimat',
                                  style: TextStyle(
                                    fontSize: 11,
                                    fontWeight: FontWeight.w800,
                                    color: challenge.sentenceCount == 2
                                        ? const Color(0xFF7C3AED)
                                        : (isDark
                                            ? AppColors.darkPrimary
                                            : AppColors.lushPrimary),
                                  ),
                                ),
                              ),
                              if (challenge.isRetry)
                                Container(
                                  padding: const EdgeInsets.symmetric(
                                      horizontal: 9, vertical: 3),
                                  decoration: BoxDecoration(
                                    color: const Color(0xFFFF9F1C).withValues(alpha: 0.18),
                                    borderRadius: BorderRadius.circular(8),
                                  ),
                                  child: Text(
                                    '🔁 Soal Ulangan #${challenge.retryCount}',
                                    style: const TextStyle(
                                      fontSize: 11,
                                      fontWeight: FontWeight.w800,
                                      color: Color(0xFFD97706),
                                    ),
                                  ),
                                ),
                              ...challenge.sourceVocabularies.map(
                                (v) => Container(
                                  padding: const EdgeInsets.symmetric(
                                      horizontal: 9, vertical: 3),
                                  decoration: BoxDecoration(
                                    color: isDark
                                        ? AppColors.darkSurface
                                        : AppColors.lushBackground,
                                    borderRadius: BorderRadius.circular(8),
                                    border: Border.all(
                                      color: isDark
                                          ? AppColors.darkBorder
                                          : AppColors.lushBorder,
                                    ),
                                  ),
                                  child: Text(
                                    'Kata: ${v.word}',
                                    style: TextStyle(
                                      fontSize: 11,
                                      fontWeight: FontWeight.w700,
                                      color: isDark
                                          ? AppColors.darkTextSecondary
                                          : AppColors.lushTextSecondary,
                                    ),
                                  ),
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 12),
                          Text(
                            'Arti Kalimat (Bahasa Indonesia):',
                            style: TextStyle(
                              fontSize: 11.5,
                              fontWeight: FontWeight.w700,
                              color: isDark
                                  ? AppColors.darkTextMuted
                                  : AppColors.lushTextMuted,
                            ),
                          ),
                          const SizedBox(height: 4),
                          Text(
                            challenge.indonesianMeaning,
                            style: TextStyle(
                              fontSize: 15,
                              fontWeight: FontWeight.w700,
                              height: 1.4,
                              color: isDark
                                  ? AppColors.darkTextPrimary
                                  : AppColors.lushTextPrimary,
                            ),
                          ),
                        ],
                      ),
                    ),

                    const SizedBox(height: 16),

                    // Answer Assembly Tray
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Text(
                          'SUSUNAN KALIMAT ANDA',
                          style: TextStyle(
                            fontSize: 11,
                            fontWeight: FontWeight.w800,
                            letterSpacing: 0.7,
                            color: isDark
                                ? AppColors.darkTextMuted
                                : AppColors.lushTextMuted,
                          ),
                        ),
                        if (!_checked)
                          Row(
                            children: [
                              TextButton.icon(
                                onPressed: _useHintNextChunk,
                                icon: const Icon(Icons.lightbulb_outline_rounded,
                                    size: 16),
                                label: const Text('Bantuan',
                                    style: TextStyle(fontSize: 12)),
                              ),
                              if (_placedChunks.isNotEmpty)
                                TextButton.icon(
                                  onPressed: _resetCurrentChunks,
                                  icon: const Icon(Icons.refresh_rounded, size: 16),
                                  label: const Text('Reset',
                                      style: TextStyle(fontSize: 12)),
                                ),
                            ],
                          ),
                      ],
                    ),
                    const SizedBox(height: 6),

                    AnimatedContainer(
                      duration: const Duration(milliseconds: 220),
                      constraints: const BoxConstraints(minHeight: 110),
                      width: double.infinity,
                      padding: const EdgeInsets.all(14),
                      decoration: BoxDecoration(
                        color: _checked
                            ? (_isCurrentCorrect
                                ? (isDark
                                    ? const Color(0xFF132F20)
                                    : const Color(0xFFE8F5E9))
                                : (isDark
                                    ? const Color(0xFF381A1A)
                                    : const Color(0xFFFFEBEE)))
                            : (isDark ? AppColors.darkSurface : Colors.white),
                        borderRadius: BorderRadius.circular(18),
                        border: Border.all(
                          color: _checked
                              ? (_isCurrentCorrect
                                  ? const Color(0xFF4CAF50)
                                  : Colors.redAccent)
                              : (isDark ? AppColors.darkBorder : AppColors.lushBorder),
                          width: _checked ? 2.0 : 1.3,
                        ),
                      ),
                      child: _placedChunks.isEmpty
                          ? Center(
                              child: Text(
                                'Ketuk potongan frasa di bawah untuk menyusun kalimat bahasa Inggris dengan grammar yang benar...',
                                textAlign: TextAlign.center,
                                style: TextStyle(
                                  fontSize: 12.5,
                                  color: isDark
                                      ? AppColors.darkTextMuted
                                      : AppColors.lushTextMuted,
                                ),
                              ),
                            )
                          : Wrap(
                              spacing: 8,
                              runSpacing: 8,
                              children: _placedChunks.map((item) {
                                return _buildChunkChip(
                                  text: item.text,
                                  isPlaced: true,
                                  isDark: isDark,
                                  onTap: () => _onTapPlacedChunk(item),
                                );
                              }).toList(),
                            ),
                    ),

                    // Feedback panel after checking
                    if (_checked) ...[
                      const SizedBox(height: 14),
                      Container(
                        padding: const EdgeInsets.all(14),
                        decoration: BoxDecoration(
                          color: _isCurrentCorrect
                              ? const Color(0xFF4CAF50).withValues(alpha: 0.12)
                              : const Color(0xFFFF9F1C).withValues(alpha: 0.15),
                          borderRadius: BorderRadius.circular(14),
                          border: Border.all(
                            color: _isCurrentCorrect
                                ? const Color(0xFF4CAF50).withValues(alpha: 0.4)
                                : const Color(0xFFFF9F1C).withValues(alpha: 0.5),
                          ),
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              children: [
                                Icon(
                                  _isCurrentCorrect
                                      ? Icons.check_circle_rounded
                                      : Icons.replay_rounded,
                                  size: 18,
                                  color: _isCurrentCorrect
                                      ? const Color(0xFF2E7D32)
                                      : const Color(0xFFD97706),
                                ),
                                const SizedBox(width: 8),
                                Expanded(
                                  child: Text(
                                    _isCurrentCorrect
                                        ? 'Grammar Benar! Hebat!'
                                        : 'Urutan grammar belum tepat — kalimat ini akan muncul lagi sampai benar!',
                                    style: TextStyle(
                                      fontSize: 12.5,
                                      fontWeight: FontWeight.w800,
                                      color: _isCurrentCorrect
                                          ? (isDark
                                              ? const Color(0xFFA5D6A7)
                                              : const Color(0xFF2E7D32))
                                          : const Color(0xFFD97706),
                                    ),
                                  ),
                                ),
                              ],
                            ),
                            if (!_isCurrentCorrect) ...[
                              const SizedBox(height: 8),
                              Text(
                                'Susunan Grammar yang Benar:',
                                style: TextStyle(
                                  fontSize: 11,
                                  fontWeight: FontWeight.w700,
                                  color: isDark
                                      ? AppColors.darkTextMuted
                                      : AppColors.lushTextMuted,
                                ),
                              ),
                              const SizedBox(height: 2),
                              Text(
                                challenge.targetEnglish,
                                style: TextStyle(
                                  fontSize: 13.5,
                                  fontWeight: FontWeight.w700,
                                  color: isDark
                                      ? AppColors.darkTextPrimary
                                      : AppColors.lushTextPrimary,
                                ),
                              ),
                            ],
                          ],
                        ),
                      ),
                    ],

                    const SizedBox(height: 18),

                    // Word / Grammar Phrase Bank
                    if (_bankChunks.isNotEmpty) ...[
                      Text(
                        'PILIH POTONGAN KATA / FRASA',
                        style: TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.w800,
                          letterSpacing: 0.7,
                          color: isDark
                              ? AppColors.darkTextMuted
                              : AppColors.lushTextMuted,
                        ),
                      ),
                      const SizedBox(height: 10),
                      Wrap(
                        spacing: 8,
                        runSpacing: 10,
                        children: _bankChunks.map((item) {
                          return _buildChunkChip(
                            text: item.text,
                            isPlaced: false,
                            isDark: isDark,
                            onTap: () => _onTapBankChunk(item),
                          );
                        }).toList(),
                      ),
                    ],

                    const SizedBox(height: 24),
                  ],
                ),
              ),

              // 3. Bottom Action Button ("Periksa Grammar" or "Lanjut")
              Padding(
                padding: EdgeInsets.symmetric(
                  horizontal: isWide ? 24 : 16,
                  vertical: 12,
                ),
                child: SizedBox(
                  width: double.infinity,
                  height: 50,
                  child: _checked
                      ? FilledButton.icon(
                          onPressed: _nextChallenge,
                          style: FilledButton.styleFrom(
                            backgroundColor: isDark
                                ? AppColors.darkPrimary
                                : AppColors.lushPrimary,
                            foregroundColor: isDark ? Colors.black : Colors.white,
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(16),
                            ),
                          ),
                          icon: Icon(
                            _currentIndex == _challenges.length - 1
                                ? Icons.emoji_events_rounded
                                : Icons.arrow_forward_rounded,
                          ),
                          label: Text(
                            _currentIndex == _challenges.length - 1
                                ? 'Lihat Hasil Latihan'
                                : 'Kalimat Berikutnya',
                            style: const TextStyle(
                                fontWeight: FontWeight.w800, fontSize: 15),
                          ),
                        )
                      : FilledButton.icon(
                          onPressed: allPlaced ? _checkAnswer : null,
                          style: FilledButton.styleFrom(
                            backgroundColor: isDark
                                ? AppColors.darkPrimary
                                : AppColors.lushPrimary,
                            foregroundColor: isDark ? Colors.black : Colors.white,
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(16),
                            ),
                          ),
                          icon: const Icon(Icons.spellcheck_rounded),
                          label: Text(
                            allPlaced
                                ? 'Periksa Grammar Kalimat'
                                : 'Susun semua potongan (${_bankChunks.length} tersisa)',
                            style: const TextStyle(
                                fontWeight: FontWeight.w800, fontSize: 14),
                          ),
                        ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildChunkChip({
    required String text,
    required bool isPlaced,
    required bool isDark,
    required VoidCallback onTap,
  }) {
    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: _checked ? null : onTap,
        borderRadius: BorderRadius.circular(12),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 9),
          decoration: BoxDecoration(
            color: isPlaced
                ? (isDark
                    ? AppColors.darkPrimary.withValues(alpha: 0.18)
                    : AppColors.lushPrimaryLight)
                : (isDark ? AppColors.darkCard : Colors.white),
            borderRadius: BorderRadius.circular(12),
            border: Border.all(
              color: isPlaced
                  ? (isDark ? AppColors.darkPrimary : AppColors.lushPrimary)
                  : (isDark ? AppColors.darkBorder : AppColors.lushBorder),
              width: isPlaced ? 1.5 : 1.2,
            ),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withValues(alpha: isDark ? 0.15 : 0.04),
                blurRadius: 4,
                offset: const Offset(0, 2),
              ),
            ],
          ),
          child: Text(
            text,
            style: TextStyle(
              fontSize: 13.5,
              fontWeight: FontWeight.w700,
              color: isPlaced
                  ? (isDark ? AppColors.darkPrimary : AppColors.lushPrimary)
                  : (isDark ? AppColors.darkTextPrimary : AppColors.lushTextPrimary),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildResultScreen(bool isDark, bool isWide) {
    final uniqueVocabs = <int, Vocabulary>{};
    for (final c in _challenges) {
      for (final v in c.sourceVocabularies) {
        if (v.id != null) uniqueVocabs[v.id!] = v;
      }
    }

    return Scaffold(
      backgroundColor: isDark ? AppColors.darkBackground : AppColors.lushBackground,
      appBar: AppBar(
        title: const Text('Hasil Susun Kalimat',
            style: TextStyle(fontWeight: FontWeight.w800)),
        centerTitle: true,
      ),
      body: SafeArea(
        child: ResponsiveContentWrapper(
          maxWidth: 700,
          child: ListView(
            padding: EdgeInsets.symmetric(
              horizontal: isWide ? 24 : 18,
              vertical: 20,
            ),
            children: [
              Container(
                padding: const EdgeInsets.all(24),
                decoration: BoxDecoration(
                  gradient: const LinearGradient(
                    colors: [AppColors.gradientStart, AppColors.gradientEnd],
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                  ),
                  borderRadius: BorderRadius.circular(24),
                ),
                child: Column(
                  children: [
                    const Icon(Icons.emoji_events_rounded,
                        color: Color(0xFFFFD166), size: 54),
                    const SizedBox(height: 12),
                    const Text(
                      'Latihan Kalimat Selesai! 🎯',
                      style: TextStyle(
                        fontSize: 21,
                        fontWeight: FontWeight.w800,
                        color: Colors.white,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      'Semua ${_conqueredIds.length} tantangan kalimat berhasil disusun dengan grammar yang benar!',
                      style: TextStyle(
                        fontSize: 13,
                        color: Colors.white.withValues(alpha: 0.9),
                      ),
                      textAlign: TextAlign.center,
                    ),
                    if (_totalRetriesTriggered > 0) ...[
                      const SizedBox(height: 6),
                      Text(
                        '🔁 $_totalRetriesTriggered kali pengulangan soal salah berhasil ditaklukkan!',
                        style: const TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w700,
                          color: Color(0xFFFFD166),
                        ),
                      ),
                    ],
                    const SizedBox(height: 20),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceAround,
                      children: [
                        _buildStat('Skor', '$_score'),
                        _buildStat('Streak', '${_maxStreak}x'),
                        _buildStat('Waktu', _formatTime(_elapsedSeconds)),
                      ],
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 18),

              if (uniqueVocabs.isNotEmpty)
                Container(
                  width: double.infinity,
                  decoration: BoxDecoration(
                    color: isDark ? AppColors.darkCard : Colors.white,
                    borderRadius: BorderRadius.circular(16),
                    border: Border.all(
                      color: isDark ? AppColors.darkBorder : AppColors.lushBorder,
                    ),
                  ),
                  child: Material(
                    color: Colors.transparent,
                    child: InkWell(
                      onTap: _markedMastered
                          ? null
                          : () async {
                              final messenger = ScaffoldMessenger.of(context);
                              int marked = 0;
                              for (final v in uniqueVocabs.values) {
                                if (v.id != null && !v.isMastered) {
                                  await ref
                                      .read(vocabularyNotifierProvider.notifier)
                                      .toggleMastered(v.id!, false);
                                  marked++;
                                }
                              }
                              if (mounted) {
                                setState(() {
                                  _markedMastered = true;
                                });
                                messenger.showSnackBar(
                                  SnackBar(
                                    content: Text(
                                        '✓ $marked kosakata ditandai Sudah Ingat!'),
                                  ),
                                );
                              }
                            },
                      borderRadius: BorderRadius.circular(16),
                      child: Padding(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 16, vertical: 14),
                        child: Row(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Icon(
                              _markedMastered
                                  ? Icons.verified_rounded
                                  : Icons.check_circle_rounded,
                              color: isDark
                                  ? AppColors.darkPrimary
                                  : AppColors.lushPrimary,
                            ),
                            const SizedBox(width: 8),
                            Text(
                              _markedMastered
                                  ? '✓ Kosakata Sudah Ditandai Ingat!'
                                  : 'Tandai ${uniqueVocabs.length} Kosakata Ini "Sudah Ingat"',
                              style: TextStyle(
                                fontWeight: FontWeight.w700,
                                fontSize: 13,
                                color: isDark
                                    ? AppColors.darkPrimary
                                    : AppColors.lushPrimary,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),

              const SizedBox(height: 24),
              Row(
                children: [
                  Expanded(
                    child: OutlinedButton(
                      onPressed: () => Navigator.pop(context),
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
                        setState(() {
                          _elapsedSeconds = 0;
                          _initSession();
                          _startTimer();
                        });
                      },
                      style: FilledButton.styleFrom(
                        backgroundColor: isDark
                            ? AppColors.darkPrimary
                            : AppColors.lushPrimary,
                        foregroundColor: isDark ? Colors.black : Colors.white,
                        padding: const EdgeInsets.symmetric(vertical: 14),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(14),
                        ),
                      ),
                      icon: const Icon(Icons.refresh_rounded, size: 20),
                      label: const Text('Main Lagi',
                          style: TextStyle(fontWeight: FontWeight.w700)),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildStat(String label, String value) {
    return Column(
      children: [
        Text(
          value,
          style: const TextStyle(
              color: Colors.white, fontSize: 18, fontWeight: FontWeight.w800),
        ),
        Text(
          label,
          style: TextStyle(
              color: Colors.white.withValues(alpha: 0.8), fontSize: 11),
        ),
      ],
    );
  }
}
