import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Session-level events emitted by the network layer (e.g. unrecoverable 401).
enum AuthSessionEvent {
  unauthenticated,
}

/// Broadcast event bus decoupling HTTP interceptors from [AuthController]
/// without circular provider dependencies.
class AuthEventBus {
  final StreamController<AuthSessionEvent> _controller =
      StreamController<AuthSessionEvent>.broadcast();

  Stream<AuthSessionEvent> get stream => _controller.stream;

  void emit(AuthSessionEvent event) {
    if (!_controller.isClosed) {
      _controller.add(event);
    }
  }

  void emitUnauthenticated() => emit(AuthSessionEvent.unauthenticated);

  Future<void> dispose() => _controller.close();
}

final authEventBusProvider = Provider<AuthEventBus>((ref) {
  final bus = AuthEventBus();
  ref.onDispose(() {
    unawaited(bus.dispose());
  });
  return bus;
});
