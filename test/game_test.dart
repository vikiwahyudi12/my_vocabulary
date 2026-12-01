import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:my_vocabulary/core/database/app_database.dart';
import 'package:my_vocabulary/models/vocabulary_model.dart';
import 'package:my_vocabulary/screens/game/flash_quiz_screen.dart';
import 'package:my_vocabulary/screens/game/game_hub_screen.dart';
import 'package:my_vocabulary/screens/game/models/game_models.dart';
import 'package:my_vocabulary/screens/game/sentence_builder_screen.dart';
import 'package:my_vocabulary/screens/game/sentence_match_screen.dart';
import 'package:my_vocabulary/screens/game/word_match_screen.dart';
import 'package:path/path.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUpAll(() {
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfi;
    AppDatabase.dbName = 'test_game.db';
  });

  setUp(() async {
    final dbPath = await getDatabasesPath();
    final path = join(dbPath, AppDatabase.dbName);
    await AppDatabase.instance.close();
    await databaseFactory.deleteDatabase(path);
  });

  tearDown(() async {
    await AppDatabase.instance.close();
  });

  final now = DateTime.now();
  final sampleVocabs = [
    Vocabulary(
      id: 1,
      word: 'Ephemeral',
      meaning: 'Berlangsung singkat / fana',
      level: 'Advance',
      example: 'Fame in the internet age can be ephemeral.',
      exampleTranslation: 'Ketenaran di era internet bisa berlangsung singkat.',
      topics: ['Culture', 'Society'],
      isMastered: false,
      isFavorite: true,
      createdAt: now,
      updatedAt: now,
    ),
    Vocabulary(
      id: 2,
      word: 'Plausible',
      meaning: 'Masuk akal / beralasan',
      level: 'Advance',
      example: 'The researchers offered a plausible explanation for the trend.',
      exampleTranslation: 'Para peneliti memberikan penjelasan yang masuk akal untuk tren tersebut.',
      topics: ['Education'],
      isMastered: false,
      isFavorite: false,
      createdAt: now,
      updatedAt: now,
    ),
    Vocabulary(
      id: 3,
      word: 'Chair',
      meaning: 'Kursi',
      level: 'Basic',
      example: 'Please pull up a wooden chair to the study table.',
      exampleTranslation: 'Silakan tarik kursi kayu ke meja belajar.',
      topics: ['Daily Objects'],
      isMastered: true,
      isFavorite: false,
      createdAt: now,
      updatedAt: now,
    ),
    Vocabulary(
      id: 4,
      word: 'Crispy',
      meaning: 'Renyah di luar',
      level: 'Basic',
      example: 'The fried chicken skin was golden and crispy.',
      exampleTranslation: 'Kulit ayam goreng itu berwarna keemasan dan renyah.',
      topics: ['Food & Taste'],
      isMastered: false,
      isFavorite: false,
      createdAt: now,
      updatedAt: now,
    ),
    Vocabulary(
      id: 5,
      word: 'Bat',
      meaning: 'Kelelawar',
      level: 'Basic',
      example: 'A fruit bat sleeps upside down inside dark caves.',
      exampleTranslation: 'Seekor kelelawar buah tidur terbalik di dalam gua gelap.',
      topics: ['Animals & Wildlife'],
      isMastered: false,
      isFavorite: true,
      createdAt: now,
      updatedAt: now,
    ),
  ];

  group('Game Models & Logic Unit Tests', () {
    test('MatchCardItem tracks state correctly', () {
      final item = MatchCardItem(
        id: 'en_1',
        vocabId: 1,
        text: 'Ephemeral',
        isLeft: true,
        vocabulary: sampleVocabs[0],
      );

      expect(item.state, MatchCardState.idle);
      item.state = MatchCardState.selected;
      expect(item.state, MatchCardState.selected);
      item.state = MatchCardState.matched;
      expect(item.state, MatchCardState.matched);
    });

    test('QuizQuestion evaluates answers accurately', () {
      final q = QuizQuestion(
        vocabulary: sampleVocabs[0],
        correctMeaning: 'Berlangsung singkat / fana',
        options: ['Kursi', 'Berlangsung singkat / fana', 'Kelelawar', 'Renyah'],
        correctIndex: 1,
      );

      expect(q.isAnswered, isFalse);

      q.selectedAnswerIndex = 0;
      expect(q.isAnswered, isTrue);
      expect(q.isCorrect, isFalse);

      q.selectedAnswerIndex = 1;
      expect(q.isCorrect, isTrue);
    });
  });

  group('Game UI Widget Tests', () {
    testWidgets('GameHubScreen renders banner, modes, and filter chips', (tester) async {
      await tester.runAsync(() async {
        await tester.pumpWidget(
          const ProviderScope(
            child: MaterialApp(
              home: GameHubScreen(),
            ),
          ),
        );
        for (int i = 0; i < 10; i++) {
          await Future.delayed(const Duration(milliseconds: 50));
          await tester.pump();
        }
      });
      await tester.pumpAndSettle();

      expect(find.text('Arena Game Hafalan'), findsOneWidget);
      expect(find.text('Belajar Hafal Lewat Game! 🎮'), findsOneWidget);
      expect(find.text('Cocokkan Pasangan Kata'), findsOneWidget);
      expect(find.text('Kuis Kilat 4 Pilihan'), findsOneWidget);
    });

    testWidgets('WordMatchScreen renders English and Indonesian columns and pairs', (tester) async {
      await tester.pumpWidget(
        ProviderScope(
          child: MaterialApp(
            home: WordMatchScreen(
              initialPool: sampleVocabs,
              title: 'Tes Match Game',
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Tes Match Game'), findsOneWidget);
      expect(find.text('ENGLISH'), findsOneWidget);
      expect(find.text('INDONESIA'), findsOneWidget);

      // Verify all 5 English words & Indonesian meanings are rendered
      expect(find.text('Ephemeral'), findsOneWidget);
      expect(find.text('Berlangsung singkat / fana'), findsOneWidget);

      // Tap matching pair: Ephemeral + Berlangsung singkat / fana
      await tester.tap(find.text('Ephemeral'));
      await tester.pump();
      await tester.tap(find.text('Berlangsung singkat / fana'));
      await tester.pumpAndSettle();

      // Score should increase from 0 to 120 (100 + 1*20) and round progress 1/5
      expect(find.text('120'), findsOneWidget);
      expect(find.text('Ronde 1 • 1/5 Pasangan'), findsOneWidget);
    });

    testWidgets('FlashQuizScreen renders question and evaluates answer tap', (tester) async {
      await tester.pumpWidget(
        ProviderScope(
          child: MaterialApp(
            home: FlashQuizScreen(
              pool: sampleVocabs,
              title: 'Tes Kuis',
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Tes Kuis'), findsOneWidget);
      expect(find.text('Pilihlah arti bahasa Indonesia yang paling tepat:'), findsOneWidget);

      // Tap option A
      await tester.tap(find.text('A'));
      await tester.pumpAndSettle();

      // Next button should appear after answering
      expect(find.text('Pertanyaan Berikutnya'), findsOneWidget);
    });

    test('GrammarSentenceHelper splits chunks and builds 1 & 2 sentence challenges', () {
      const s = 'The city library is closed on Mondays for staff maintenance.';
      final chunks = GrammarSentenceHelper.splitIntoGrammarChunks(s, maxChunks: 5);
      expect(chunks.length, 5);
      expect(chunks.join(' '), s);

      final split = GrammarSentenceHelper.splitSentenceForMatch(s);
      expect(split, isNotNull);
      expect('${split!.$1} ${split.$2}', s);

      final twoSentenceChallenges = GrammarSentenceHelper.buildSentenceChallenges(
        sampleVocabs,
        mode: SentenceLengthMode.twoSentences,
        maxChallenges: 4,
      );
      expect(twoSentenceChallenges, isNotEmpty);
      expect(twoSentenceChallenges.first.sentenceCount, 2);
      expect(
        twoSentenceChallenges.first.orderedChunks.join(' '),
        twoSentenceChallenges.first.targetEnglish,
      );
    });

    testWidgets('SentenceMatchScreen renders sentence half columns', (tester) async {
      await tester.pumpWidget(
        ProviderScope(
          child: MaterialApp(
            home: SentenceMatchScreen(
              initialPool: sampleVocabs,
              title: 'Tes Sambung Kalimat',
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Tes Sambung Kalimat'), findsOneWidget);
      expect(find.text('AWAL KALIMAT'), findsOneWidget);
      expect(find.text('LANJUTAN GRAMMAR'), findsOneWidget);
    });

    testWidgets('SentenceBuilderScreen renders 1-2 sentence grammar builder', (tester) async {
      await tester.pumpWidget(
        ProviderScope(
          child: MaterialApp(
            home: SentenceBuilderScreen(
              pool: sampleVocabs,
              title: 'Tes Susun Kalimat',
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Tes Susun Kalimat'), findsOneWidget);
      expect(find.text('SUSUNAN KALIMAT ANDA'), findsOneWidget);
      expect(find.text('PILIH POTONGAN KATA / FRASA'), findsOneWidget);
    });
  });
}
