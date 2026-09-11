import 'package:flutter/material.dart';
import 'package:kottab/config/app_colors.dart';
import 'package:kottab/providers/app_store.dart';
import 'package:kottab/providers/settings_provider.dart';
import 'package:kottab/screens/help/tutorial_screen.dart';
import 'package:kottab/screens/main_screen.dart';
import 'package:provider/provider.dart';

/// First run: tutorial → optional name → main screen.
class OnboardingScreen extends StatefulWidget {
  const OnboardingScreen({super.key});

  @override
  State<OnboardingScreen> createState() => _OnboardingScreenState();
}

class _OnboardingScreenState extends State<OnboardingScreen> {
  bool _tutorialDone = false;
  final TextEditingController _name = TextEditingController();
  bool _saving = false;

  @override
  void dispose() {
    _name.dispose();
    super.dispose();
  }

  Future<void> _complete() async {
    if (_saving) return;
    setState(() => _saving = true);
    final name = _name.text.trim();
    if (name.isNotEmpty) {
      await context.read<SettingsProvider>().setUserName(name);
    }
    if (!mounted) return;
    await context.read<AppStore>().repository.setOnboardingDone(true);
    if (!mounted) return;
    Navigator.of(context).pushReplacement(
      MaterialPageRoute(builder: (_) => const MainScreen()),
    );
  }

  @override
  Widget build(BuildContext context) {
    if (!_tutorialDone) {
      return TutorialScreen(onFinished: () => setState(() => _tutorialDone = true));
    }
    final colors = context.kColors;
    final text = Theme.of(context).textTheme;
    return Directionality(
      textDirection: TextDirection.rtl,
      child: Scaffold(
        body: SafeArea(
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Column(
              children: [
                const Spacer(),
                Container(
                  width: 96,
                  height: 96,
                  decoration: BoxDecoration(color: colors.tint(AppColors.primary), shape: BoxShape.circle),
                  child: const Icon(Icons.person_outline, size: 48, color: AppColors.primary),
                ),
                const SizedBox(height: 24),
                Text('ما اسمك؟', style: text.headlineSmall?.copyWith(fontWeight: FontWeight.bold)),
                const SizedBox(height: 8),
                Text(
                  'اختياري — يُستخدم للترحيب بك فقط ولا يغادر جهازك.',
                  textAlign: TextAlign.center,
                  style: text.bodyMedium?.copyWith(color: colors.textSecondary),
                ),
                const SizedBox(height: 24),
                TextField(
                  controller: _name,
                  maxLength: 30,
                  textInputAction: TextInputAction.done,
                  onSubmitted: (_) => _complete(),
                  decoration: InputDecoration(
                    hintText: 'الاسم',
                    counterText: '',
                    border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
                  ),
                ),
                const Spacer(),
                SizedBox(
                  width: double.infinity,
                  child: FilledButton(
                    onPressed: _saving ? null : _complete,
                    style: FilledButton.styleFrom(padding: const EdgeInsets.symmetric(vertical: 14)),
                    child: const Text('ابدأ الحفظ'),
                  ),
                ),
                TextButton(onPressed: _saving ? null : _complete, child: const Text('تخطي')),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
