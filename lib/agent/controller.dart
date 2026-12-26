import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter_agent_harness/flutter_agent_harness.dart';
import 'package:flutter_agent_harness/io.dart';
import 'package:yaml/yaml.dart';

import '../platform/shell.dart';
import '../settings/settings.dart';

class AgentController extends ChangeNotifier {
  AgentController(this.path, this.settings);
  final String path;
  Settings settings;
  late final env = LocalExecutionEnv(cwd: path);
  late final repo = JsonlSessionRepo(
    fs: env,
    sessionsRoot: '$path/sessions',
    persistTransform: _redact,
  );
  late Session session;
  late SessionMetadata active;
  List<SessionMetadata> sessions = [];
  final history = <Message>[];
  final draft = ValueNotifier<AssistantMessage?>(null);
  Agent? _agent;
  CancelTokenSource? _stop;
  McpManager? _mcp;
  late final List<Skill> _skills;
  late final String _instructions;
  bool busy = false;
  String? error;

  Message _redact(Message message) {
    final key = settings.key;
    if (key.isEmpty) return message;
    final data = jsonEncode(message);
    final escaped = jsonEncode(key);
    final clean = data.replaceAll(
      escaped.substring(1, escaped.length - 1),
      '[redacted]',
    );
    return data == clean ? message : messageFromJson(jsonDecode(clean));
  }

  Future<void> init() async {
    final roots = defaultSkillRoots(cwd: path);
    _skills = await discoverSkills(env, projectRoots: roots.projectRoots);
    _instructions = formatProjectContext(await loadProjectContextFiles(env));
    final file = File('$path/.fah/config.yaml');
    if (await file.exists()) {
      final config = loadYaml(await file.readAsString())?['mcp'];
      if (config != null) {
        _mcp = McpManager(
          config: McpConfig.fromYaml(config),
          cwd: path,
          transportFactory: ioMcpTransportFactory,
        )..start();
      }
    }
    await _latest();
  }

  Future<void> _latest() async {
    sessions = await repo.list();
    await _open(sessions.firstOrNull);
  }

  bool switching = false;
  Future<void> open([SessionMetadata? item]) =>
      _changeSession(() => _open(item));
  Future<void> delete(SessionMetadata item) =>
      _changeSession(() => _delete(item));

  Future<void> _changeSession(Future<void> Function() change) async {
    if (busy || switching) return;
    switching = true;
    try {
      await change();
    } catch (e) {
      error = e.toString();
      notifyListeners();
    } finally {
      switching = false;
    }
  }

  Future<void> _open(SessionMetadata? item) async {
    final next = item == null
        ? await repo.create(JsonlSessionCreateOptions(cwd: path))
        : await repo.open(item);
    final branch = await next.getBranch();
    active = await next.getMetadata();
    session = next;
    history
      ..clear()
      ..addAll(branch.whereType<MessageRecord>().map((r) => r.message));
    sessions = await repo.list();
    error = null;
    notifyListeners();
  }

  Future<void> _delete(SessionMetadata item) async {
    await repo.delete(item);
    if (active.id == item.id) {
      await _latest();
    } else {
      sessions = await repo.list();
      notifyListeners();
    }
  }

  void cancel() {
    _stop?.cancel();
    _agent?.abort();
  }

  Future<void> send(String text) async {
    if (busy || switching || text.trim().isEmpty) return;
    busy = true;
    error = null;
    notifyListeners();
    final stop = _stop = CancelTokenSource();
    int? frame;
    AssistantMessage? pending;
    try {
      final model = Model(
        id: settings.model,
        api: 'openai-completions',
        provider: 'deepseek',
        baseUrl: settings.url,
        contextWindow: 128000,
        maxTokens: 8192,
      );
      AssistantMessageEventStream stream(
        Model model,
        Context context, {
        CancelToken? cancelToken,
      }) => streamOpenAICompletions(
        model,
        context,
        OpenAICompletionsOptions(
          apiKey: settings.key,
          cancelToken: cancelToken,
          onPayload: (body, model) => {
            ...body,
            'thinking': {'type': 'disabled'},
          },
        ),
      );
      var projection = await session.buildTranscriptProjection();
      if (shouldCompact(
        estimateContextTokens(projection.messages).tokens,
        model.contextWindow,
        defaultCompactionSettings,
      )) {
        await CompactionManager(
          summarize: streamFunctionSummarizer(stream, model),
        ).compactSession(session, cancelToken: stop.token);
        projection = await session.buildTranscriptProjection();
      }
      stop.token.throwIfCancelled();
      final agent = _agent = Agent(
        model: model,
        streamFunction: stream,
        messages: projection.messages,
        systemPrompt:
            'You are dsh on Android. Use shell for commands and root_shell when root is needed. Read skill files using shell. Working directory: $path.\n$_instructions\n${formatSkillsForPrompt(_skills, liveRediscovery: false)}',
        operativeSkills: _skills,
        toolRegistry: ToolRegistry([
          androidShell(env),
          androidShell(env, root: true),
          ...?_mcp?.tools,
        ]),
      );
      agent.state.recordSeqs = projection.seqMap;
      agent.subscribe((event, token) async {
        if (event is MessageUpdateEvent) {
          pending = event.message;
          frame ??= SchedulerBinding.instance.scheduleFrameCallback((_) {
            frame = null;
            draft.value = pending;
          });
        } else if (event is MessageEndEvent) {
          pending = null;
          draft.value = null;
          history.add(event.message);
          notifyListeners();
          await session.appendMessage(event.message);
        }
      });
      await agent.prompt(text);
      sessions = await repo.list();
    } on CancelledException {
      error = 'Cancelled';
    } catch (e) {
      error = e.toString().replaceAll(settings.key, '[redacted]');
    } finally {
      if (frame != null) {
        SchedulerBinding.instance.cancelFrameCallbackWithId(frame!);
      }
      draft.value = null;
      busy = false;
      _agent = null;
      _stop = null;
      notifyListeners();
    }
  }

  @override
  void dispose() {
    cancel();
    _mcp?.dispose();
    draft.dispose();
    super.dispose();
  }
}
