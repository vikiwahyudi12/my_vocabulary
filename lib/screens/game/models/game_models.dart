import '../../../models/vocabulary_model.dart';

/// Enum representing the state of a tile in Match games
enum MatchCardState {
  idle,
  selected,
  matched,
  error,
}

/// A tile in Word Match or Sentence Match games
class MatchCardItem {
  final String id;
  final int vocabId;
  final String text;
  final bool isLeft;
  final Vocabulary vocabulary;
  final String? fullSentence;
  final String? translationHint;
  final bool isRetry;
  MatchCardState state;

  MatchCardItem({
    required this.id,
    required this.vocabId,
    required this.text,
    required this.isLeft,
    required this.vocabulary,
    this.fullSentence,
    this.translationHint,
    this.isRetry = false,
    this.state = MatchCardState.idle,
  });

  bool get isEnglish => isLeft;
}

/// Model for Flash Quiz Question
class QuizQuestion {
  final Vocabulary vocabulary;
  final String correctMeaning;
  final List<String> options;
  final int correctIndex;
  final bool isRetry;
  final int retryCount;
  int? selectedAnswerIndex;

  QuizQuestion({
    required this.vocabulary,
    required this.correctMeaning,
    required this.options,
    required this.correctIndex,
    this.isRetry = false,
    this.retryCount = 0,
    this.selectedAnswerIndex,
  });

  bool get isAnswered => selectedAnswerIndex != null;
  bool get isCorrect => selectedAnswerIndex == correctIndex;
}

/// Filter options for game vocabulary pool
enum GamePoolFilter {
  unmastered('Belum Ingat'),
  all('Semua Kosakata'),
  favorites('Favorit'),
  byTopic('Per Topik');

  final String label;
  const GamePoolFilter(this.label);
}

/// Sentence count mode for Grammar Sentence games
enum SentenceLengthMode {
  mixed('Campuran (1–2 Kalimat)'),
  oneSentence('1 Kalimat'),
  twoSentences('2 Kalimat');

  final String label;
  const SentenceLengthMode(this.label);
}

/// A unique clickable chunk in the Sentence Builder (Grammar Scramble) game
class SentenceChunkItem {
  final String id;
  final String text;
  final int originalIndex;

  const SentenceChunkItem({
    required this.id,
    required this.text,
    required this.originalIndex,
  });
}

/// A challenge item for the Sentence Builder (1 or 2 grammatical English sentences)
class SentenceChallenge {
  final String id;
  final List<Vocabulary> sourceVocabularies;
  final String targetEnglish;
  final String indonesianMeaning;
  final int sentenceCount;
  final List<String> orderedChunks;
  final bool isRetry;
  final int retryCount;

  const SentenceChallenge({
    required this.id,
    required this.sourceVocabularies,
    required this.targetEnglish,
    required this.indonesianMeaning,
    required this.sentenceCount,
    required this.orderedChunks,
    this.isRetry = false,
    this.retryCount = 0,
  });

  SentenceChallenge copyAsRetry() {
    return SentenceChallenge(
      id: '${id}_retry_${retryCount + 1}',
      sourceVocabularies: sourceVocabularies,
      targetEnglish: targetEnglish,
      indonesianMeaning: indonesianMeaning,
      sentenceCount: sentenceCount,
      orderedChunks: orderedChunks,
      isRetry: true,
      retryCount: retryCount + 1,
    );
  }
}

/// A pair for Sentence Grammar Match (First half + Grammatical continuation)
class SentenceMatchPair {
  final int vocabId;
  final Vocabulary vocabulary;
  final String leftText;
  final String rightText;
  final String completeEnglish;
  final String indonesianMeaning;
  final bool isRetry;

  const SentenceMatchPair({
    required this.vocabId,
    required this.vocabulary,
    required this.leftText,
    required this.rightText,
    required this.completeEnglish,
    required this.indonesianMeaning,
    this.isRetry = false,
  });
}

/// Pure helper functions for grammar chunking, sentence splitting, and 1-2 sentence building
class GrammarSentenceHelper {
  /// Splits an English sentence into natural grammar chunks (4 to 6 chunks per sentence)
  /// preserving punctuation and exact word order so `chunks.join(' ') == normalizedSentence`.
  static List<String> splitIntoGrammarChunks(String sentence, {int maxChunks = 6}) {
    final normalized = sentence.trim().replaceAll(RegExp(r'\s+'), ' ');
    if (normalized.isEmpty) return [];

    final words = normalized.split(' ');
    if (words.length <= 4) {
      return words;
    }

    final targetChunks = words.length <= 6
        ? words.length
        : maxChunks.clamp(4, words.length);

    final baseSize = words.length ~/ targetChunks;
    final remainder = words.length % targetChunks;

    final chunks = <String>[];
    int cursor = 0;
    for (int i = 0; i < targetChunks; i++) {
      final size = baseSize + (i < remainder ? 1 : 0);
      if (size <= 0 || cursor >= words.length) continue;
      final end = (cursor + size).clamp(cursor, words.length);
      chunks.add(words.sublist(cursor, end).join(' '));
      cursor = end;
    }
    return chunks;
  }

  /// Splits a sentence into two grammatically natural halves for Sentence Match:
  /// Left (Subject / Opening Clause) and Right (Predicate / Grammar Continuation).
  static (String left, String right)? splitSentenceForMatch(String sentence) {
    final normalized = sentence.trim().replaceAll(RegExp(r'\s+'), ' ');
    final words = normalized.split(' ');
    if (words.length < 4) return null;

    final minSplit = (words.length * 0.35).floor().clamp(2, words.length - 2);
    final maxSplit = (words.length * 0.65).ceil().clamp(minSplit, words.length - 2);
    int splitIdx = (words.length / 2).round().clamp(minSplit, maxSplit);

    const grammarBreakStarters = {
      'is', 'are', 'was', 'were', 'has', 'have', 'had', 'can', 'could',
      'should', 'must', 'will', 'would', 'may', 'might', 'to', 'for',
      'with', 'by', 'in', 'on', 'at', 'due', 'because', 'when', 'while',
      'although', 'that', 'which', 'who', 'where',
    };

    for (int i = minSplit; i <= maxSplit; i++) {
      final prevWord = words[i - 1];
      if (prevWord.endsWith('.') || prevWord.endsWith(',') || prevWord.endsWith(';')) {
        splitIdx = i;
        break;
      }
      final currentLower = words[i].toLowerCase();
      if (grammarBreakStarters.contains(currentLower)) {
        splitIdx = i;
        break;
      }
    }

    final left = words.sublist(0, splitIdx).join(' ');
    final right = words.sublist(splitIdx).join(' ');
    if (left.isEmpty || right.isEmpty) return null;
    return (left, right);
  }

  /// Ensures a sentence ends with proper punctuation (., !, ?)
  static String ensureEndingPunctuation(String text) {
    final trimmed = text.trim();
    if (trimmed.isEmpty) return trimmed;
    final last = trimmed[trimmed.length - 1];
    if (last == '.' || last == '!' || last == '?') return trimmed;
    return '$trimmed.';
  }

  /// Checks whether a vocabulary has a real, grammatical sentence example
  static bool hasPlayableSentence(Vocabulary v) {
    final ex = v.example?.trim() ?? '';
    final tr = v.exampleTranslation?.trim() ?? '';
    if (ex.isEmpty || tr.isEmpty) return false;
    final words = ex.split(RegExp(r'\s+'));
    return words.length >= 4;
  }

  /// Builds 1-sentence or 2-sentence challenges from a list of vocabularies.
  static List<SentenceChallenge> buildSentenceChallenges(
    List<Vocabulary> pool, {
    SentenceLengthMode mode = SentenceLengthMode.mixed,
    int maxChallenges = 8,
  }) {
    final usable = pool.where(hasPlayableSentence).toList();
    if (usable.isEmpty) return [];

    final challenges = <SentenceChallenge>[];
    int i = 0;

    while (i < usable.length && challenges.length < maxChallenges) {
      final useTwoSentences = switch (mode) {
        SentenceLengthMode.oneSentence => false,
        SentenceLengthMode.twoSentences => i + 1 < usable.length,
        SentenceLengthMode.mixed => (challenges.length.isOdd) && (i + 1 < usable.length),
      };

      if (useTwoSentences) {
        final v1 = usable[i];
        int partnerIdx = i + 1;
        for (int j = i + 1; j < usable.length && j <= i + 6; j++) {
          if (usable[j].topics.any((t) => v1.topics.contains(t))) {
            partnerIdx = j;
            break;
          }
        }
        if (partnerIdx != i + 1) {
          final swap = usable[i + 1];
          usable[i + 1] = usable[partnerIdx];
          usable[partnerIdx] = swap;
        }

        final v2 = usable[i + 1];
        final s1 = ensureEndingPunctuation(v1.example!);
        final s2 = ensureEndingPunctuation(v2.example!);
        final t1 = ensureEndingPunctuation(v1.exampleTranslation!);
        final t2 = ensureEndingPunctuation(v2.exampleTranslation!);

        final chunks1 = splitIntoGrammarChunks(s1, maxChunks: 4);
        final chunks2 = splitIntoGrammarChunks(s2, maxChunks: 4);

        challenges.add(
          SentenceChallenge(
            id: 'sent2_${v1.id ?? v1.word}_${v2.id ?? v2.word}',
            sourceVocabularies: [v1, v2],
            targetEnglish: '$s1 $s2',
            indonesianMeaning: '$t1 $t2',
            sentenceCount: 2,
            orderedChunks: [...chunks1, ...chunks2],
          ),
        );
        i += 2;
      } else {
        final v1 = usable[i];
        final s1 = ensureEndingPunctuation(v1.example!);
        final t1 = ensureEndingPunctuation(v1.exampleTranslation!);
        final chunks = splitIntoGrammarChunks(s1, maxChunks: 6);

        challenges.add(
          SentenceChallenge(
            id: 'sent1_${v1.id ?? v1.word}',
            sourceVocabularies: [v1],
            targetEnglish: s1,
            indonesianMeaning: t1,
            sentenceCount: 1,
            orderedChunks: chunks,
          ),
        );
        i += 1;
      }
    }

    return challenges;
  }

  /// Builds sentence match pairs (splitting each sentence at its grammatical midpoint)
  static List<SentenceMatchPair> buildSentenceMatchPairs(
    List<Vocabulary> pool, {
    bool isRetry = false,
  }) {
    final usable = pool.where(hasPlayableSentence).toList();
    final pairs = <SentenceMatchPair>[];

    for (final v in usable) {
      final s1 = ensureEndingPunctuation(v.example!);
      final split = splitSentenceForMatch(s1);
      if (split != null) {
        pairs.add(
          SentenceMatchPair(
            vocabId: v.id ?? v.word.hashCode,
            vocabulary: v,
            leftText: split.$1,
            rightText: split.$2,
            completeEnglish: s1,
            indonesianMeaning: ensureEndingPunctuation(v.exampleTranslation!),
            isRetry: isRetry,
          ),
        );
      }
    }

    return pairs;
  }
}
