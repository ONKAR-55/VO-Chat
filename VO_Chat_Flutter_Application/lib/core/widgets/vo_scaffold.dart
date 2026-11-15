import 'package:flutter/material.dart';
import '../utils/app_logger.dart';

/// Base scaffold with lifecycle monitoring for privacy-first security gating.
class VoScaffold extends StatefulWidget {
  final PreferredSizeWidget? appBar;
  final Widget body;
  final Widget? floatingActionButton;
  final Widget? bottomNavigationBar;
  final VoidCallback? onAppBackgrounded;

  const VoScaffold({
    super.key,
    required this.body,
    this.appBar,
    this.floatingActionButton,
    this.bottomNavigationBar,
    this.onAppBackgrounded,
  });

  @override
  State<VoScaffold> createState() => _VoScaffoldState();
}

class _VoScaffoldState extends State<VoScaffold> with WidgetsBindingObserver {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.paused || state == AppLifecycleState.inactive) {
      AppLogger.debug('VoScaffold detected backgrounding event: $state');
      widget.onAppBackgrounded?.call();
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: widget.appBar,
      body: SafeArea(child: widget.body),
      floatingActionButton: widget.floatingActionButton,
      bottomNavigationBar: widget.bottomNavigationBar,
    );
  }
}
