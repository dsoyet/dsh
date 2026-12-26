import 'dart:convert';

import 'package:flutter_agent_harness/flutter_agent_harness.dart';

AgentTool androidShell(ExecutionEnv env, {bool root = false}) => AgentTool(
  name: root ? 'root_shell' : 'shell',
  description:
      'Run an Android sh command ${root ? "as root via su" : "as the app user"}. Default timeout 60 seconds.',
  parameters: const {
    'type': 'object',
    'properties': {
      'command': {'type': 'string'},
      'timeout': {
        'type': 'integer',
        'minimum': 1,
        'description': 'Timeout in seconds',
      },
    },
    'required': ['command'],
  },
  execute: (args, token, update) async {
    final command = args['command'] as String;
    final quoted = command.replaceAll("'", "'\\''");
    final result = await env.exec(
      root ? "exec su -c '$quoted'" : command,
      options: ShellExecOptions(
        cwd: env.cwd,
        timeout: Duration(seconds: args['timeout'] as int? ?? 60),
        cancelToken: token,
      ),
    );
    final (out, err, code, error) = switch (result) {
      Ok(:final value) => (value.stdout, value.stderr, value.exitCode, null),
      Err(:final error) => (error.stdout, error.stderr, null, error.message),
    };
    return ToolExecutionResult.text(
      jsonEncode({
        'stdout': out,
        'stderr': err,
        'exitCode': code,
        'error': ?error,
      }),
    );
  },
);
