import 'package:flutter/scheduler.dart';

/// Defers work to the next frame, coalescing repeated requests.
///
/// The market feed can produce far more ticks per second than the display can
/// show. Pushing every tick straight into the widget tree would do work that
/// is thrown away before the user's eye ever sees it. Instead the feed writes
/// ticks into a pending buffer and asks the scheduler for one flush; no matter
/// how many ticks arrive in between, a cell is rebuilt at most once per frame.
abstract class FrameScheduler {
  /// Runs [callback] on the next frame. Calls made before that frame arrives
  /// collapse into the single already-scheduled flush.
  void scheduleFlush(VoidCallback callback);
}

class WidgetsFrameScheduler implements FrameScheduler {
  bool _scheduled = false;

  @override
  void scheduleFlush(VoidCallback callback) {
    if (_scheduled) return;
    _scheduled = true;
    final binding = SchedulerBinding.instance;
    binding.addPostFrameCallback((_) {
      _scheduled = false;
      callback();
    });
    // A post-frame callback only runs if a frame is actually produced. When
    // the app is otherwise idle (no animations running) nothing would request
    // one, so the flush has to ask for it.
    binding.scheduleFrame();
  }
}

/// Runs the flush synchronously. Used by tests so that a tick is observable
/// without pumping frames.
class ImmediateFrameScheduler implements FrameScheduler {
  @override
  void scheduleFlush(VoidCallback callback) => callback();
}
