import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/constants/app_constants.dart';
import '../../core/theme/app_theme.dart';
import '../../providers/app_config_provider.dart';
import 'quiz_screen.dart';

/// "Quiz & Riddles" tab: opens the WyntriQ quiz/riddle site in a web view.
/// An admin-configured URL overrides the default in AppConstants.quizUrl.
class QuizTab extends StatefulWidget {
  const QuizTab({super.key});

  @override
  State<QuizTab> createState() => _QuizTabState();
}

class _QuizTabState extends State<QuizTab> {
  String _url = AppConstants.quizUrl;
  bool _loading = true;
  int _viewVersion = 0;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() => _loading = true);
    final configured = await context.read<AppConfigProvider>().getQuizUrl();
    if (!mounted) return;
    final url = configured == null || configured.trim().isEmpty ? AppConstants.quizUrl : configured.trim();
    setState(() {
      _url = url;
      _viewVersion++;
      _loading = false;
    });
  }

  /// Reload only the web view. A refresh should not depend on the Supabase
  /// config fetch succeeding — the current URL is always usable.
  void _reloadWebview() => setState(() => _viewVersion++);

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Quiz & Riddles'),
        actions: [
          IconButton(
            icon: const Icon(Icons.refresh),
            tooltip: 'Reload quiz',
            onPressed: _reloadWebview,
          ),
        ],
      ),
      body: _loading
          ? const Center(child: CircularProgressIndicator(color: AppTheme.primaryColor))
          : QuizScreen(key: ValueKey('$_url-$_viewVersion'), url: _url, embedded: true),
    );
  }
}
