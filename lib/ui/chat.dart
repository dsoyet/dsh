// SPDX-FileCopyrightText: 2026 CikeSeven
// SPDX-License-Identifier: MIT
// Adapted for dsh. See THIRD_PARTY_NOTICES.md.
import 'dart:math' as math;

import 'package:flutter/scheduler.dart';
import 'package:material_ui/material_ui.dart';

import '../agent/controller.dart';
import '../settings/settings.dart';
import 'messages.dart';
import 'settings_page.dart';

part 'follow.dart';

class Chat extends StatefulWidget {
  const Chat(this.controller, {super.key});
  final AgentController controller;
  @override
  State<Chat> createState() => _ChatState();
}

class _ChatState extends State<Chat>
    with SingleTickerProviderStateMixin, _Following {
  AgentController get c => widget.controller;
  final input = TextEditingController();

  final rows = Expando<Widget>();
  Future<void> settings() async {
    final result = await Navigator.push<Settings>(
      context,
      MaterialPageRoute(builder: (_) => SettingsPage(c.settings)),
    );
    if (mounted && result != null) setState(() => c.settings = result);
  }

  void send() {
    if (c.switching) return;
    if (c.busy) {
      c.cancel();
      return;
    }
    if (c.settings.key.isEmpty) {
      settings();
      return;
    }
    if (input.text.trim().isEmpty) return;
    pinned = true;
    c.send(input.text.trim());
    input.clear();
  }

  @override
  void dispose() {
    input.dispose();
    _glide.dispose();
    scroll.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: c,
    builder: (context, _) {
      final colors = Theme.of(context).colorScheme;
      follow();
      return Scaffold(
        drawerEnableOpenDragGesture: !c.busy,
        drawer: c.busy
            ? null
            : Drawer(
                child: SafeArea(
                  child: Column(
                    children: [
                      ListTile(
                        leading: const Icon(Icons.add),
                        title: const Text('New chat'),
                        onTap: () {
                          Navigator.pop(context);
                          pinned = true;
                          c.open();
                        },
                      ),
                      Expanded(
                        child: ListView(
                          children: [
                            for (final s in c.sessions)
                              ListTile(
                                selected: s.id == c.active.id,
                                title: Text(
                                  s.createdAt
                                      .toLocal()
                                      .toString()
                                      .split('.')
                                      .first,
                                ),
                                onTap: () {
                                  Navigator.pop(context);
                                  pinned = true;
                                  c.open(s);
                                },
                                trailing: IconButton(
                                  tooltip: 'Delete',
                                  icon: const Icon(Icons.delete_outline),
                                  onPressed: () {
                                    Navigator.pop(context);
                                    c.delete(s);
                                  },
                                ),
                              ),
                          ],
                        ),
                      ),
                      ListTile(
                        leading: const Icon(Icons.settings_outlined),
                        title: const Text('Settings'),
                        onTap: () {
                          Navigator.pop(context);
                          settings();
                        },
                      ),
                    ],
                  ),
                ),
              ),
        appBar: AppBar(
          title: const Text('dsh'),
          centerTitle: true,
          actions: [
            IconButton(
              tooltip: 'Settings',
              onPressed: c.busy ? null : settings,
              icon: const Icon(Icons.tune),
            ),
          ],
        ),
        body: SafeArea(
          child: Column(
            children: [
              Expanded(
                child: c.history.isEmpty && !c.busy
                    ? Center(
                        child: Text(
                          c.settings.key.isEmpty
                              ? 'Set your API key to start'
                              : 'How can I help?',
                          style: Theme.of(context).textTheme.titleLarge,
                        ),
                      )
                    : Listener(
                        onPointerDown: (_) => fingers++,
                        onPointerUp: (_) => release(),
                        onPointerCancel: (_) => release(),
                        child: NotificationListener<ScrollMetricsNotification>(
                          onNotification: (n) {
                            if (n.depth == 0) follow();
                            return false;
                          },
                          child: NotificationListener<ScrollNotification>(
                            onNotification: (n) {
                              if (n.depth != 0) return false;
                              if (n is ScrollStartNotification &&
                                  n.dragDetails != null) {
                                dragging = true;
                              }
                              if (n is ScrollUpdateNotification &&
                                  n.dragDetails != null) {
                                dragging = true;
                              }
                              if (dragging) {
                                pinned = n.metrics.extentAfter <= 24;
                              }
                              if (n is ScrollEndNotification &&
                                  !_glide.isActive) {
                                dragging = false;
                                follow();
                              }
                              return false;
                            },
                            child: ListView.builder(
                              key: ValueKey(c.active.id),
                              controller: scroll,
                              physics: const BouncingScrollPhysics(
                                parent: AlwaysScrollableScrollPhysics(),
                              ),
                              itemCount: c.history.length + (c.busy ? 1 : 0),
                              itemBuilder: (context, i) {
                                if (i == c.history.length) {
                                  return ValueListenableBuilder(
                                    valueListenable: c.draft,
                                    builder: (_, m, _) => m == null
                                        ? const Align(
                                            alignment: Alignment.centerLeft,
                                            child: Padding(
                                              padding: EdgeInsets.all(18),
                                              child: SizedBox.square(
                                                dimension: 16,
                                                child:
                                                    CircularProgressIndicator(
                                                      strokeWidth: 2,
                                                    ),
                                              ),
                                            ),
                                          )
                                        : MessageView(m, live: true),
                                  );
                                }
                                final message = c.history[i];
                                return rows[message] ??= MessageView(
                                  message,
                                  key: ObjectKey(message),
                                );
                              },
                            ),
                          ),
                        ),
                      ),
              ),
              if (c.error != null)
                Text(c.error!, style: TextStyle(color: colors.error)),
              Container(
                margin: const EdgeInsets.all(12),
                padding: const EdgeInsets.all(6),
                decoration: BoxDecoration(
                  color: colors.surfaceContainerHigh,
                  borderRadius: BorderRadius.circular(28),
                ),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    Expanded(
                      child: TextField(
                        controller: input,
                        minLines: 1,
                        maxLines: 6,
                        decoration: const InputDecoration(
                          hintText: 'Message dsh',
                          border: InputBorder.none,
                          contentPadding: EdgeInsets.symmetric(
                            horizontal: 14,
                            vertical: 10,
                          ),
                          isDense: true,
                        ),
                      ),
                    ),
                    SizedBox.square(
                      dimension: 44,
                      child: IconButton.filled(
                        tooltip: c.busy ? 'Stop' : 'Send',
                        onPressed: send,
                        icon: AnimatedSwitcher(
                          duration: MediaQuery.disableAnimationsOf(context)
                              ? Duration.zero
                              : const Duration(milliseconds: 160),
                          switchInCurve: Easing.emphasizedDecelerate,
                          switchOutCurve: Curves.linear,
                          transitionBuilder: (child, anim) =>
                              ScaleTransition(scale: anim, child: child),
                          child: Icon(
                            c.busy
                                ? Icons.stop_rounded
                                : Icons.arrow_upward_rounded,
                            key: ValueKey(c.busy),
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      );
    },
  );
}
