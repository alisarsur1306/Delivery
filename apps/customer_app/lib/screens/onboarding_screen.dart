import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:delivery_common/delivery_common.dart';
import 'package:delivery_ui/delivery_ui.dart';

final _t = globalTranslationService;

const _kOnboardingCompleteKey = 'onboarding_complete';

/// Marks onboarding as complete in SharedPreferences.
Future<void> markOnboardingComplete() async {
  final prefs = await SharedPreferences.getInstance();
  await prefs.setBool(_kOnboardingCompleteKey, true);
}

/// Returns true if the user has already completed onboarding.
Future<bool> isOnboardingComplete() async {
  final prefs = await SharedPreferences.getInstance();
  return prefs.getBool(_kOnboardingCompleteKey) ?? false;
}

class _OnboardingSlide {
  const _OnboardingSlide({
    required this.icon,
    required this.titleKey,
    required this.subtitleKey,
  });
  final IconData icon;
  final String titleKey;
  final String subtitleKey;
}

const _slides = [
  _OnboardingSlide(
    icon: Icons.local_dining_outlined,
    titleKey: 'customer.onboarding.welcome',
    subtitleKey: 'customer.onboarding.welcomeSubtitle',
  ),
  _OnboardingSlide(
    icon: Icons.delivery_dining_outlined,
    titleKey: 'customer.onboarding.howItWorks',
    subtitleKey: 'customer.onboarding.howItWorksSubtitle',
  ),
  _OnboardingSlide(
    icon: Icons.celebration_outlined,
    titleKey: 'customer.onboarding.getStarted',
    subtitleKey: 'customer.onboarding.getStarted',
  ),
];

class OnboardingScreen extends StatefulWidget {
  const OnboardingScreen({super.key});

  @override
  State<OnboardingScreen> createState() => _OnboardingScreenState();
}

class _OnboardingScreenState extends State<OnboardingScreen> {
  final PageController _controller = PageController();
  int _currentPage = 0;

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  Future<void> _finish() async {
    await markOnboardingComplete();
    if (!mounted) {
      return;
    }
    context.go('/');
  }

  void _next() {
    if (_currentPage < _slides.length - 1) {
      _controller.nextPage(
        duration: DesignTokens.normalDuration,
        curve: Curves.easeInOut,
      );
    } else {
      _finish();
    }
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final isLast = _currentPage == _slides.length - 1;

    return Scaffold(
      body: SafeArea(
        child: Column(
          children: [
            // Skip button — top trailing corner.
            Align(
              alignment: AlignmentDirectional.topEnd,
              child: Padding(
                padding: const EdgeInsetsDirectional.only(
                  top: DesignTokens.spacingSm,
                  end: DesignTokens.spacingMd,
                ),
                child: TextButton(
                  onPressed: _finish,
                  child: Text(_t.tr('customer.onboarding.skip')),
                ),
              ),
            ),

            // Slides.
            Expanded(
              child: PageView.builder(
                controller: _controller,
                itemCount: _slides.length,
                onPageChanged: (page) {
                  setState(() => _currentPage = page);
                },
                itemBuilder: (context, index) {
                  return _SlideView(slide: _slides[index]);
                },
              ),
            ),

            // Page indicator dots.
            Padding(
              padding: const EdgeInsetsDirectional.only(
                bottom: DesignTokens.spacingMd,
              ),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: List.generate(_slides.length, (index) {
                  final isActive = index == _currentPage;
                  return AnimatedContainer(
                    duration: DesignTokens.normalDuration,
                    margin: const EdgeInsetsDirectional.symmetric(
                      horizontal: 4,
                    ),
                    width: isActive ? 20 : 8,
                    height: 8,
                    decoration: BoxDecoration(
                      color: isActive
                          ? scheme.primary
                          : scheme.outlineVariant,
                      borderRadius: BorderRadius.circular(4),
                    ),
                  );
                }),
              ),
            ),

            // Next / Get Started button.
            Padding(
              padding: const EdgeInsetsDirectional.fromSTEB(
                DesignTokens.spacingLg,
                0,
                DesignTokens.spacingLg,
                DesignTokens.spacingXl,
              ),
              child: FilledButton(
                onPressed: _next,
                style: FilledButton.styleFrom(
                  minimumSize: const Size.fromHeight(52),
                ),
                child: Text(
                  isLast
                      ? _t.tr('customer.onboarding.getStarted')
                      : _t.tr('customer.onboarding.next'),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _SlideView extends StatelessWidget {
  const _SlideView({required this.slide});

  final _OnboardingSlide slide;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Padding(
      padding: const EdgeInsetsDirectional.symmetric(
        horizontal: DesignTokens.spacingXl,
      ),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Container(
            width: 120,
            height: 120,
            decoration: BoxDecoration(
              color: scheme.primaryContainer,
              shape: BoxShape.circle,
            ),
            child: Icon(
              slide.icon,
              size: 56,
              color: scheme.onPrimaryContainer,
            ),
          ),
          const SizedBox(height: DesignTokens.spacingXl),
          Text(
            _t.tr(slide.titleKey),
            style: Theme.of(context).textTheme.headlineMedium?.copyWith(
              fontWeight: FontWeight.w700,
              color: scheme.onSurface,
            ),
            textAlign: TextAlign.center,
          ),
          const SizedBox(height: DesignTokens.spacingMd),
          Text(
            _t.tr(slide.subtitleKey),
            style: Theme.of(context).textTheme.bodyLarge?.copyWith(
              color: scheme.onSurfaceVariant,
            ),
            textAlign: TextAlign.center,
          ),
        ],
      ),
    );
  }
}
