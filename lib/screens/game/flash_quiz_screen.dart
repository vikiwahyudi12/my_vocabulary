import 'dart:async';
import 'dart:math';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../core/constants/app_colors.dart';
import '../../core/responsive/responsive_layout.dart';
import '../../core/services/tts_service.dart';
import '../../models/vocabulary_model.dart';
import '../../providers/vocabulary_provider.dart';
import '../../widgets/badges.dart';
import 'models/game_models.dart';

class FlashQuizScreen extends ConsumerStatefulWidget {
  final List<Vocabulary> pool;
  final String title;

  const FlashQuizScreen({
    super.key,
    required this.pool,
    this.title = 'Kuis Kilat Kosakata',
  });

  @override
  ConsumerState<FlashQuizScreen> createState() => _FlashQuizScreenState();
}

class _FlashQuizScreenState extends ConsumerState<FlashQuizScreen> {
  static const int questionsCount = 10;

  late List<QuizQuestion> _questions;
  final Set<String> _masteredWordKeys = {};
  int _totalUniqueWords = 0;
  int _totalRetriesTriggered = 0;
  int _currentIndex = 0;
  int _score = 0;
  int _streak = 0;
  int _maxStreak = 0;
  bool _quizFinished = false;

  Timer? _timer;
  int _elapsedSeconds = 0;

  @override
  void initState() {
    super.initState();
    _initQuiz();
    _startTimer();
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  void _startTimer() {
    _timer = Timer.periodic(const Duration(seconds: 1), (timer) {
      if (mounted && !_quizFinished) {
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

  void _initQuiz() {
    final rand = Random();
    final shuffledPool = List<Vocabulary>.from(widget.pool)..shuffle(rand);
    final count = min(questionsCount, shuffledPool.length);
    final selectedVocabs = shuffledPool.take(count).toList();

    _questions = selectedVocabs.map((vocab) {
      // Pick 3 distractors from the remaining pool or widget.pool
      final distractors = widget.pool
          .where((v) => v.word != vocab.word && v.meaning != vocab.meaning)
          .toList()
        ..shuffle(rand);

      final otherMeanings = distractors
          .map((v) => v.meaning)
          .where((m) => m.trim().isNotEmpty)
          .toSet()
          .take(3)
          .toList();

      // If not enough distractors (edge case), pad
      while (otherMeanings.length < 3) {
        otherMeanings.add('Arti alternatif #${otherMeanings.length + 1}');
      }

      final options = [vocab.meaning, ...otherMeanings]..shuffle(rand);
      final correctIndex = options.indexOf(vocab.meaning);

      return QuizQuestion(
        vocabulary: vocab,
        correctMeaning: vocab.meaning,
        options: options,
        correctIndex: correctIndex,
      );
    }).toList();

    _masteredWordKeys.clear();
    _totalUniqueWords = _questions.length;
    _totalRetriesTriggered = 0;
    _currentIndex = 0;
    _score = 0;
    _streak = 0;
    _maxStreak = 0;
    _quizFinished = false;
  }

  QuizQuestion _buildRetryQuestion(QuizQuestion original) {
    final rand = Random();
    final vocab = original.vocabulary;
    final distractors = widget.pool
        .where((v) => v.word != vocab.word && v.meaning != vocab.meaning)
        .toList()
      ..shuffle(rand);

    final otherMeanings = distractors
        .map((v) => v.meaning)
        .where((m) => m.trim().isNotEmpty)
        .toSet()
        .take(3)
        .toList();

    while (otherMeanings.length < 3) {
      otherMeanings.add('Arti alternatif #${otherMeanings.length + 1}');
    }

    final options = [vocab.meaning, ...otherMeanings]..shuffle(rand);
    return QuizQuestion(
      vocabulary: vocab,
      correctMeaning: vocab.meaning,
      options: options,
      correctIndex: options.indexOf(vocab.meaning),
      isRetry: true,
      retryCount: original.retryCount + 1,
    );
  }

  void _onSelectOption(int index) {
    final q = _questions[_currentIndex];
    if (q.isAnswered) return;

    setState(() {
      q.selectedAnswerIndex = index;
      if (q.isCorrect) {
        _streak++;
        if (_streak > _maxStreak) _maxStreak = _streak;
        _score += 100 + (_streak * 25);
        _masteredWordKeys.add(q.vocabulary.word.toLowerCase());
        unawaited(TtsService.instance.speak(q.vocabulary.word, rate: 0.82));
      } else {
        _streak = 0;
        _totalRetriesTriggered++;
        final retryQ = _buildRetryQuestion(q);
        final insertIdx = min(_currentIndex + 3, _questions.length);
        _questions.insert(insertIdx, retryQ);
      }
    });
  }

  void _nextQuestion() {
    if (_currentIndex < _questions.length - 1) {
      setState(() {
        _currentIndex++;
      });
    } else {
      setState(() {
        _quizFinished = true;
      });
      _timer?.cancel();
    }
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final isWide = Responsive.isWide(context);

    if (_quizFinished) {
      return _buildResultScreen(isDark, isWide);
    }

    final currentQ = _questions[_currentIndex];
    final vocab = currentQ.vocabulary;

    return Scaffold(
      backgroundColor: isDark ? AppColors.darkBackground : AppColors.lushBackground,
      appBar: AppBar(
        title: Text(
          widget.title,
          style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 16),
        ),
        centerTitle: true,
        actions: [
          Padding(
            padding: const EdgeInsets.only(right: 16),
            child: Center(
              child: Text(
                '${_currentIndex + 1}/${_questions.length}',
                style: TextStyle(
                  fontWeight: FontWeight.w800,
                  fontSize: 14,
                  color: isDark ? AppColors.darkPrimary : AppColors.lushPrimary,
                ),
              ),
            ),
          ),
        ],
      ),
      body: SafeArea(
        child: ResponsiveContentWrapper(
          maxWidth: 700,
          child: Column(
            children: [
              // 1. Top HUD
              Padding(
                padding: EdgeInsets.symmetric(
                  horizontal: isWide ? 24 : 16,
                  vertical: 10,
                ),
                child: Row(
                  children: [
                    // Timer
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
                          Icon(Icons.timer_outlined,
                              size: 15,
                              color: isDark ? AppColors.darkPrimary : AppColors.lushPrimary),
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

                    const Spacer(),

                    // Streak Badge
                    if (_streak > 1) ...[
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                        decoration: BoxDecoration(
                          gradient: const LinearGradient(
                            colors: [Color(0xFFFF9F1C), Color(0xFFFF4081)],
                          ),
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: Row(
                          children: [
                            const Icon(Icons.local_fire_department_rounded,
                                size: 16, color: Colors.white),
                            const SizedBox(width: 4),
                            Text(
                              '${_streak}x STREAK',
                              style: const TextStyle(
                                fontSize: 12,
                                fontWeight: FontWeight.w900,
                                color: Colors.white,
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(width: 8),
                    ],

                    // Score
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

              // Progress Bar
              Padding(
                padding: EdgeInsets.symmetric(horizontal: isWide ? 24 : 16),
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(6),
                  child: LinearProgressIndicator(
                    value: (_currentIndex + 1) / _questions.length,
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

              const SizedBox(height: 16),

              // 2. Question Card
              Expanded(
                child: ListView(
                  padding: EdgeInsets.symmetric(horizontal: isWide ? 24 : 16),
                  children: [
                    Container(
                      padding: const EdgeInsets.all(22),
                      decoration: BoxDecoration(
                        color: isDark ? AppColors.darkCard : Colors.white,
                        borderRadius: BorderRadius.circular(22),
                        border: Border.all(
                          color: isDark ? AppColors.darkBorder : AppColors.lushBorder,
                        ),
                        boxShadow: [
                          BoxShadow(
                            color: isDark
                                ? Colors.black.withValues(alpha: 0.25)
                                : const Color(0x0A0A6847),
                            blurRadius: 12,
                            offset: const Offset(0, 4),
                          ),
                        ],
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.center,
                        children: [
                          // Level, Part of Speech, & Retry Badge
                          Wrap(
                            alignment: WrapAlignment.center,
                            spacing: 8,
                            runSpacing: 6,
                            children: [
                              LevelBadge(level: vocab.level),
                              if (vocab.partOfSpeech != null &&
                                  vocab.partOfSpeech!.isNotEmpty)
                                Container(
                                  padding: const EdgeInsets.symmetric(
                                      horizontal: 8, vertical: 3),
                                  decoration: BoxDecoration(
                                    color: isDark
                                        ? const Color(0xFF23362B)
                                        : AppColors.lushPrimaryLight,
                                    borderRadius: BorderRadius.circular(8),
                                  ),
                                  child: Text(
                                    vocab.partOfSpeech!,
                                    style: TextStyle(
                                      fontSize: 11,
                                      fontWeight: FontWeight.w700,
                                      color: isDark
                                          ? AppColors.darkPrimary
                                          : AppColors.lushPrimary,
                                    ),
                                  ),
                                ),
                              if (currentQ.isRetry)
                                Container(
                                  padding: const EdgeInsets.symmetric(
                                      horizontal: 8, vertical: 3),
                                  decoration: BoxDecoration(
                                    color: const Color(0xFFFF9F1C).withValues(alpha: 0.18),
                                    borderRadius: BorderRadius.circular(8),
                                  ),
                                  child: Text(
                                    '🔁 Soal Ulangan #${currentQ.retryCount}',
                                    style: const TextStyle(
                                      fontSize: 11,
                                      fontWeight: FontWeight.w800,
                                      color: Color(0xFFD97706),
                                    ),
                                  ),
                                ),
                            ],
                          ),
                          const SizedBox(height: 14),

                          // English Word
                          Text(
                            vocab.word,
                            style: TextStyle(
                              fontSize: 26,
                              fontWeight: FontWeight.w800,
                              letterSpacing: -0.4,
                              color: isDark
                                  ? AppColors.darkTextPrimary
                                  : AppColors.lushTextPrimary,
                            ),
                            textAlign: TextAlign.center,
                          ),

                          // Phonetic & TTS Speaker
                          if (vocab.phonetic != null && vocab.phonetic!.isNotEmpty) ...[
                            const SizedBox(height: 6),
                            Row(
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: [
                                Text(
                                  vocab.phonetic!,
                                  style: TextStyle(
                                    fontSize: 14,
                                    color: isDark
                                        ? AppColors.darkTextSecondary
                                        : AppColors.lushTextSecondary,
                                    fontStyle: FontStyle.italic,
                                  ),
                                ),
                                const SizedBox(width: 8),
                                IconButton(
                                  icon: Icon(
                                    Icons.volume_up_rounded,
                                    color: isDark
                                        ? AppColors.darkPrimary
                                        : AppColors.lushPrimary,
                                    size: 22,
                                  ),
                                  onPressed: () {
                                    TtsService.instance.speak(vocab.word, rate: 0.82);
                                  },
                                  tooltip: 'Dengarkan Pelafalan',
                                ),
                              ],
                            ),
                          ],

                          const SizedBox(height: 10),
                          Text(
                            'Pilihlah arti bahasa Indonesia yang paling tepat:',
                            style: TextStyle(
                              fontSize: 12,
                              color: isDark
                                  ? AppColors.darkTextMuted
                                  : AppColors.lushTextMuted,
                            ),
                          ),
                        ],
                      ),
                    ),

                    const SizedBox(height: 18),

                    // 4 Options
                    ...List.generate(currentQ.options.length, (optIndex) {
                      final optionText = currentQ.options[optIndex];
                      return Padding(
                        padding: const EdgeInsets.only(bottom: 12),
                        child: _buildOptionTile(
                          question: currentQ,
                          index: optIndex,
                          text: optionText,
                          isDark: isDark,
                          onTap: () => _onSelectOption(optIndex),
                        ),
                      );
                    }),

                    // Wrong-answer re-queue notice
                    if (currentQ.isAnswered && !currentQ.isCorrect) ...[
                      Container(
                        margin: const EdgeInsets.only(bottom: 10),
                        padding: const EdgeInsets.symmetric(
                            horizontal: 14, vertical: 10),
                        decoration: BoxDecoration(
                          color: const Color(0xFFFF9F1C).withValues(alpha: 0.15),
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(
                            color: const Color(0xFFFF9F1C).withValues(alpha: 0.45),
                          ),
                        ),
                        child: const Row(
                          children: [
                            Icon(Icons.replay_rounded,
                                size: 18, color: Color(0xFFD97706)),
                            SizedBox(width: 8),
                            Expanded(
                              child: Text(
                                'Kurang tepat — soal ini akan muncul lagi nanti sampai dijawab benar!',
                                style: TextStyle(
                                  fontSize: 12,
                                  fontWeight: FontWeight.w700,
                                  color: Color(0xFFD97706),
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],

                    // Reveal Example sentence after answering
                    if (currentQ.isAnswered &&
                        vocab.example != null &&
                        vocab.example!.isNotEmpty) ...[
                      const SizedBox(height: 6),
                      Container(
                        padding: const EdgeInsets.all(14),
                        decoration: BoxDecoration(
                          color: isDark
                              ? const Color(0xFF192A20)
                              : AppColors.lushPrimaryLight.withValues(alpha: 0.6),
                          borderRadius: BorderRadius.circular(14),
                          border: Border.all(
                            color: isDark
                                ? AppColors.darkPrimary.withValues(alpha: 0.3)
                                : AppColors.lushPrimary.withValues(alpha: 0.3),
                          ),
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              children: [
                                Icon(Icons.menu_book_rounded,
                                    size: 15,
                                    color: isDark
                                        ? AppColors.darkPrimary
                                        : AppColors.lushPrimary),
                                const SizedBox(width: 6),
                                Text(
                                  'Contoh Kalimat:',
                                  style: TextStyle(
                                    fontSize: 11,
                                    fontWeight: FontWeight.w700,
                                    color: isDark
                                        ? AppColors.darkPrimary
                                        : AppColors.lushPrimary,
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 4),
                            Text(
                              '"${vocab.example}"',
                              style: TextStyle(
                                fontSize: 13,
                                fontStyle: FontStyle.italic,
                                color: isDark
                                    ? AppColors.darkTextPrimary
                                    : AppColors.lushTextPrimary,
                              ),
                            ),
                            if (vocab.exampleTranslation != null &&
                                vocab.exampleTranslation!.isNotEmpty) ...[
                              const SizedBox(height: 2),
                              Text(
                                vocab.exampleTranslation!,
                                style: TextStyle(
                                  fontSize: 12,
                                  color: isDark
                                      ? AppColors.darkTextSecondary
                                      : AppColors.lushTextSecondary,
                                ),
                              ),
                            ],
                          ],
                        ),
                      ),
                    ],

                    const SizedBox(height: 20),
                  ],
                ),
              ),

              // Bottom "Lanjut" Button (enabled only when answered)
              if (currentQ.isAnswered)
                Padding(
                  padding: EdgeInsets.symmetric(
                    horizontal: isWide ? 24 : 16,
                    vertical: 12,
                  ),
                  child: SizedBox(
                    width: double.infinity,
                    height: 50,
                    child: FilledButton.icon(
                      onPressed: _nextQuestion,
                      style: FilledButton.styleFrom(
                        backgroundColor:
                            isDark ? AppColors.darkPrimary : AppColors.lushPrimary,
                        foregroundColor: isDark ? Colors.black : Colors.white,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(16),
                        ),
                      ),
                      icon: Icon(
                        _currentIndex == _questions.length - 1
                            ? Icons.check_circle_rounded
                            : Icons.arrow_forward_rounded,
                      ),
                      label: Text(
                        _currentIndex == _questions.length - 1
                            ? 'Lihat Hasil Kuis'
                            : 'Pertanyaan Berikutnya',
                        style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 15),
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

  Widget _buildOptionTile({
    required QuizQuestion question,
    required int index,
    required String text,
    required bool isDark,
    required VoidCallback onTap,
  }) {
    Color backgroundColor;
    Color borderColor;
    Color textColor;
    IconData? indicatorIcon;

    if (!question.isAnswered) {
      backgroundColor = isDark ? AppColors.darkCard : Colors.white;
      borderColor = isDark ? AppColors.darkBorder : AppColors.lushBorder;
      textColor = isDark ? AppColors.darkTextPrimary : AppColors.lushTextPrimary;
    } else {
      if (index == question.correctIndex) {
        // Correct answer always green
        backgroundColor = isDark ? const Color(0xFF132F20) : const Color(0xFFE8F5E9);
        borderColor = isDark ? const Color(0xFF2E7D32) : const Color(0xFF4CAF50);
        textColor = isDark ? const Color(0xFFA5D6A7) : const Color(0xFF2E7D32);
        indicatorIcon = Icons.check_circle_rounded;
      } else if (index == question.selectedAnswerIndex) {
        // Wrong choice selected by user
        backgroundColor = isDark ? const Color(0xFF381A1A) : const Color(0xFFFFEBEE);
        borderColor = Colors.redAccent;
        textColor = Colors.redAccent;
        indicatorIcon = Icons.cancel_rounded;
      } else {
        // Other choices
        backgroundColor = isDark ? AppColors.darkCard : Colors.white;
        borderColor = isDark ? AppColors.darkBorder : AppColors.lushBorder;
        textColor = isDark ? AppColors.darkTextMuted : AppColors.lushTextMuted;
      }
    }

    final letter = String.fromCharCode(65 + index); // A, B, C, D

    return AnimatedContainer(
      duration: const Duration(milliseconds: 200),
      decoration: BoxDecoration(
        color: backgroundColor,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: borderColor,
          width: question.isAnswered &&
                  (index == question.correctIndex || index == question.selectedAnswerIndex)
              ? 2.0
              : 1.2,
        ),
      ),
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: question.isAnswered ? null : onTap,
          borderRadius: BorderRadius.circular(16),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
            child: Row(
              children: [
                // Option letter badge
                Container(
                  width: 30,
                  height: 30,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    color: isDark
                        ? AppColors.darkSurface
                        : AppColors.lushPrimaryLight,
                    shape: BoxShape.circle,
                  ),
                  child: Text(
                    letter,
                    style: TextStyle(
                      fontWeight: FontWeight.w800,
                      fontSize: 13,
                      color: isDark
                          ? AppColors.darkPrimary
                          : AppColors.lushPrimary,
                    ),
                  ),
                ),
                const SizedBox(width: 14),

                // Option text
                Expanded(
                  child: Text(
                    text,
                    style: TextStyle(
                      fontSize: 14,
                      fontWeight: FontWeight.w600,
                      color: textColor,
                    ),
                  ),
                ),

                if (indicatorIcon != null) ...[
                  const SizedBox(width: 8),
                  Icon(indicatorIcon, color: borderColor, size: 22),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildResultScreen(bool isDark, bool isWide) {
    final correctCount = _questions.where((q) => q.isCorrect).length;
    final accuracy = ((correctCount / _questions.length) * 100).round();

    return Scaffold(
      backgroundColor: isDark ? AppColors.darkBackground : AppColors.lushBackground,
      appBar: AppBar(
        title: const Text('Hasil Kuis', style: TextStyle(fontWeight: FontWeight.w800)),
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
              // Result Card
              Container(
                padding: const EdgeInsets.all(24),
                decoration: BoxDecoration(
                  gradient: const LinearGradient(
                    colors: [AppColors.gradientStart, AppColors.gradientEnd],
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                  ),
                  borderRadius: BorderRadius.circular(24),
                  boxShadow: const [
                    BoxShadow(
                      color: Color(0x260A6847),
                      blurRadius: 16,
                      offset: Offset(0, 6),
                    ),
                  ],
                ),
                child: Column(
                  children: [
                    const Icon(
                      Icons.emoji_events_rounded,
                      color: Color(0xFFFFD166),
                      size: 56,
                    ),
                    const SizedBox(height: 12),
                    Text(
                      accuracy >= 80 ? 'Luar Biasa! 🎯' : 'Kuis Selesai! 👍',
                      style: const TextStyle(
                        fontSize: 22,
                        fontWeight: FontWeight.w800,
                        color: Colors.white,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      'Semua ${_masteredWordKeys.length} dari $_totalUniqueWords kata berhasil dijawab benar!',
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

                    // Stats in banner
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceAround,
                      children: [
                        _buildBannerStat('Skor', '$_score'),
                        _buildBannerStat('Akurasi', '$accuracy%'),
                        _buildBannerStat('Streak', '${_maxStreak}x'),
                        _buildBannerStat('Waktu', _formatTime(_elapsedSeconds)),
                      ],
                    ),
                  ],
                ),
              ),

              const SizedBox(height: 18),

              // Action: Mark all correct as Mastered
              if (correctCount > 0)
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
                      onTap: () async {
                        final messenger = ScaffoldMessenger.of(context);
                        int marked = 0;
                        for (final q in _questions) {
                          if (q.isCorrect && q.vocabulary.id != null && !q.vocabulary.isMastered) {
                            await ref
                                .read(vocabularyNotifierProvider.notifier)
                                .toggleMastered(q.vocabulary.id!, false);
                            marked++;
                          }
                        }
                        if (mounted) {
                          messenger.showSnackBar(
                            SnackBar(
                              content: Text('✓ $marked kata berhasil ditandai Sudah Ingat!'),
                            ),
                          );
                        }
                      },
                      borderRadius: BorderRadius.circular(16),
                      child: Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
                        child: Row(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Icon(Icons.check_circle_rounded,
                                color: isDark ? AppColors.darkPrimary : AppColors.lushPrimary),
                            const SizedBox(width: 8),
                            Text(
                              'Tandai $correctCount Kata Benar sebagai "Sudah Ingat"',
                              style: TextStyle(
                                fontWeight: FontWeight.w700,
                                fontSize: 13,
                                color: isDark ? AppColors.darkPrimary : AppColors.lushPrimary,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),

              const SizedBox(height: 20),

              // Review Section Header
              Text(
                'Tinjauan Kata yang Diuji',
                style: TextStyle(
                  fontSize: 15,
                  fontWeight: FontWeight.w800,
                  color: isDark ? AppColors.darkTextPrimary : AppColors.lushTextPrimary,
                ),
              ),
              const SizedBox(height: 10),

              // List of tested words
              ..._questions.map((q) {
                final v = q.vocabulary;
                return Container(
                  margin: const EdgeInsets.only(bottom: 8),
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: isDark ? AppColors.darkCard : Colors.white,
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(
                      color: isDark ? AppColors.darkBorder : AppColors.lushBorder,
                    ),
                  ),
                  child: Row(
                    children: [
                      Icon(
                        q.isCorrect ? Icons.check_circle_rounded : Icons.cancel_rounded,
                        color: q.isCorrect ? const Color(0xFF4CAF50) : Colors.redAccent,
                        size: 20,
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              v.word,
                              style: TextStyle(
                                fontWeight: FontWeight.w700,
                                fontSize: 13.5,
                                color: isDark
                                    ? AppColors.darkTextPrimary
                                    : AppColors.lushTextPrimary,
                              ),
                            ),
                            Text(
                              v.meaning,
                              style: TextStyle(
                                fontSize: 12,
                                color: isDark
                                    ? AppColors.darkTextSecondary
                                    : AppColors.lushTextSecondary,
                              ),
                            ),
                          ],
                        ),
                      ),
                      IconButton(
                        icon: const Icon(Icons.volume_up_rounded, size: 18),
                        onPressed: () {
                          TtsService.instance.speak(v.word, rate: 0.82);
                        },
                      ),
                    ],
                  ),
                );
              }),

              const SizedBox(height: 24),

              // Action buttons: Replay / Return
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
                          _initQuiz();
                          _elapsedSeconds = 0;
                          _startTimer();
                        });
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
                      icon: const Icon(Icons.refresh_rounded, size: 20),
                      label: const Text(
                        'Main Kuis Lagi',
                        style: TextStyle(fontWeight: FontWeight.w700),
                      ),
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

  Widget _buildBannerStat(String label, String value) {
    return Column(
      children: [
        Text(
          value,
          style: const TextStyle(
            color: Colors.white,
            fontSize: 18,
            fontWeight: FontWeight.w800,
          ),
        ),
        Text(
          label,
          style: TextStyle(
            color: Colors.white.withValues(alpha: 0.8),
            fontSize: 11,
          ),
        ),
      ],
    );
  }
}
