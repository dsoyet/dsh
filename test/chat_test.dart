import 'package:dsh/agent/controller.dart';
import 'package:dsh/main.dart';
import 'package:dsh/settings/settings.dart';
import 'package:dsh/ui/chat.dart';
import 'package:dsh/ui/messages.dart';
import 'package:flutter_agent_harness/flutter_agent_harness.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  testWidgets(
    'stream preserves rows, composer geometry and manual scroll position',
    (tester) async {
      tester.view.physicalSize = const Size(360, 720);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      final c = AgentController('.', const Settings())
        ..active = SessionMetadata(
          id: 'a',
          createdAt: DateTime.now(),
          cwd: '.',
          path: 'a',
        )
        ..busy = true;
      c.history.addAll(List.generate(40, (i) => UserMessage.text('row $i')));
      await tester.pumpWidget(
        MaterialApp(
          theme: theme(Brightness.dark),
          home: MediaQuery(
            data: MediaQueryData.fromView(tester.view)
                .copyWith(textScaler: TextScaler.linear(1.3)),
            child: Chat(c),
          ),
        ),
      );
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));
      final key = find.byTooltip('Stop');
      final button = tester.getRect(key);
      expect(button.width, 44);
      expect(360 - button.right, 18);
      final position = tester
          .state<ScrollableState>(
            find
                .descendant(
                  of: find.byType(ListView),
                  matching: find.byType(Scrollable),
                )
                .first,
          )
          .position;
      final row = find.byKey(ObjectKey(c.history.last));
      final before = tester.widget<MessageView>(row);
      void update(String text) {
        c.draft.value = AssistantMessage(
          content: [TextContent(text: text)],
          api: 'test',
          provider: 'test',
          model: 'test',
          usage: Usage.zero,
          stopReason: StopReason.stop,
          timestamp: DateTime.now(),
        );
      }

      update('**Hello**');
      await tester.pump();
      expect(tester.widget<MessageView>(row), same(before));
      await tester.drag(find.byType(ListView), const Offset(0, 320));
      await tester.pumpAndSettle();
      final offset = position.pixels;
      expect(position.extentAfter, greaterThan(100));
      update('**Hello**\n\nMore text');
      await tester.pumpAndSettle();
      expect(position.pixels, closeTo(offset, 1));
      expect(tester.getRect(key), button);
      expect(tester.takeException(), isNull);
    },
  );
}
