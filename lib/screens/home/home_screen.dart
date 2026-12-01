import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../core/constants/app_colors.dart';
import '../../core/responsive/responsive_layout.dart';
import '../../models/vocabulary_model.dart';
import '../../providers/theme_provider.dart';
import '../../providers/vocabulary_provider.dart';
import '../../widgets/app_logo.dart';
import '../../widgets/vocabulary_card.dart';
import '../vocabulary_detail/vocabulary_detail_screen.dart';
import '../game/game_hub_screen.dart';
import '../game/models/game_models.dart';
import '../game/word_match_screen.dart';
import '../game/flash_quiz_screen.dart';
import '../game/sentence_builder_screen.dart';
import '../game/sentence_match_screen.dart';

class HomeScreen extends ConsumerWidget {
  final VoidCallback onViewAllTap;
  final VoidCallback? onOpenGame;

  const HomeScreen({
    super.key,
    required this.onViewAllTap,
    this.onOpenGame,
  });

  void _navigateToDetail(BuildContext context, Vocabulary vocab) {
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => VocabularyDetailScreen(vocabulary: vocab),
      ),
    );
  }

  Widget _buildMultiColumnVocabs(
    BuildContext context,
    List<Vocabulary> vocabs, {
    required int columnCount,
  }) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        for (int col = 0; col < columnCount; col++) ...[
          if (col > 0) const SizedBox(width: 12),
          Expanded(
            child: Column(
              children: [
                for (int i = col; i < vocabs.length; i += columnCount)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 12),
                    child: VocabularyCard(
                      vocabulary: vocabs[i],
                      isHomeStyle: true,
                      onTap: () => _navigateToDetail(context, vocabs[i]),
                    ),
                  ),
              ],
            ),
          ),
        ],
      ],
    );
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final stats = ref.watch(vocabularyStatsProvider);
    final recentVocabs = ref.watch(recentVocabulariesProvider);
    final themeMode = ref.watch(themeModeProvider);
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final isWide = Responsive.isWide(context);

    final targetTotal = stats.total;
    final targetDone = stats.mastered;
    final remainingWords = stats.unmastered;
    final progress = stats.masteredPercentage;
    final progressPercent = (progress * 100).toInt();

    return Scaffold(
      backgroundColor: isDark ? AppColors.darkBackground : AppColors.lushBackground,
      body: SafeArea(
        child: RefreshIndicator(
          color: AppColors.lushPrimary,
          onRefresh: () async {
            await ref
                .read(vocabularyNotifierProvider.notifier)
                .loadVocabularies();
          },
          child: ResponsiveContentWrapper(
            maxWidth: 1140,
            child: ListView(
              padding: EdgeInsets.symmetric(
                horizontal: isWide ? 28 : 18,
                vertical: isWide ? 20 : 10,
              ),
              children: [
              // 1. Proportional Header: Logo + "IELTS NOTEBOOK / Kosakata Saya" + Theme Toggle
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                crossAxisAlignment: CrossAxisAlignment.center,
                children: [
                  Expanded(
                    child: Row(
                      children: [
                        // App Logo Icon
                        const AppLogo(size: 38),
                        const SizedBox(width: 12),

                        // Title & Subtitle Column (Compact & Balanced Font Size)
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Container(
                                padding: const EdgeInsets.symmetric(
                                    horizontal: 8, vertical: 2.5),
                                decoration: BoxDecoration(
                                  color: isDark
                                      ? const Color(0xFF1B3326)
                                      : AppColors.lushPrimaryLight,
                                  borderRadius: BorderRadius.circular(10),
                                ),
                                child: Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    Container(
                                      width: 5,
                                      height: 5,
                                      decoration: BoxDecoration(
                                        color: isDark
                                            ? AppColors.darkPrimary
                                            : AppColors.lushPrimary,
                                        shape: BoxShape.circle,
                                      ),
                                    ),
                                    const SizedBox(width: 4),
                                    Text(
                                      'IELTS NOTEBOOK',
                                      style: TextStyle(
                                        fontSize: 10,
                                        fontWeight: FontWeight.w800,
                                        letterSpacing: 0.4,
                                        color: isDark
                                            ? AppColors.darkPrimary
                                            : AppColors.lushPrimary,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                              const SizedBox(height: 3),
                              Text(
                                'Kosakata Saya',
                                style: TextStyle(
                                  fontSize: 21,
                                  fontWeight: FontWeight.w800,
                                  letterSpacing: -0.4,
                                  height: 1.15,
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

                  // Game Arena Button
                  InkWell(
                    onTap: () {
                      if (onOpenGame != null) {
                        onOpenGame!();
                      } else {
                        Navigator.push(
                          context,
                          MaterialPageRoute(
                            builder: (_) => const GameHubScreen(),
                          ),
                        );
                      }
                    },
                    borderRadius: BorderRadius.circular(20),
                    child: Container(
                      width: 38,
                      height: 38,
                      decoration: BoxDecoration(
                        color: isDark ? AppColors.darkCard : Colors.white,
                        shape: BoxShape.circle,
                        border: Border.all(
                          color: isDark
                              ? AppColors.darkBorder
                              : AppColors.lushBorder,
                          width: 1,
                        ),
                        boxShadow: [
                          BoxShadow(
                            color: isDark
                                ? Colors.black.withValues(alpha: 0.2)
                                : const Color(0x06103A24),
                            blurRadius: 6,
                            offset: const Offset(0, 2),
                          ),
                        ],
                      ),
                      child: Icon(
                        Icons.sports_esports_rounded,
                        size: 20,
                        color: isDark
                            ? AppColors.darkPrimary
                            : AppColors.lushPrimary,
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),

                  // Theme Toggle Button (Light / Dark mode)
                  InkWell(
                    onTap: () {
                      ref.read(themeModeProvider.notifier).toggleTheme();
                    },
                    borderRadius: BorderRadius.circular(20),
                    child: Container(
                      width: 38,
                      height: 38,
                      decoration: BoxDecoration(
                        color: isDark ? AppColors.darkCard : Colors.white,
                        shape: BoxShape.circle,
                        border: Border.all(
                          color: isDark
                              ? AppColors.darkBorder
                              : AppColors.lushBorder,
                          width: 1,
                        ),
                        boxShadow: [
                          BoxShadow(
                            color: isDark
                                ? Colors.black.withValues(alpha: 0.2)
                                : const Color(0x06103A24),
                            blurRadius: 6,
                            offset: const Offset(0, 2),
                          ),
                        ],
                      ),
                      child: Icon(
                        themeMode == ThemeMode.dark
                            ? Icons.light_mode_outlined
                            : Icons.dark_mode_outlined,
                        size: 18,
                        color: isDark
                            ? AppColors.darkPrimary
                            : AppColors.lushPrimary,
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 16),

              // 2. Target Review Hari Ini (Green Gradient Banner)
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(18),
                decoration: BoxDecoration(
                  gradient: const LinearGradient(
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                    colors: [
                      AppColors.gradientStart,
                      AppColors.gradientEnd,
                    ],
                  ),
                  borderRadius: BorderRadius.circular(20),
                  boxShadow: const [
                    BoxShadow(
                      color: Color(0x240A6847),
                      blurRadius: 14,
                      offset: Offset(0, 5),
                    ),
                  ],
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    // Top Row: Clock Icon + Title/Subtitle + Badge "3 / 10"
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.center,
                      children: [
                        Container(
                          padding: const EdgeInsets.all(7),
                          decoration: BoxDecoration(
                            color: Colors.white.withValues(alpha: 0.18),
                            borderRadius: BorderRadius.circular(10),
                          ),
                          child: const Icon(
                            Icons.access_time_rounded,
                            color: Colors.white,
                            size: 16,
                          ),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              const Text(
                                'Target Review Hari Ini',
                                style: TextStyle(
                                  color: Colors.white,
                                  fontSize: 14.5,
                                  fontWeight: FontWeight.w800,
                                  letterSpacing: -0.2,
                                ),
                              ),
                              const SizedBox(height: 2),
                              Text(
                                targetDone == 0
                                    ? '$remainingWords kata siap dihafal'
                                    : '$targetDone dari $targetTotal kata sudah diingat',
                                style: TextStyle(
                                  color: Colors.white.withValues(alpha: 0.85),
                                  fontSize: 12,
                                  fontWeight: FontWeight.w500,
                                ),
                              ),
                            ],
                          ),
                        ),
                        Container(
                          padding: const EdgeInsets.symmetric(
                              horizontal: 9, vertical: 3.5),
                          decoration: BoxDecoration(
                            color: Colors.white.withValues(alpha: 0.2),
                            borderRadius: BorderRadius.circular(12),
                          ),
                          child: Text(
                            '$targetDone / $targetTotal',
                            style: const TextStyle(
                              color: Colors.white,
                              fontSize: 12,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 14),

                    // Progress Bar
                    ClipRRect(
                      borderRadius: BorderRadius.circular(5),
                      child: LinearProgressIndicator(
                        value: progress,
                        minHeight: 5,
                        backgroundColor: Colors.white.withValues(alpha: 0.2),
                        valueColor: const AlwaysStoppedAnimation<Color>(
                            Color(0xFF6EE7B7)),
                      ),
                    ),
                    const SizedBox(height: 7),

                    // Progress Info: "30% Selesai" & "7 kata lagi"
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Text(
                          '$progressPercent% Selesai',
                          style: TextStyle(
                            color: Colors.white.withValues(alpha: 0.8),
                            fontSize: 11,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                        Text(
                          '$remainingWords kata lagi',
                          style: TextStyle(
                            color: Colors.white.withValues(alpha: 0.8),
                            fontSize: 11,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 14),

                    // Bottom Row: "⭐ Siap untuk IELTS 7.5+" & "Mulai Review >"
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        const Expanded(
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Icon(Icons.star_rounded,
                                  color: Color(0xFFFFD166), size: 15),
                              SizedBox(width: 4),
                              Flexible(
                                child: Text(
                                  'Siap untuk IELTS 7.5+',
                                  style: TextStyle(
                                    color: Colors.white,
                                    fontSize: 11.5,
                                    fontWeight: FontWeight.w700,
                                  ),
                                  overflow: TextOverflow.ellipsis,
                                ),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(width: 8),
                        InkWell(
                          onTap: () {
                            ref
                                .read(vocabularyFilterProvider.notifier)
                                .setMasteredStatus(false);
                            onViewAllTap();
                          },
                          borderRadius: BorderRadius.circular(18),
                          child: Container(
                            padding: const EdgeInsets.symmetric(
                                horizontal: 12, vertical: 6),
                            decoration: BoxDecoration(
                              color: Colors.white,
                              borderRadius: BorderRadius.circular(18),
                            ),
                            child: const Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Text(
                                  'Mulai Review',
                                  style: TextStyle(
                                    color: AppColors.lushPrimary,
                                    fontSize: 12,
                                    fontWeight: FontWeight.w800,
                                  ),
                                ),
                                SizedBox(width: 3),
                                Icon(
                                  Icons.arrow_forward_ios_rounded,
                                  size: 10,
                                  color: AppColors.lushPrimary,
                                ),
                              ],
                            ),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),

              const SizedBox(height: 14),

              // Game Arena Banner
              _buildGameBanner(context, ref, isDark),

              const SizedBox(height: 20),

              // 3. IKHTISAR KOSAKATA Section
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text(
                    'IKHTISAR KOSAKATA',
                    style: TextStyle(
                      fontSize: 11.5,
                      fontWeight: FontWeight.w800,
                      letterSpacing: 0.7,
                      color: isDark
                          ? AppColors.darkTextMuted
                          : AppColors.lushTextMuted,
                    ),
                  ),
                  Container(
                    padding:
                        const EdgeInsets.symmetric(horizontal: 8, vertical: 2.5),
                    decoration: BoxDecoration(
                      color: isDark
                          ? const Color(0xFF1B3526)
                          : AppColors.lushPrimaryLight,
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: Text(
                      '${stats.total} Total',
                      style: TextStyle(
                        fontSize: 10.5,
                        fontWeight: FontWeight.w800,
                        color: isDark
                            ? AppColors.darkPrimary
                            : AppColors.lushPrimary,
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 10),

              // Stats Cards (Row on Wide Screen, Grid on Mobile)
              if (isWide)
                Row(
                  children: [
                    Expanded(
                      child: _StatCard(
                        title: 'Total Kata',
                        count: stats.total,
                        icon: Icons.menu_book_outlined,
                        onTap: () {
                          ref.read(vocabularyFilterProvider.notifier).reset();
                          onViewAllTap();
                        },
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: _StatCard(
                        title: 'Sudah Ingat',
                        count: stats.mastered,
                        icon: Icons.check_circle_rounded,
                        iconColor: const Color(0xFF10B981),
                        onTap: () {
                          ref
                              .read(vocabularyFilterProvider.notifier)
                              .setMasteredStatus(true);
                          onViewAllTap();
                        },
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: _StatCard(
                        title: 'Belum Ingat',
                        count: stats.unmastered,
                        icon: Icons.schedule_rounded,
                        iconColor: const Color(0xFFD97706),
                        onTap: () {
                          ref
                              .read(vocabularyFilterProvider.notifier)
                              .setMasteredStatus(false);
                          onViewAllTap();
                        },
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: _StatCard(
                        title: 'Speaking',
                        count: stats.speaking,
                        icon: Icons.mic_none_rounded,
                        onTap: () {
                          ref
                              .read(vocabularyFilterProvider.notifier)
                              .setUsage('Speaking');
                          onViewAllTap();
                        },
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: _StatCard(
                        title: 'Writing',
                        count: stats.writing,
                        icon: Icons.mode_edit_outline_rounded,
                        onTap: () {
                          ref
                              .read(vocabularyFilterProvider.notifier)
                              .setUsage('Writing');
                          onViewAllTap();
                        },
                      ),
                    ),
                  ],
                )
              else ...[
                Row(
                  children: [
                    Expanded(
                      child: _StatCard(
                        title: 'Total Kata',
                        count: stats.total,
                        icon: Icons.menu_book_outlined,
                        onTap: () {
                          ref.read(vocabularyFilterProvider.notifier).reset();
                          onViewAllTap();
                        },
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: _StatCard(
                        title: 'Sudah Ingat',
                        count: stats.mastered,
                        icon: Icons.check_circle_rounded,
                        iconColor: const Color(0xFF10B981),
                        onTap: () {
                          ref
                              .read(vocabularyFilterProvider.notifier)
                              .setMasteredStatus(true);
                          onViewAllTap();
                        },
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                Row(
                  children: [
                    Expanded(
                      child: _StatCard(
                        title: 'Belum Ingat',
                        count: stats.unmastered,
                        icon: Icons.schedule_rounded,
                        iconColor: const Color(0xFFD97706),
                        onTap: () {
                          ref
                              .read(vocabularyFilterProvider.notifier)
                              .setMasteredStatus(false);
                          onViewAllTap();
                        },
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: _StatCard(
                        title: 'Speaking',
                        count: stats.speaking,
                        icon: Icons.mic_none_rounded,
                        onTap: () {
                          ref
                              .read(vocabularyFilterProvider.notifier)
                              .setUsage('Speaking');
                          onViewAllTap();
                        },
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                Row(
                  children: [
                    Expanded(
                      child: _StatCard(
                        title: 'Writing',
                        count: stats.writing,
                        icon: Icons.mode_edit_outline_rounded,
                        onTap: () {
                          ref
                              .read(vocabularyFilterProvider.notifier)
                              .setUsage('Writing');
                          onViewAllTap();
                        },
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: _StatCard(
                        title: 'General',
                        count: stats.general,
                        icon: Icons.chat_bubble_outline_rounded,
                        onTap: () {
                          ref
                              .read(vocabularyFilterProvider.notifier)
                              .setUsage('General');
                          onViewAllTap();
                        },
                      ),
                    ),
                  ],
                ),
              ],

              const SizedBox(height: 24),

              // 4. TERBARU DITAMBAHKAN Section
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text(
                    'TERBARU DITAMBAHKAN',
                    style: TextStyle(
                      fontSize: 11.5,
                      fontWeight: FontWeight.w800,
                      letterSpacing: 0.7,
                      color: isDark
                          ? AppColors.darkTextMuted
                          : AppColors.lushTextMuted,
                    ),
                  ),
                  InkWell(
                    onTap: onViewAllTap,
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          'Semua',
                          style: TextStyle(
                            fontSize: 12.5,
                            fontWeight: FontWeight.w800,
                            color: isDark
                                ? AppColors.darkPrimary
                                : AppColors.lushPrimary,
                          ),
                        ),
                        const SizedBox(width: 2),
                        Icon(
                          Icons.arrow_forward_ios_rounded,
                          size: 10,
                          color: isDark
                              ? AppColors.darkPrimary
                              : AppColors.lushPrimary,
                        ),
                      ],
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 10),

              // Recently Added Cards
              if (recentVocabs.isEmpty)
                Container(
                  padding:
                      const EdgeInsets.symmetric(vertical: 32, horizontal: 20),
                  decoration: BoxDecoration(
                    color: isDark ? AppColors.darkCard : Colors.white,
                    borderRadius: BorderRadius.circular(18),
                    border: Border.all(
                      color:
                          isDark ? AppColors.darkBorder : AppColors.lushBorder,
                      width: 1,
                    ),
                  ),
                  child: Column(
                    children: [
                      Icon(
                        Icons.menu_book_outlined,
                        size: 32,
                        color: isDark
                            ? AppColors.darkTextMuted
                            : AppColors.lushTextMuted,
                      ),
                      const SizedBox(height: 10),
                      const Text(
                        'Belum ada kosakata',
                        style: TextStyle(
                          fontSize: 14.5,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        'Ketuk tombol + di bawah untuk menambahkan kata pertama Anda.',
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          fontSize: 12.5,
                          color: isDark
                              ? AppColors.darkTextSecondary
                              : AppColors.lushTextSecondary,
                        ),
                      ),
                    ],
                  ),
                )
              else if (isWide)
                _buildMultiColumnVocabs(
                  context,
                  recentVocabs,
                  columnCount: Responsive.isDesktop(context) ? 3 : 2,
                )
              else
                ...recentVocabs.map((vocab) {
                  return Padding(
                    padding: const EdgeInsets.only(bottom: 10),
                    child: VocabularyCard(
                      vocabulary: vocab,
                      isHomeStyle: true,
                      onTap: () => _navigateToDetail(context, vocab),
                    ),
                  );
                }),

              const SizedBox(height: 80),
            ],
          ),
        ),
      ),
    ),
  );
}

  Widget _buildGameBanner(BuildContext context, WidgetRef ref, bool isDark) {
    final vocabs = ref.watch(vocabularyNotifierProvider).value ?? [];
    final unmastered = vocabs.where((v) => !v.isMastered).toList();
    final candidatePool = unmastered.isNotEmpty ? unmastered : vocabs;

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: isDark ? AppColors.darkCard : Colors.white,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(
          color: isDark ? AppColors.darkBorder : AppColors.lushBorder,
        ),
        boxShadow: [
          BoxShadow(
            color: isDark
                ? Colors.black.withValues(alpha: 0.2)
                : const Color(0x080A6847),
            blurRadius: 12,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                padding: const EdgeInsets.all(8),
                decoration: BoxDecoration(
                  gradient: const LinearGradient(
                    colors: [Color(0xFF0E7A53), Color(0xFF1B8A60)],
                  ),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: const Icon(
                  Icons.sports_esports_rounded,
                  color: Colors.white,
                  size: 20,
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Arena Game & Kuis Hafalan',
                      style: TextStyle(
                        fontSize: 14.5,
                        fontWeight: FontWeight.w800,
                        letterSpacing: -0.2,
                        color: isDark
                            ? AppColors.darkTextPrimary
                            : AppColors.lushTextPrimary,
                      ),
                    ),
                    Text(
                      'Hafal lebih cepat & seru dengan game interaktif!',
                      style: TextStyle(
                        fontSize: 11.5,
                        color: isDark
                            ? AppColors.darkTextSecondary
                            : AppColors.lushTextSecondary,
                      ),
                    ),
                  ],
                ),
              ),
              InkWell(
                onTap: () {
                  if (onOpenGame != null) {
                    onOpenGame!();
                  } else {
                    Navigator.push(
                      context,
                      MaterialPageRoute(
                        builder: (_) => const GameHubScreen(),
                      ),
                    );
                  }
                },
                borderRadius: BorderRadius.circular(10),
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 4),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        'Semua',
                        style: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w700,
                          color: isDark
                              ? AppColors.darkPrimary
                              : AppColors.lushPrimary,
                        ),
                      ),
                      const SizedBox(width: 2),
                      Icon(
                        Icons.chevron_right_rounded,
                        size: 16,
                        color: isDark
                            ? AppColors.darkPrimary
                            : AppColors.lushPrimary,
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          Row(
            children: [
              // Button 1: Cocokkan Pasangan
              Expanded(
                child: FilledButton.icon(
                  onPressed: () {
                    if (candidatePool.length < 4) {
                      ScaffoldMessenger.of(context).showSnackBar(
                        const SnackBar(
                          content: Text('Dibutuhkan minimal 4 kosakata untuk bermain game.'),
                        ),
                      );
                      return;
                    }
                    Navigator.push(
                      context,
                      MaterialPageRoute(
                        builder: (_) => WordMatchScreen(
                          initialPool: candidatePool,
                          title: 'Cocokkan: ${unmastered.isNotEmpty ? "Belum Ingat" : "Semua Kata"}',
                        ),
                      ),
                    );
                  },
                  style: FilledButton.styleFrom(
                    backgroundColor: isDark
                        ? AppColors.darkPrimary.withValues(alpha: 0.15)
                        : AppColors.lushPrimaryLight,
                    foregroundColor:
                        isDark ? AppColors.darkPrimary : AppColors.lushPrimary,
                    elevation: 0,
                    padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 8),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12),
                      side: BorderSide(
                        color: isDark
                            ? AppColors.darkPrimary.withValues(alpha: 0.3)
                            : AppColors.lushPrimary.withValues(alpha: 0.3),
                      ),
                    ),
                  ),
                  icon: const Icon(Icons.join_inner_rounded, size: 16),
                  label: const Text(
                    'Cocokkan Kata',
                    style: TextStyle(fontSize: 12, fontWeight: FontWeight.w800),
                  ),
                ),
              ),
              const SizedBox(width: 10),
              // Button 2: Kuis Kilat
              Expanded(
                child: FilledButton.icon(
                  onPressed: () {
                    if (candidatePool.length < 4) {
                      ScaffoldMessenger.of(context).showSnackBar(
                        const SnackBar(
                          content: Text('Dibutuhkan minimal 4 kosakata untuk kuis.'),
                        ),
                      );
                      return;
                    }
                    Navigator.push(
                      context,
                      MaterialPageRoute(
                        builder: (_) => FlashQuizScreen(
                          pool: candidatePool,
                          title: 'Kuis: ${unmastered.isNotEmpty ? "Belum Ingat" : "Semua Kata"}',
                        ),
                      ),
                    );
                  },
                  style: FilledButton.styleFrom(
                    backgroundColor: isDark
                        ? const Color(0xFF2A2415)
                        : const Color(0xFFFFF8E6),
                    foregroundColor: const Color(0xFFD97706),
                    elevation: 0,
                    padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 8),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12),
                      side: BorderSide(
                        color: const Color(0xFFD97706).withValues(alpha: 0.3),
                      ),
                    ),
                  ),
                  icon: const Icon(Icons.quiz_rounded, size: 16),
                  label: const Text(
                    'Kuis Kilat',
                    style: TextStyle(fontSize: 12, fontWeight: FontWeight.w800),
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Row(
            children: [
              // Button 3: Sambung Kalimat Grammar
              Expanded(
                child: FilledButton.icon(
                  onPressed: () {
                    final sentenceReady = candidatePool
                        .where(GrammarSentenceHelper.hasPlayableSentence)
                        .toList();
                    if (sentenceReady.length < 4) {
                      ScaffoldMessenger.of(context).showSnackBar(
                        const SnackBar(
                          content: Text(
                              'Dibutuhkan minimal 4 kosakata dengan contoh kalimat.'),
                        ),
                      );
                      return;
                    }
                    Navigator.push(
                      context,
                      MaterialPageRoute(
                        builder: (_) => SentenceMatchScreen(
                          initialPool: sentenceReady,
                          title:
                              'Sambung Kalimat: ${unmastered.isNotEmpty ? "Belum Ingat" : "Semua"}',
                        ),
                      ),
                    );
                  },
                  style: FilledButton.styleFrom(
                    backgroundColor: isDark
                        ? const Color(0xFF152538)
                        : const Color(0xFFEFF6FF),
                    foregroundColor: const Color(0xFF0284C7),
                    elevation: 0,
                    padding:
                        const EdgeInsets.symmetric(vertical: 10, horizontal: 8),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12),
                      side: BorderSide(
                        color: const Color(0xFF0284C7).withValues(alpha: 0.3),
                      ),
                    ),
                  ),
                  icon: const Icon(Icons.link_rounded, size: 16),
                  label: const Text(
                    'Sambung Kalimat',
                    style: TextStyle(fontSize: 11.5, fontWeight: FontWeight.w800),
                  ),
                ),
              ),
              const SizedBox(width: 10),
              // Button 4: Susun 1-2 Kalimat Grammar
              Expanded(
                child: FilledButton.icon(
                  onPressed: () {
                    final sentenceReady = candidatePool
                        .where(GrammarSentenceHelper.hasPlayableSentence)
                        .toList();
                    if (sentenceReady.isEmpty) {
                      ScaffoldMessenger.of(context).showSnackBar(
                        const SnackBar(
                          content: Text(
                              'Belum ada kosakata dengan contoh kalimat.'),
                        ),
                      );
                      return;
                    }
                    Navigator.push(
                      context,
                      MaterialPageRoute(
                        builder: (_) => SentenceBuilderScreen(
                          pool: sentenceReady,
                          title:
                              'Susun Kalimat: ${unmastered.isNotEmpty ? "Belum Ingat" : "Semua"}',
                        ),
                      ),
                    );
                  },
                  style: FilledButton.styleFrom(
                    backgroundColor: isDark
                        ? const Color(0xFF261938)
                        : const Color(0xFFF5F3FF),
                    foregroundColor: const Color(0xFF7C3AED),
                    elevation: 0,
                    padding:
                        const EdgeInsets.symmetric(vertical: 10, horizontal: 8),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12),
                      side: BorderSide(
                        color: const Color(0xFF7C3AED).withValues(alpha: 0.3),
                      ),
                    ),
                  ),
                  icon: const Icon(Icons.auto_fix_high_rounded, size: 16),
                  label: const Text(
                    'Susun Kalimat',
                    style: TextStyle(fontSize: 11.5, fontWeight: FontWeight.w800),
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

class _StatCard extends StatelessWidget {
  final String title;
  final int count;
  final IconData icon;
  final Color? iconColor;
  final VoidCallback? onTap;

  const _StatCard({
    required this.title,
    required this.count,
    required this.icon,
    this.iconColor,
    this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;

    final card = Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
      decoration: BoxDecoration(
        color: isDark ? AppColors.darkCard : Colors.white,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(
          color: isDark ? AppColors.darkBorder : AppColors.lushBorder,
          width: 1,
        ),
        boxShadow: [
          BoxShadow(
            color: isDark
                ? Colors.black.withValues(alpha: 0.2)
                : const Color(0x060E7A53),
            blurRadius: 6,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Expanded(
                child: Text(
                  title,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 12.5,
                    fontWeight: FontWeight.w600,
                    color: isDark
                        ? AppColors.darkTextSecondary
                        : AppColors.lushTextSecondary,
                  ),
                ),
              ),
              const SizedBox(width: 6),
              Container(
                padding: const EdgeInsets.all(7),
                decoration: BoxDecoration(
                  color: isDark
                      ? const Color(0xFF1E3327)
                      : AppColors.lushIconCircle,
                  shape: BoxShape.circle,
                ),
                child: Icon(
                  icon,
                  size: 15,
                  color: iconColor ??
                      (isDark ? AppColors.darkPrimary : AppColors.lushPrimary),
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),
          Text(
            count.toString(),
            style: TextStyle(
              fontSize: 24,
              fontWeight: FontWeight.w900,
              color: isDark
                  ? AppColors.darkTextPrimary
                  : AppColors.lushTextPrimary,
              letterSpacing: -0.5,
            ),
          ),
        ],
      ),
    );

    if (onTap != null) {
      return InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(18),
        child: card,
      );
    }
    return card;
  }
}
