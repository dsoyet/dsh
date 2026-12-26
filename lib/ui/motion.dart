import 'dart:async';

import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';

class MotionBinding extends WidgetsFlutterBinding {
  static const _rate = MethodChannel('dsh/motion');
  Duration? _last;
  Duration _lag = Duration.zero;
  Timer? _idle;
  DateTime? _moving;
  void _release() {
    final left =
        const Duration(milliseconds: 700) - DateTime.now().difference(_moving!);
    if (left.isNegative) {
      _idle = null;
      _rate.invokeMethod<void>('auto');
    } else {
      _idle = Timer(left, _release);
    }
  }

  @override
  void handleBeginFrame(Duration? rawTimeStamp) {
    if (rawTimeStamp != null) {
      final gap = rawTimeStamp - (_last ?? rawTimeStamp);
      _last = rawTimeStamp;
      const limit = Duration(milliseconds: 34);
      if (gap > limit &&
          !platformDispatcher.accessibilityFeatures.disableAnimations) {
        _lag += gap - limit;
      }
      if (gap > Duration.zero &&
          gap <= const Duration(milliseconds: 45) &&
          transientCallbackCount > 0) {
        _moving = DateTime.now();
        if (_idle == null) {
          _rate.invokeMethod<void>('fast');
          _idle = Timer(const Duration(milliseconds: 700), _release);
        }
      }
    }
    super.handleBeginFrame(rawTimeStamp == null ? null : rawTimeStamp - _lag);
  }
}
