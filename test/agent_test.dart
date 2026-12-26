import 'dart:convert';
import 'dart:io';

import 'package:dsh/agent/controller.dart';
import 'package:dsh/settings/settings.dart';
import 'package:dsh/platform/shell.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_agent_harness/flutter_agent_harness.dart';
import 'package:flutter_test/flutter_test.dart';

class _SuProbe implements Shell {
  @override
  Future<Result<ShellExecResult, ExecutionError>> exec(
    String command, {
    ShellExecOptions? options,
  }) async {
    expect(command, r"exec su -c 'echo '\''hello'\'''");
    expect(options?.timeout, const Duration(seconds: 8));
    return const Ok(ShellExecResult(stdout: '', stderr: 'denied', exitCode: 1));
  }
}

void main() {
  test('root invocation preserves quotes and reports su denial', () async {
    final tool = androidShell(
      MemoryExecutionEnv(shell: _SuProbe()),
      root: true,
    );
    final result = await tool.execute(
      {'command': "echo 'hello'", 'timeout': 8},
      null,
      null,
    );
    expect(jsonDecode((result.content.single as TextContent).text), {
      'stdout': '',
      'stderr': 'denied',
      'exitCode': 1,
    });
  });
  WidgetsFlutterBinding.ensureInitialized();
  late Directory dir;
  setUp(() async {
    dir = await Directory.systemTemp.createTemp('dsh-');
  });
  tearDown(() async {
    await dir.delete(recursive: true);
  });

  test(
    'streamed tool call, result, private history and compaction survive reopen',
    () async {
      final server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
      addTearDown(() => server.close(force: true));
      final requests = <Map>[];
      server.listen((req) async {
        requests.add(jsonDecode(await utf8.decoder.bind(req).join()));
        final first = requests.length == 1;
        final delta = first
            ? {
                'tool_calls': [
                  {
                    'index': 0,
                    'type': 'function',
                    'id': 'call_1',
                    'function': {
                      'name': 'shell',
                      'arguments': jsonEncode({'command': 'echo dsh-test'}),
                    },
                  },
                ],
              }
            : {'content': 'Finished'};
        final response = req.response;
        response.headers.contentType = ContentType('text', 'event-stream');
        for (final choice in [
          {
            'delta': {'role': 'assistant', ...delta},
          },
          {'delta': {}, 'finish_reason': first ? 'tool_calls' : 'stop'},
        ]) {
          response.write(
            'data: ${jsonEncode({
              'id': 'stream',
              'choices': [
                {'index': 0, ...choice},
              ],
            })}\n\n',
          );
        }
        response.write('data: [DONE]\n\n');
        await response.close();
      });
      const key = 'sk-private-test-secret';
      final settings = Settings(
        key: key,
        url: 'http://127.0.0.1:${server.port}',
      );
      final c = AgentController(dir.path, settings);
      await c.init();
      await c.send('test $key');
      expect(c.error, isNull);
      expect(requests, hasLength(2));
      expect(requests.first['stream'], true);
      expect(requests.last['messages'].last['role'], 'tool');
      expect(requests.last['messages'].last['content'], contains('dsh-test'));
      expect(c.history.map((m) => m.role), [
        'user',
        'assistant',
        'toolResult',
        'assistant',
      ]);
      final kept = await c.session.appendMessage(UserMessage.text('after'));
      await c.session.appendCompaction(
        summary: 'summary',
        firstKeptEntryId: kept,
        tokensBefore: 100,
      );
      expect(await File(c.active.path).readAsString(), isNot(contains(key)));
      final restored = AgentController(dir.path, settings);
      await restored.init();
      expect(restored.history.length, 5);
      expect(
        (await restored.session.getBranch()).last,
        isA<CompactionRecord>(),
      );
      expect(
        jsonEncode(await restored.session.buildContextMessages()),
        contains('summary'),
      );
      final old = restored.active;
      await restored.open();
      expect(restored.history, isEmpty);
      await restored.open(old);
      expect(restored.history, hasLength(5));
      await restored.delete(old);
      expect(restored.sessions.any((s) => s.id == old.id), false);
      restored.dispose();
      c.dispose();
    },
  );

  test('shell reports nonzero exit, timeout and cancellation', () async {
    final env = AgentController(dir.path, const Settings()).env;
    Future<Map> run(String cmd, {CancelToken? token}) async {
      final r = await androidShell(env)
          .execute({'command': cmd, 'timeout': 1}, token, null);
      return jsonDecode((r.content.single as TextContent).text);
    }

    final failed = await run(
      Platform.isWindows
          ? 'echo output & echo problem 1>&2 & exit /b 7'
          : 'echo output; echo problem >&2; exit 7',
    );
    expect(failed['exitCode'], 7);
    expect(failed['stdout'], contains('output'));
    expect(failed['stderr'], contains('problem'));
    final wait = Platform.isWindows ? 'ping -n 6 127.0.0.1' : 'sleep 5';
    expect((await run(wait))['error'], contains('timeout'));
    final source = CancelTokenSource();
    final pending = run(wait, token: source.token);
    await Future<void>.delayed(const Duration(milliseconds: 100));
    source.cancel();
    expect((await pending)['error'], 'aborted');
  });
}
