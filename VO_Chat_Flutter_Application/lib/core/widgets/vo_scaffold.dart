import 'package:flutter/material.dart';
import '../../app/theme/app_colors.dart';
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
  bool _isShielded = false;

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
    final shouldShield = state == AppLifecycleState.paused || state == AppLifecycleState.inactive;
    if (shouldShield != _isShielded && mounted) {
      setState(() {
        _isShielded = shouldShield;
      });
    }

    if (shouldShield) {
      AppLogger.debug('VoScaffold detected backgrounding event: $state');
      widget.onAppBackgrounded?.call();
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: widget.appBar,
      body: Stack(
        children: [
          SafeArea(child: widget.body),
          if (_isShielded)
            Positioned.fill(
              child: Container(
                color: Theme.of(context).scaffoldBackgroundColor,
                child: const Center(
                  child: Icon(Icons.shield_rounded, size: 64, color: AppColors.secureGreen),
                ),
              ),
            ),
        ],
      ),
      floatingActionButton: widget.floatingActionButton,
      bottomNavigationBar: widget.bottomNavigationBar,
    );
  }
}
