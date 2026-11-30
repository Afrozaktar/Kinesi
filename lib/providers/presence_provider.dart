/// Foreground presence heartbeats (`users/{uid}.lastSeenAt`) for social UI.
library;

import 'dart:async';

import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'auth_provider.dart';
import 'social_service.dart';

/// Heartbeats [lastSeenAt] while the app is in the foreground so friends
/// and match lobbies can show online / offline status.
class PresenceScope extends ConsumerStatefulWidget {
  const PresenceScope({super.key, required this.child});

  final Widget child;

  @override
  ConsumerState<PresenceScope> createState() => _PresenceScopeState();
}

class _PresenceScopeState extends ConsumerState<PresenceScope>
    with WidgetsBindingObserver {
  Timer? _timer;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _start();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _timer?.cancel();
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      _start();
    } else {
      _timer?.cancel();
    }
  }

  void _start() {
    _timer?.cancel();
    _ping();
    _timer = Timer.periodic(const Duration(seconds: 20), (_) => _ping());
  }

  void _ping() {
    final uid = ref.read(authProvider)?.uid;
    if (uid == null) return;
    unawaited(socialService.touchPresence(uid));
  }

  @override
  Widget build(BuildContext context) => widget.child;
}
