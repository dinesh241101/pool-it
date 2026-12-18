import 'package:flutter/material.dart';
import 'package:webview_flutter/webview_flutter.dart';
import '../../core/theme/app_theme.dart';

class QuizScreen extends StatefulWidget {
  final String url;

  /// When true, renders only the web view (no Scaffold/AppBar) so it can be
  /// embedded in the "Quiz & Riddles" tab.
  final bool embedded;

  const QuizScreen({super.key, required this.url, this.embedded = false});

  @override
  State<QuizScreen> createState() => _QuizScreenState();
}

class _QuizScreenState extends State<QuizScreen> {
  WebViewController? _controller;
  bool _isLoading = true;
  bool _hasError = false;
  bool _didFinishLoad = false;

  @override
  void initState() {
    super.initState();
    _initialize();
  }

  void _initialize() {
    final uri = Uri.tryParse(widget.url);
    if (uri == null) {
      setState(() {
        _hasError = true;
        _isLoading = false;
      });
      return;
    }

    _controller = WebViewController()
      ..setJavaScriptMode(JavaScriptMode.unrestricted)
      ..setNavigationDelegate(
        NavigationDelegate(
          onPageStarted: (url) {
            debugPrint('Quiz webview loading: $url');
            if (!mounted) return;
            setState(() {
              _isLoading = true;
              _hasError = false;
              _didFinishLoad = false;
            });
          },
          onPageFinished: (url) {
            if (!mounted) return;
            setState(() {
              _isLoading = false;
              _hasError = false;
              _didFinishLoad = true;
            });
          },
          onWebResourceError: (error) {
            debugPrint(
              'Quiz webview resource error: ${error.errorType} '
              'code=${error.errorCode} mainFrame=${error.isForMainFrame} '
              'url=${error.url} ${error.description}',
            );
            // Third-party assets (analytics, ads, icons) often fail inside a
            // WebView. Only a failure of the page itself should replace the
            // whole view with an error screen.
            final isMainFrame = error.isForMainFrame ??
                (error.url == null ||
                    error.url!.isEmpty ||
                    error.url == widget.url ||
                    error.url == uri.toString());
            if (!mounted || !isMainFrame || _didFinishLoad) return;
            setState(() {
              _hasError = true;
              _isLoading = false;
            });
          },
        ),
      )
      ..loadRequest(uri);
  }

  Future<void> _retry() async {
    setState(() {
      _hasError = false;
      _isLoading = true;
      _didFinishLoad = false;
    });
    final controller = _controller;
    if (controller == null) {
      _initialize();
      return;
    }
    try {
      await controller.reload();
    } catch (_) {
      if (mounted) setState(() => _hasError = true);
    }
  }

  @override
  Widget build(BuildContext context) {
    final controller = _controller;
    final view = Stack(
      children: [
        if (!_hasError && controller != null) WebViewWidget(controller: controller),
        if (_isLoading && !_hasError) const Center(child: CircularProgressIndicator(color: AppTheme.primaryColor)),
        if (_hasError || controller == null)
          Center(
            child: Padding(
              padding: const EdgeInsets.all(24),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(Icons.cloud_off, size: 56, color: AppTheme.textSecondary.withValues(alpha: 0.5)),
                  const SizedBox(height: 12),
                  const Text('Could not load the quiz.', style: TextStyle(fontSize: 15)),
                  const SizedBox(height: 8),
                  Text(
                    widget.url,
                    style: const TextStyle(fontSize: 12, color: AppTheme.textSecondary),
                    textAlign: TextAlign.center,
                  ),
                  const SizedBox(height: 16),
                  OutlinedButton.icon(
                    onPressed: _retry,
                    icon: const Icon(Icons.refresh),
                    label: const Text('Retry'),
                  ),
                ],
              ),
            ),
          ),
      ],
    );

    if (widget.embedded) return view;
    return Scaffold(
      appBar: AppBar(
        title: const Text('Quiz & Riddles'),
        actions: [IconButton(icon: const Icon(Icons.refresh), tooltip: 'Reload', onPressed: _retry)],
      ),
      body: view,
    );
  }
}
