import 'package:flutter/material.dart';

import '../core/app_strings.dart';
import '../core/app_theme.dart';

class OnboardingSetupScreen extends StatelessWidget {
  final VoidCallback onSignIn;
  final void Function(double monthlyLimit, bool ocrEnabled) onGetStarted;
  final double initialMonthlyLimit;

  const OnboardingSetupScreen({
    super.key,
    required this.onSignIn,
    required this.onGetStarted,
    this.initialMonthlyLimit = 4000,
  });

  @override
  Widget build(BuildContext context) {
    final s = MizaStrings.of(context);
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final background =
        isDark ? MizaColors.darkSurface : MizaColors.lightSurface;
    final text = isDark ? MizaColors.darkText : MizaColors.lightText;
    final muted = isDark ? MizaColors.darkMuted : MizaColors.lightMuted;
    final surface = isDark ? MizaColors.darkCard : MizaColors.lightCard;
    final outline = isDark ? MizaColors.darkOutline : MizaColors.lightOutline;

    final welcome = s.isFr
        ? 'Bienvenue chez Miza'
        : s.isAr
            ? 'مرحبًا بك في Miza'
            : 'Welcome to Miza';
    final aiCoach = s.isFr
        ? 'COACH IA FINANCIER'
        : s.isAr
            ? 'مدرب مالي بالذكاء الاصطناعي'
            : 'AI MONEY COACH';
    final heroTitle = s.isFr
        ? 'Rencontrez Nour.\nMaîtrisez chaque dirham.'
        : s.isAr
            ? 'تعرّف على Nour.\nتحكم في كل درهم.'
            : 'Meet Nour. Master Every Dirham.';
    final heroSubtitle = s.isFr
        ? 'Suivez votre rythme quotidien, scannez vos reçus et protégez votre budget.'
        : s.isAr
            ? 'تابع وتيرة صرفك اليومية، امسح الفواتير، واحمِ ميزانيتك.'
            : 'Track your daily pace, scan receipts, and protect your budget.';
    final safeTitle =
        s.isFr ? 'Budget sûr' : s.isAr ? 'الصرف الآمن' : 'Safe Daily';
    final safeSubtitle = s.isFr
        ? 'Découvrez ce que vous pouvez dépenser aujourd’hui'
        : s.isAr
            ? 'اعرف المبلغ الآمن للصرف اليوم'
            : 'Know what is safe to spend today';
    final ocrTitle =
        s.isFr ? 'Scan OCR' : s.isAr ? 'مسح الإيصالات' : 'Receipt OCR';
    final ocrSubtitle = s.isFr
        ? 'Numérisez vos reçus en quelques secondes'
        : s.isAr
            ? 'امسح الإيصالات في ثوانٍ'
            : 'Snap receipts in seconds';
    final nourTitle = s.isFr
        ? 'Demandez à Nour'
        : s.isAr
            ? 'اسأل Nour أي شيء'
            : 'Ask Nour Anything';
    final nourSubtitle = s.isFr
        ? 'Des conseils adaptés à vos objectifs'
        : s.isAr
            ? 'رؤى ذكية تناسب أهدافك'
            : 'Smart insights tailored to your goals';
    final getStarted = s.isFr
        ? 'Commencer →'
        : s.isAr
            ? 'ابدأ الآن ←'
            : 'Get Started →';
    final caption = s.isFr
        ? 'Prêt en quelques secondes • Portefeuille MAD intelligent'
        : s.isAr
            ? 'جاهز في ثوانٍ • محفظة MAD ذكية'
            : 'Ready in seconds • Smart MAD wallet';

    return Scaffold(
      backgroundColor: background,
      body: SafeArea(
        child: LayoutBuilder(
          builder: (context, constraints) {
            return SingleChildScrollView(
              padding: const EdgeInsets.fromLTRB(20, 12, 20, 18),
              child: ConstrainedBox(
                constraints: BoxConstraints(minHeight: constraints.maxHeight),
                child: IntrinsicHeight(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Row(
                        children: [
                          Container(
                            width: 38,
                            height: 38,
                            padding: const EdgeInsets.all(3),
                            decoration: BoxDecoration(
                              color: surface,
                              borderRadius: BorderRadius.circular(11),
                              border: Border.all(color: outline),
                            ),
                            child: ClipRRect(
                              borderRadius: BorderRadius.circular(8),
                              child: Image.asset(
                                isDark
                                    ? 'assets/logo/miza_ai_logo_dark.jpeg'
                                    : 'assets/logo/miza_ai_logo_light.jpeg',
                                fit: BoxFit.cover,
                              ),
                            ),
                          ),
                          const SizedBox(width: 10),
                          Text(
                            'Miza AI',
                            style: TextStyle(
                              color: text,
                              fontSize: 17,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                          const Spacer(),
                          TextButton(
                            onPressed: onSignIn,
                            style: TextButton.styleFrom(
                              foregroundColor: text,
                              padding: const EdgeInsets.symmetric(
                                horizontal: 10,
                                vertical: 8,
                              ),
                            ),
                            child: Text(
                              s.signIn,
                              style: TextStyle(
                                color: text,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 24),
                      Stack(
                        clipBehavior: Clip.none,
                        children: [
                          Container(
                            height: 74,
                            width: double.infinity,
                            padding: const EdgeInsets.fromLTRB(18, 10, 18, 0),
                            decoration: BoxDecoration(
                              color: MizaColors.secondary,
                              borderRadius: BorderRadius.circular(22),
                            ),
                            child: Row(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Expanded(
                                  child: Text(
                                    welcome,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: const TextStyle(
                                      color: MizaColors.onSecondary,
                                      fontSize: 12,
                                      fontWeight: FontWeight.w800,
                                    ),
                                  ),
                                ),
                                const SizedBox(width: 8),
                                Flexible(
                                  child: Text(
                                    aiCoach,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    textAlign: TextAlign.right,
                                    style: const TextStyle(
                                      color: MizaColors.onSecondary,
                                      fontSize: 9.5,
                                      fontWeight: FontWeight.w800,
                                      letterSpacing: 0.5,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                          Container(
                            width: double.infinity,
                            margin: const EdgeInsets.only(top: 38),
                            padding: const EdgeInsets.fromLTRB(22, 20, 22, 22),
                            decoration: BoxDecoration(
                              color: MizaColors.primary,
                              borderRadius: BorderRadius.circular(24),
                              boxShadow: [
                                BoxShadow(
                                  color: MizaColors.primary
                                      .withValues(alpha: isDark ? 0.18 : 0.22),
                                  blurRadius: 22,
                                  offset: const Offset(0, 10),
                                ),
                              ],
                            ),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Container(
                                  width: 38,
                                  height: 38,
                                  decoration: BoxDecoration(
                                    color: MizaColors.onPrimary
                                        .withValues(alpha: 0.16),
                                    shape: BoxShape.circle,
                                    border: Border.all(
                                      color: MizaColors.onPrimary
                                          .withValues(alpha: 0.45),
                                    ),
                                  ),
                                  child: const Icon(
                                    Icons.auto_awesome_rounded,
                                    color: MizaColors.onPrimary,
                                    size: 20,
                                  ),
                                ),
                                const SizedBox(height: 12),
                                Text(
                                  heroTitle,
                                  style: const TextStyle(
                                    color: MizaColors.onPrimary,
                                    fontSize: 24,
                                    height: 1.12,
                                    fontWeight: FontWeight.w800,
                                  ),
                                ),
                                const SizedBox(height: 8),
                                Text(
                                  heroSubtitle,
                                  style: TextStyle(
                                    color: MizaColors.onPrimary
                                        .withValues(alpha: 0.88),
                                    fontSize: 13,
                                    height: 1.35,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 18),
                      Row(
                        children: [
                          Expanded(
                            child: _ShowcaseCard(
                              surface: surface,
                              outline: outline,
                              text: text,
                              muted: muted,
                              icon: Icons.shield_outlined,
                              title: safeTitle,
                              subtitle: safeSubtitle,
                            ),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: _ShowcaseCard(
                              surface: surface,
                              outline: outline,
                              text: text,
                              muted: muted,
                              icon: Icons.document_scanner_outlined,
                              title: ocrTitle,
                              subtitle: ocrSubtitle,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 12),
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 16,
                          vertical: 14,
                        ),
                        decoration: BoxDecoration(
                          color: surface,
                          borderRadius: BorderRadius.circular(20),
                          border: Border.all(color: outline),
                        ),
                        child: Row(
                          children: [
                            Container(
                              width: 40,
                              height: 40,
                              decoration: BoxDecoration(
                                color: MizaColors.primary
                                    .withValues(alpha: 0.14),
                                shape: BoxShape.circle,
                              ),
                              child: const Icon(
                                Icons.auto_awesome_rounded,
                                color: MizaColors.primary,
                                size: 20,
                              ),
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    nourTitle,
                                    style: TextStyle(
                                      color: text,
                                      fontSize: 14,
                                      fontWeight: FontWeight.w800,
                                    ),
                                  ),
                                  const SizedBox(height: 3),
                                  Text(
                                    nourSubtitle,
                                    style: TextStyle(
                                      color: muted,
                                      fontSize: 12,
                                      height: 1.25,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            const SizedBox(width: 8),
                            const Icon(
                              Icons.check_circle_rounded,
                              color: MizaColors.success,
                              size: 21,
                            ),
                          ],
                        ),
                      ),
                      const Spacer(),
                      const SizedBox(height: 18),
                      SizedBox(
                        width: double.infinity,
                        height: 54,
                        child: ElevatedButton(
                          onPressed: () =>
                              onGetStarted(initialMonthlyLimit, true),
                          style: ElevatedButton.styleFrom(
                            backgroundColor:
                                isDark ? MizaColors.onPrimary : MizaColors.darkSurface,
                            foregroundColor:
                                isDark ? MizaColors.darkSurface : MizaColors.onPrimary,
                            elevation: 0,
                            shape: const StadiumBorder(),
                          ),
                          child: Text(
                            getStarted,
                            style: const TextStyle(
                              fontSize: 15,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(height: 9),
                      Text(
                        caption,
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          color: muted,
                          fontSize: 11,
                          fontWeight: FontWeight.w500,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            );
          },
        ),
      ),
    );
  }
}

class _ShowcaseCard extends StatelessWidget {
  final Color surface;
  final Color outline;
  final Color text;
  final Color muted;
  final IconData icon;
  final String title;
  final String subtitle;

  const _ShowcaseCard({
    required this.surface,
    required this.outline,
    required this.text,
    required this.muted,
    required this.icon,
    required this.title,
    required this.subtitle,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      height: 112,
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: surface,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: outline),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, color: MizaColors.primary, size: 22),
          const SizedBox(height: 8),
          Text(
            title,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              color: text,
              fontSize: 13,
              fontWeight: FontWeight.w800,
            ),
          ),
          const SizedBox(height: 3),
          Text(
            subtitle,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              color: muted,
              fontSize: 10.5,
              height: 1.18,
            ),
          ),
        ],
      ),
    );
  }
}
