// SPDX-FileCopyrightText: 2026 CikeSeven
// SPDX-License-Identifier: MIT
// Adapted for dsh. See THIRD_PARTY_NOTICES.md.
part of 'chat.dart';

mixin _Following on State<Chat>, TickerProvider {
  final scroll = ScrollController();
  bool pinned = true, scheduled = false, dragging = false;
  int fingers = 0;
  late final Ticker _glide = createTicker(_onGlide);
  Duration _glideLast = Duration.zero;
  static const _glideSeconds = 0.07;
  static const _glideReach = 240.0;
  bool get _userHasList =>
      fingers > 0 || dragging || scroll.position.isScrollingNotifier.value;
  void _stopGlide() {
    if (_glide.isActive) _glide.stop();
  }

  void _onGlide(Duration elapsed) {
    if (!mounted || !scroll.hasClients || !pinned) return _stopGlide();
    if (_userHasList) {
      return _stopGlide();
    }
    final seconds =
        (elapsed - _glideLast).inMicroseconds / Duration.microsecondsPerSecond;
    _glideLast = elapsed;
    final p = scroll.position;
    final gap = p.maxScrollExtent - p.pixels;
    if (gap <= 0.5 || gap > _glideReach) {
      if (gap != 0) p.jumpTo(p.maxScrollExtent);
      return _stopGlide();
    }
    p.jumpTo(p.pixels + gap * (1 - math.exp(-seconds / _glideSeconds)));
  }

  void follow() {
    if (scheduled || !pinned || dragging || fingers > 0 || _glide.isActive) {
      return;
    }
    scheduled = true;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      scheduled = false;
      if (!mounted || !scroll.hasClients || !pinned || _userHasList) return;
      final end = scroll.position.maxScrollExtent;
      final gap = end - scroll.offset;
      if (gap <= .5) return;
      if (gap > _glideReach || MediaQuery.disableAnimationsOf(context)) {
        scroll.jumpTo(end);
      } else {
        _glideLast = Duration.zero;
        _glide.start();
      }
    });
    WidgetsBinding.instance.ensureVisualUpdate();
  }

  void release() {
    fingers--;
    follow();
  }
}
