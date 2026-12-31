import 'dart:convert';

/// Tek doğruluk kaynağı (contract/v2.json) ile birebir eşleşen Dart SSE v2 olayları.
sealed class MihenkEvent {
  const MihenkEvent();
}

class PlanStepItem {
  final String title;
  final String status; // pending | in_progress | done | failed
  const PlanStepItem({required this.title, required this.status});
}

class StartEvent extends MihenkEvent {
  final int v;
  final String runId;
  final int remaining;
  final int tokensLeft;
  const StartEvent({
    required this.v,
    required this.runId,
    required this.remaining,
    required this.tokensLeft,
  });
}

class PlanEvent extends MihenkEvent {
  final int step;
  final String summary;
  const PlanEvent({required this.step, required this.summary});
}

class PlanUpdateEvent extends MihenkEvent {
  final List<PlanStepItem> steps;
  final String? activeLabel;
  const PlanUpdateEvent({required this.steps, this.activeLabel});
}

class SubagentStartEvent extends MihenkEvent {
  final String agentId;
  final String role;
  final String badge;
  final String? detail;
  const SubagentStartEvent({
    required this.agentId,
    required this.role,
    required this.badge,
    this.detail,
  });
}

class SubagentEndEvent extends MihenkEvent {
  final String agentId;
  final bool ok;
  final String summary;
  final int durationMs;
  const SubagentEndEvent({
    required this.agentId,
    required this.ok,
    required this.summary,
    required this.durationMs,
  });
}

class ThinkingEvent extends MihenkEvent {
  final String text;
  const ThinkingEvent(this.text);
}

class ToolCallEvent extends MihenkEvent {
  final String callId;
  final int step;
  final String name;
  final Map<String, dynamic> arguments;
  const ToolCallEvent({
    required this.callId,
    required this.step,
    required this.name,
    required this.arguments,
  });
}

class ConfirmRequiredEvent extends MihenkEvent {
  final String confirmId;
  final String callId;
  final String tool;
  final String reason;
  final Map<String, dynamic> arguments;
  final int timeoutSec;
  const ConfirmRequiredEvent({
    required this.confirmId,
    required this.callId,
    required this.tool,
    required this.reason,
    required this.arguments,
    required this.timeoutSec,
  });
}

class ToolResultEvent extends MihenkEvent {
  final String callId;
  final String name;
  final bool ok;
  final String summary;
  final int durationMs;
  const ToolResultEvent({
    required this.callId,
    required this.name,
    required this.ok,
    required this.summary,
    required this.durationMs,
  });
}

class VerifyEvent extends MihenkEvent {
  final String callId;
  final bool passed;
  final String notes;
  const VerifyEvent({
    required this.callId,
    required this.passed,
    required this.notes,
  });
}

class ArtifactEvent extends MihenkEvent {
  final String kind;
  final String id;
  final String title;
  final String? url;
  final String mime;
  const ArtifactEvent({
    required this.kind,
    required this.id,
    required this.title,
    required this.mime,
    this.url,
  });
}

class TokenEvent extends MihenkEvent {
  final String text;
  const TokenEvent(this.text);
}

class DoneEvent extends MihenkEvent {
  final int v;
  final String runId;
  final int steps;
  final int tokens;
  const DoneEvent({
    required this.v,
    required this.runId,
    required this.steps,
    required this.tokens,
  });
}

class ErrorEvent extends MihenkEvent {
  final String code;
  final String message;
  const ErrorEvent({required this.code, required this.message});
}

MihenkEvent? parseSseEvent(String eventName, String dataJson) {
  final dynamic decoded = jsonDecode(dataJson);
  if (decoded is! Map<String, dynamic>) return null;

  switch (eventName) {
    case 'start':
      return StartEvent(
        v: (decoded['v'] as num?)?.toInt() ?? 2,
        runId: decoded['runId']?.toString() ?? '',
        remaining: (decoded['remaining'] as num?)?.toInt() ?? 0,
        tokensLeft: (decoded['tokensLeft'] as num?)?.toInt() ?? 0,
      );
    case 'plan':
      return PlanEvent(
        step: (decoded['step'] as num?)?.toInt() ?? 1,
        summary: decoded['summary']?.toString() ?? '',
      );
    case 'plan_update':
      final rawSteps = (decoded['steps'] as List<dynamic>? ?? const []);
      final steps = rawSteps.whereType<Map<String, dynamic>>().map((s) {
        return PlanStepItem(
          title: s['title']?.toString() ?? '',
          status: s['status']?.toString() ?? 'pending',
        );
      }).toList();
      return PlanUpdateEvent(
        steps: steps,
        activeLabel: decoded['activeLabel']?.toString(),
      );
    case 'subagent_start':
      return SubagentStartEvent(
        agentId: decoded['agentId']?.toString() ?? '',
        role: decoded['role']?.toString() ?? '',
        badge: decoded['badge']?.toString() ?? '',
        detail: decoded['detail']?.toString(),
      );
    case 'subagent_end':
      return SubagentEndEvent(
        agentId: decoded['agentId']?.toString() ?? '',
        ok: decoded['ok'] == true,
        summary: decoded['summary']?.toString() ?? '',
        durationMs: (decoded['durationMs'] as num?)?.toInt() ?? 0,
      );
    case 'thinking':
      return ThinkingEvent(decoded['text']?.toString() ?? '');
    case 'tool_call':
      return ToolCallEvent(
        callId: decoded['callId']?.toString() ?? '',
        step: (decoded['step'] as num?)?.toInt() ?? 1,
        name: decoded['name']?.toString() ?? '',
        arguments: (decoded['arguments'] as Map<String, dynamic>?) ?? const {},
      );
    case 'confirm_required':
      return ConfirmRequiredEvent(
        confirmId: decoded['confirmId']?.toString() ?? '',
        callId: decoded['callId']?.toString() ?? '',
        tool: decoded['tool']?.toString() ?? '',
        reason: decoded['reason']?.toString() ?? '',
        arguments: (decoded['arguments'] as Map<String, dynamic>?) ?? const {},
        timeoutSec: (decoded['timeoutSec'] as num?)?.toInt() ?? 120,
      );
    case 'tool_result':
      return ToolResultEvent(
        callId: decoded['callId']?.toString() ?? '',
        name: decoded['name']?.toString() ?? '',
        ok: decoded['ok'] == true,
        summary: decoded['summary']?.toString() ?? '',
        durationMs: (decoded['durationMs'] as num?)?.toInt() ?? 0,
      );
    case 'verify':
      return VerifyEvent(
        callId: decoded['callId']?.toString() ?? '',
        passed: decoded['passed'] == true,
        notes: decoded['notes']?.toString() ?? '',
      );
    case 'artifact':
      return ArtifactEvent(
        kind: decoded['kind']?.toString() ?? 'text',
        id: decoded['id']?.toString() ?? '',
        title: decoded['title']?.toString() ?? '',
        url: decoded['url']?.toString(),
        mime: decoded['mime']?.toString() ?? 'application/octet-stream',
      );
    case 'token':
      return TokenEvent(decoded['text']?.toString() ?? '');
    case 'done':
      return DoneEvent(
        v: (decoded['v'] as num?)?.toInt() ?? 2,
        runId: decoded['runId']?.toString() ?? '',
        steps: (decoded['steps'] as num?)?.toInt() ?? 1,
        tokens: (decoded['tokens'] as num?)?.toInt() ?? 0,
      );
    case 'error':
      return ErrorEvent(
        code: decoded['code']?.toString() ?? 'error',
        message: decoded['message']?.toString() ?? 'Bilinmeyen hata',
      );
    default:
      return null;
  }
}
