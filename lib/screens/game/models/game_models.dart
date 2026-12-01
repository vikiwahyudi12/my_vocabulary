import '../../../models/vocabulary_model.dart';

/// Enum representing the state of a tile in Word Match game
enum MatchCardState {
  idle,
  selected,
  matched,
  error,
}

/// A tile in the Word Match game
class MatchCardItem {
  final String id;
  final int vocabId;
  final String text;
  final bool isEnglish;
  final Vocabulary vocabulary;
  MatchCardState state;

  MatchCardItem({
    required this.id,
    required this.vocabId,
    required this.text,
    required this.isEnglish,
    required this.vocabulary,
    this.state = MatchCardState.idle,
  });
}

/// Model for Flash Quiz Question
class QuizQuestion {
  final Vocabulary vocabulary;
  final String correctMeaning;
  final List<String> options;
  final int correctIndex;
  int? selectedAnswerIndex;

  QuizQuestion({
    required this.vocabulary,
    required this.correctMeaning,
    required this.options,
    required this.correctIndex,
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
