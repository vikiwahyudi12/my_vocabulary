import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../core/constants/app_colors.dart';
import '../../core/responsive/responsive_layout.dart';
import '../../models/vocabulary_model.dart';
import '../../providers/vocabulary_provider.dart';
import 'flash_quiz_screen.dart';
import 'models/game_models.dart';
import 'sentence_builder_screen.dart';
import 'sentence_match_screen.dart';
import 'word_match_screen.dart';

class GameHubScreen extends ConsumerStatefulWidget {
  final String? initialTopic;

  const GameHubScreen({
    super.key,
    this.initialTopic,
  });

  @override
  ConsumerState<GameHubScreen> createState() => _GameHubScreenState();
}

class _GameHubScreenState extends ConsumerState<GameHubScreen> {
  GamePoolFilter _selectedFilter = GamePoolFilter.unmastered;
  String? _selectedTopic;

  @override
  void initState() {
    super.initState();
    if (widget.initialTopic != null) {
      _selectedFilter = GamePoolFilter.byTopic;
      _selectedTopic = widget.initialTopic;
    }
  }

  List<Vocabulary> _filterPool(List<Vocabulary> allVocabs) {
    switch (_selectedFilter) {
      case GamePoolFilter.unmastered:
        final unmastered = allVocabs.where((v) => !v.isMastered).toList();
        return unmastered.isNotEmpty ? unmastered : allVocabs;
      case GamePoolFilter.all:
        return allVocabs;
      case GamePoolFilter.favorites:
        final favs = allVocabs.where((v) => v.isFavorite).toList();
        return favs.isNotEmpty ? favs : allVocabs;
      case GamePoolFilter.byTopic:
        if (_selectedTopic != null) {
          final byTopic = allVocabs.where((v) => v.hasTopic(_selectedTopic!)).toList();
          return byTopic.isNotEmpty ? byTopic : allVocabs;
        }
        return allVocabs;
    }
  }

  void _launchWordMatch(List<Vocabulary> pool) {
    if (pool.length < 4) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Dibutuhkan minimal 4 kosakata untuk bermain game.'),
        ),
      );
      return;
    }

    String title = 'Cocokkan Pasangan Kata';
    if (_selectedFilter == GamePoolFilter.byTopic && _selectedTopic != null) {
      title = 'Cocokkan: $_selectedTopic';
    } else if (_selectedFilter == GamePoolFilter.unmastered) {
      title = 'Cocokkan: Belum Ingat';
    }

    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => WordMatchScreen(
          initialPool: pool,
          title: title,
        ),
      ),
    );
  }

  void _launchFlashQuiz(List<Vocabulary> pool) {
    if (pool.length < 4) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Dibutuhkan minimal 4 kosakata untuk kuis.'),
        ),
      );
      return;
    }

    String title = 'Kuis Kilat Kosakata';
    if (_selectedFilter == GamePoolFilter.byTopic && _selectedTopic != null) {
      title = 'Kuis: $_selectedTopic';
    } else if (_selectedFilter == GamePoolFilter.unmastered) {
      title = 'Kuis: Belum Ingat';
    }

    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => FlashQuizScreen(
          pool: pool,
          title: title,
        ),
      ),
    );
  }

  void _launchSentenceMatch(List<Vocabulary> pool) {
    final sentenceReady =
        pool.where(GrammarSentenceHelper.hasPlayableSentence).toList();
    if (sentenceReady.length < 4) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
              'Dibutuhkan minimal 4 kosakata dengan contoh kalimat lengkap untuk game ini.'),
        ),
      );
      return;
    }

    String title = 'Sambung Kalimat Grammar';
    if (_selectedFilter == GamePoolFilter.byTopic && _selectedTopic != null) {
      title = 'Sambung Kalimat: $_selectedTopic';
    } else if (_selectedFilter == GamePoolFilter.unmastered) {
      title = 'Sambung Kalimat: Belum Ingat';
    }

    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => SentenceMatchScreen(
          initialPool: sentenceReady,
          title: title,
        ),
      ),
    );
  }

  void _launchSentenceBuilder(List<Vocabulary> pool) {
    final sentenceReady =
        pool.where(GrammarSentenceHelper.hasPlayableSentence).toList();
    if (sentenceReady.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
              'Belum ada kosakata dengan contoh kalimat pada filter ini.'),
        ),
      );
      return;
    }

    String title = 'Susun 1–2 Kalimat Grammar';
    if (_selectedFilter == GamePoolFilter.byTopic && _selectedTopic != null) {
      title = 'Susun Kalimat: $_selectedTopic';
    } else if (_selectedFilter == GamePoolFilter.unmastered) {
      title = 'Susun Kalimat: Belum Ingat';
    }

    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => SentenceBuilderScreen(
          pool: sentenceReady,
          title: title,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final allVocabs = ref.watch(vocabularyNotifierProvider).value ?? [];
    final stats = ref.watch(vocabularyStatsProvider);
    final allTopics = ref.watch(allTopicsProvider);
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final isWide = Responsive.isWide(context);

    final pool = _filterPool(allVocabs);

    return Scaffold(
      backgroundColor: isDark ? AppColors.darkBackground : AppColors.lushBackground,
      appBar: AppBar(
        title: const Text(
          'Arena Game Hafalan',
          style: TextStyle(fontWeight: FontWeight.w800, fontSize: 17),
        ),
        centerTitle: true,
      ),
      body: SafeArea(
        child: ResponsiveContentWrapper(
          maxWidth: 960,
          child: ListView(
            padding: EdgeInsets.symmetric(
              horizontal: isWide ? 28 : 16,
              vertical: isWide ? 20 : 12,
            ),
            children: [
              // 1. Hero Banner
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(20),
                decoration: BoxDecoration(
                  gradient: const LinearGradient(
                    colors: [
                      Color(0xFF0F5A3E),
                      Color(0xFF1B8A60),
                    ],
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                  ),
                  borderRadius: BorderRadius.circular(22),
                  boxShadow: const [
                    BoxShadow(
                      color: Color(0x240A6847),
                      blurRadius: 16,
                      offset: Offset(0, 6),
                    ),
                  ],
                ),
                child: Row(
                  children: [
                    Container(
                      padding: const EdgeInsets.all(14),
                      decoration: BoxDecoration(
                        color: Colors.white.withValues(alpha: 0.2),
                        shape: BoxShape.circle,
                      ),
                      child: const Icon(
                        Icons.sports_esports_rounded,
                        color: Colors.white,
                        size: 36,
                      ),
                    ),
                    const SizedBox(width: 16),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Text(
                            'Belajar Hafal Lewat Game! 🎮',
                            style: TextStyle(
                              color: Colors.white,
                              fontSize: 16,
                              fontWeight: FontWeight.w800,
                              letterSpacing: -0.2,
                            ),
                          ),
                          const SizedBox(height: 4),
                          Text(
                            'Mencocokkan kata mengaktifkan ingatan visual & auditori agar kosakata IELTS cepat menempel di otak tanpa rasa bosan.',
                            style: TextStyle(
                              color: Colors.white.withValues(alpha: 0.9),
                              fontSize: 12.5,
                              height: 1.35,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),

              const SizedBox(height: 20),

              // 2. Filter Pool Selection
              Text(
                'PILIH KOSAKATA YANG INGIN DILATIH',
                style: TextStyle(
                  fontSize: 11,
                  fontWeight: FontWeight.w800,
                  letterSpacing: 0.8,
                  color: isDark ? AppColors.darkTextMuted : AppColors.lushTextMuted,
                ),
              ),
              const SizedBox(height: 8),

              SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                physics: const BouncingScrollPhysics(),
                child: Row(
                  children: [
                    _buildFilterChip(
                      label: '⏳ Belum Ingat (${stats.unmastered})',
                      isSelected: _selectedFilter == GamePoolFilter.unmastered,
                      isDark: isDark,
                      onTap: () {
                        setState(() {
                          _selectedFilter = GamePoolFilter.unmastered;
                        });
                      },
                    ),
                    const SizedBox(width: 8),
                    _buildFilterChip(
                      label: '📚 Semua Kosakata (${stats.total})',
                      isSelected: _selectedFilter == GamePoolFilter.all,
                      isDark: isDark,
                      onTap: () {
                        setState(() {
                          _selectedFilter = GamePoolFilter.all;
                        });
                      },
                    ),
                    const SizedBox(width: 8),
                    _buildFilterChip(
                      label: '⭐ Favorit (${stats.favorites})',
                      isSelected: _selectedFilter == GamePoolFilter.favorites,
                      isDark: isDark,
                      onTap: () {
                        setState(() {
                          _selectedFilter = GamePoolFilter.favorites;
                        });
                      },
                    ),
                    const SizedBox(width: 8),
                    _buildFilterChip(
                      label: _selectedTopic != null
                          ? '🏷️ Topik: $_selectedTopic'
                          : '🏷️ Pilih Topik...',
                      isSelected: _selectedFilter == GamePoolFilter.byTopic,
                      isDark: isDark,
                      onTap: () => _showTopicPicker(allTopics),
                    ),
                  ],
                ),
              ),

              const SizedBox(height: 10),

              // Pool count badge
              Text(
                'Tersedia ${pool.length} kata untuk latihan game ini',
                style: TextStyle(
                  fontSize: 12,
                  fontStyle: FontStyle.italic,
                  color: isDark ? AppColors.darkTextSecondary : AppColors.lushTextSecondary,
                ),
              ),

              const SizedBox(height: 20),

              // 3. Game Mode Cards
              Text(
                'PILIH MODE PERMAINAN',
                style: TextStyle(
                  fontSize: 11,
                  fontWeight: FontWeight.w800,
                  letterSpacing: 0.8,
                  color: isDark ? AppColors.darkTextMuted : AppColors.lushTextMuted,
                ),
              ),
              const SizedBox(height: 10),

              // Game 1: Word Match
              _buildGameModeCard(
                isDark: isDark,
                tag: 'PALING POPULER & EFEKTIF',
                tagColor: const Color(0xFF0E7A53),
                icon: Icons.join_inner_rounded,
                iconGradient: const [Color(0xFF0E7A53), Color(0xFF1B8A60)],
                title: 'Cocokkan Pasangan Kata',
                subtitle:
                    'Sentuh kata bahasa Inggris dan pasangkan dengan arti bahasa Indonesianya. Dilengkapi suara pelafalan native otomatis dan combo multiplier!',
                buttonText: 'Mulai Main Match Game ➔',
                onPlay: () => _launchWordMatch(pool),
              ),

              const SizedBox(height: 14),

              // Game 2: Flash Quiz
              _buildGameModeCard(
                isDark: isDark,
                tag: 'TANTANGAN KILAT • ULANG JIKA SALAH',
                tagColor: const Color(0xFFE5A100),
                icon: Icons.quiz_rounded,
                iconGradient: const [Color(0xFFFF9F1C), Color(0xFFFF5252)],
                title: 'Kuis Kilat 4 Pilihan',
                subtitle:
                    'Uji ketepatan dan kecepatan hafalanmu dengan memilih arti yang tepat dari 4 opsi jawaban. Soal yang salah otomatis muncul lagi sampai terjawab benar!',
                buttonText: 'Mulai Kuis Kilat ➔',
                onPlay: () => _launchFlashQuiz(pool),
              ),

              const SizedBox(height: 22),

              // Section: Sentence & Grammar Games
              Text(
                'LATIHAN KALIMAT & GRAMMAR (1–2 SENTENCE)',
                style: TextStyle(
                  fontSize: 11,
                  fontWeight: FontWeight.w800,
                  letterSpacing: 0.8,
                  color: isDark ? AppColors.darkTextMuted : AppColors.lushTextMuted,
                ),
              ),
              const SizedBox(height: 10),

              // Game 3: Sentence Grammar Match
              _buildGameModeCard(
                isDark: isDark,
                tag: 'BARU • GRAMMAR & KONTEKS',
                tagColor: const Color(0xFF0284C7),
                icon: Icons.link_rounded,
                iconGradient: const [Color(0xFF0284C7), Color(0xFF2563EB)],
                title: 'Sambung Kalimat Grammar',
                subtitle:
                    'Cocokkan bagian awal kalimat (subjek/klausa) dengan lanjutan grammar yang benar. Kalimat yang salah cocok akan diulang lebih sering sampai dikuasai!',
                buttonText: 'Mulai Sambung Kalimat ➔',
                onPlay: () => _launchSentenceMatch(pool),
              ),

              const SizedBox(height: 14),

              // Game 4: Sentence Builder (1-2 Sentences)
              _buildGameModeCard(
                isDark: isDark,
                tag: 'BARU • 1–2 KALIMAT LENGKAP',
                tagColor: const Color(0xFF7C3AED),
                icon: Icons.auto_fix_high_rounded,
                iconGradient: const [Color(0xFF7C3AED), Color(0xFF9333EA)],
                title: 'Susun 1–2 Kalimat Grammar',
                subtitle:
                    'Susun potongan kata & frasa acak menjadi 1 atau 2 kalimat berbahasa Inggris dengan tata bahasa (grammar) yang benar. Jika salah, kalimat muncul lagi sampai tepat!',
                buttonText: 'Mulai Susun Kalimat ➔',
                onPlay: () => _launchSentenceBuilder(pool),
              ),

              const SizedBox(height: 24),

              // 4. Learning Tips Card
              Container(
                padding: const EdgeInsets.all(18),
                decoration: BoxDecoration(
                  color: isDark ? AppColors.darkCard : Colors.white,
                  borderRadius: BorderRadius.circular(18),
                  border: Border.all(
                    color: isDark ? AppColors.darkBorder : AppColors.lushBorder,
                  ),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        const Icon(
                          Icons.lightbulb_rounded,
                          color: Color(0xFFFFD166),
                          size: 20,
                        ),
                        const SizedBox(width: 8),
                        Text(
                          'Tips Mengingat Kosakata Lebih Cepat',
                          style: TextStyle(
                            fontSize: 13.5,
                            fontWeight: FontWeight.w800,
                            color: isDark
                                ? AppColors.darkTextPrimary
                                : AppColors.lushTextPrimary,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    Text(
                      '• Mainkan 5–10 menit setiap hari di waktu luang.\n'
                      '• Dengarkan suara pelafalan saat mencocokkan kata dan tirukan secara lantang untuk melatih IELTS Speaking.\n'
                      '• Setelah selesai ronde, gunakan tombol "Tandai Sudah Ingat" agar kata tersebut tersimpan sebagai kata yang telah Anda kuasai.',
                      style: TextStyle(
                        fontSize: 12,
                        height: 1.5,
                        color: isDark
                            ? AppColors.darkTextSecondary
                            : AppColors.lushTextSecondary,
                      ),
                    ),
                  ],
                ),
              ),

              const SizedBox(height: 24),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildFilterChip({
    required String label,
    required bool isSelected,
    required bool isDark,
    required VoidCallback onTap,
  }) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(20),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 180),
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
        decoration: BoxDecoration(
          color: isSelected
              ? (isDark ? AppColors.darkPrimary : AppColors.lushPrimary)
              : (isDark ? AppColors.darkCard : Colors.white),
          borderRadius: BorderRadius.circular(20),
          border: Border.all(
            color: isSelected
                ? (isDark ? AppColors.darkPrimary : AppColors.lushPrimary)
                : (isDark ? AppColors.darkBorder : AppColors.lushBorder),
            width: isSelected ? 1.5 : 1,
          ),
        ),
        child: Text(
          label,
          style: TextStyle(
            fontSize: 12,
            fontWeight: isSelected ? FontWeight.w800 : FontWeight.w600,
            color: isSelected
                ? (isDark ? Colors.black : Colors.white)
                : (isDark ? AppColors.darkTextPrimary : AppColors.lushTextPrimary),
          ),
        ),
      ),
    );
  }

  Widget _buildGameModeCard({
    required bool isDark,
    required String tag,
    required Color tagColor,
    required IconData icon,
    required List<Color> iconGradient,
    required String title,
    required String subtitle,
    required String buttonText,
    required VoidCallback onPlay,
  }) {
    return Container(
      decoration: BoxDecoration(
        color: isDark ? AppColors.darkCard : Colors.white,
        borderRadius: BorderRadius.circular(22),
        border: Border.all(
          color: isDark ? AppColors.darkBorder : AppColors.lushBorder,
        ),
        boxShadow: [
          BoxShadow(
            color: isDark
                ? Colors.black.withValues(alpha: 0.2)
                : const Color(0x080A6847),
            blurRadius: 14,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                // Icon with gradient
                Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    gradient: LinearGradient(colors: iconGradient),
                    borderRadius: BorderRadius.circular(16),
                    boxShadow: [
                      BoxShadow(
                        color: iconGradient.first.withValues(alpha: 0.3),
                        blurRadius: 10,
                        offset: const Offset(0, 3),
                      ),
                    ],
                  ),
                  child: Icon(icon, color: Colors.white, size: 28),
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                        decoration: BoxDecoration(
                          color: tagColor.withValues(alpha: 0.15),
                          borderRadius: BorderRadius.circular(8),
                        ),
                        child: Text(
                          tag,
                          style: TextStyle(
                            fontSize: 10,
                            fontWeight: FontWeight.w800,
                            letterSpacing: 0.6,
                            color: tagColor,
                          ),
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        title,
                        style: TextStyle(
                          fontSize: 16,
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
            const SizedBox(height: 12),
            Text(
              subtitle,
              style: TextStyle(
                fontSize: 12.5,
                height: 1.4,
                color: isDark
                    ? AppColors.darkTextSecondary
                    : AppColors.lushTextSecondary,
              ),
            ),
            const SizedBox(height: 16),
            SizedBox(
              width: double.infinity,
              height: 44,
              child: FilledButton(
                onPressed: onPlay,
                style: FilledButton.styleFrom(
                  backgroundColor:
                      isDark ? AppColors.darkPrimary : AppColors.lushPrimary,
                  foregroundColor: isDark ? Colors.black : Colors.white,
                  elevation: 0,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(14),
                  ),
                ),
                child: Text(
                  buttonText,
                  style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 13.5),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  void _showTopicPicker(List<String> topics) {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (ctx) {
        final isDark = Theme.of(ctx).brightness == Brightness.dark;
        return SafeArea(
          child: ConstrainedBox(
            constraints: BoxConstraints(
              maxHeight: MediaQuery.of(ctx).size.height * 0.65,
            ),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 16),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Pilih Topik Kosakata',
                    style: TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.w800,
                      color: isDark ? AppColors.darkTextPrimary : AppColors.lushTextPrimary,
                    ),
                  ),
                  const SizedBox(height: 12),
                  Flexible(
                    child: ListView.builder(
                      shrinkWrap: true,
                      itemCount: topics.length,
                      itemBuilder: (context, index) {
                        final t = topics[index];
                        final isSelected = _selectedTopic == t;
                        return ListTile(
                          title: Text(t, style: const TextStyle(fontSize: 14)),
                          trailing: isSelected
                              ? const Icon(Icons.check_rounded, color: AppColors.lushPrimary)
                              : null,
                          onTap: () {
                            setState(() {
                              _selectedFilter = GamePoolFilter.byTopic;
                              _selectedTopic = t;
                            });
                            Navigator.pop(ctx);
                          },
                        );
                      },
                    ),
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }
}
