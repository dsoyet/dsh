// SPDX-FileCopyrightText: 2026 CikeSeven
// SPDX-License-Identifier: MIT
// Adapted for dsh. See THIRD_PARTY_NOTICES.md.
import 'dart:convert';

import 'package:material_ui/material_ui.dart';
import 'package:flutter_agent_harness/flutter_agent_harness.dart';
import 'package:gpt_markdown/gpt_markdown.dart';

class MessageView extends StatelessWidget {
  const MessageView(this.message, {this.live = false, super.key});
  final Message message;
  final bool live;
  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final animate = live && !MediaQuery.disableAnimationsOf(context);
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
      child: switch (message) {
        UserMessage(:final content) => Align(
          alignment: Alignment.centerRight,
          child: Container(
            constraints: BoxConstraints(
              maxWidth: MediaQuery.sizeOf(context).width * .82,
            ),
            decoration: BoxDecoration(
              color: colors.primaryContainer,
              borderRadius: BorderRadius.circular(22),
            ),
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
            child: SelectableText(
              content.toString(),
              style: TextStyle(color: colors.onPrimaryContainer),
            ),
          ),
        ),
        AssistantMessage(:final content, :final errorMessage) => Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            for (final block in content)
              if (block is TextContent)
                RepaintBoundary(
                  child: GptMarkdown(
                    block.text,
                    isStreaming: animate,
                    animation: animate
                        ? GptMarkdownAnimation.fade
                        : GptMarkdownAnimation.none,
                    blockAnimation: animate
                        ? GptMarkdownBlockAnimation.fadeIn
                        : GptMarkdownBlockAnimation.none,
                    charactersPerSecond: 120,
                    revealFadeSeconds: .24,
                  ),
                )
              else if (block is ToolCall)
                _ToolCard(
                  block.name,
                  block.arguments['command']?.toString() ??
                      jsonEncode(block.arguments),
                  Icons.terminal,
                ),
            if (errorMessage != null)
              SelectableText(
                errorMessage,
                style: TextStyle(color: colors.error),
              ),
          ],
        ),
        ToolResultMessage(:final content, :final toolName, :final isError) =>
          _ToolCard(
            '$toolName · Result',
            content.whereType<TextContent>().map((t) => t.text).join('\n'),
            isError ? Icons.error_outline : Icons.receipt_long_outlined,
          ),
        _ => const SizedBox.shrink(),
      },
    );
  }
}

class _ToolCard extends StatelessWidget {
  const _ToolCard(this.label, this.body, this.icon);
  final String label, body;
  final IconData icon;
  @override
  Widget build(BuildContext context) => Material(
    color: Theme.of(context).colorScheme.surfaceContainerLow,
    borderRadius: BorderRadius.circular(18),
    clipBehavior: Clip.antiAlias,
    child: ExpansionTile(
      leading: Icon(icon, size: 20),
      title: Text(label),
      subtitle: Text(body, maxLines: 1, overflow: TextOverflow.ellipsis),
      shape: const Border(),
      childrenPadding: const EdgeInsets.all(14),
      expandedCrossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SelectableText(body, style: const TextStyle(fontFamily: 'monospace')),
      ],
    ),
  );
}
