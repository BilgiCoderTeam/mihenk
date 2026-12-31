import 'dart:async';
import 'dart:convert';
import 'package:http/http.dart' as http;
import '../contract/events.dart';

class ToolSummary {
  final String name;
  final String description;
  final String policy;
  final String upstream;
  const ToolSummary({
    required this.name,
    required this.description,
    required this.policy,
    required this.upstream,
  });
}

class RunSummary {
  final String id;
  final String model;
  final String prompt;
  final String status;
  final int steps;
  const RunSummary({
    required this.id,
    required this.model,
    required this.prompt,
    required this.status,
    required this.steps,
  });
}

class MihenkClient {
  final String baseUrl;
  final String deviceId;
  final http.Client _http;

  MihenkClient({
    required this.baseUrl,
    required this.deviceId,
    http.Client? httpClient,
  }) : _http = httpClient ?? http.Client();

  Future<List<ToolSummary>> fetchTools() async {
    final uri = Uri.parse('$baseUrl/api/tools');
    final resp = await _http.get(uri, headers: {'X-Device-Id': deviceId});
    if (resp.statusCode != 200) {
      throw Exception('Araç listesi alınamadı (${resp.statusCode})');
    }
    final map = jsonDecode(resp.body) as Map<String, dynamic>;
    final list = (map['tools'] as List<dynamic>? ?? const []);
    return list.map((raw) {
      final m = raw as Map<String, dynamic>;
      return ToolSummary(
        name: m['name']?.toString() ?? '',
        description: m['description']?.toString() ?? '',
        policy: m['policy']?.toString() ?? 'auto',
        upstream: m['upstream']?.toString() ?? '',
      );
    }).toList();
  }

  Future<List<RunSummary>> fetchRuns() async {
    final uri = Uri.parse('$baseUrl/api/runs');
    final resp = await _http.get(uri, headers: {'X-Device-Id': deviceId});
    if (resp.statusCode != 200) return const [];
    final map = jsonDecode(resp.body) as Map<String, dynamic>;
    final list = (map['runs'] as List<dynamic>? ?? const []);
    return list.whereType<Map<String, dynamic>>().map((m) {
      return RunSummary(
        id: m['id']?.toString() ?? '',
        model: m['model']?.toString() ?? 'magibu-melez',
        prompt: m['prompt']?.toString() ?? '',
        status: m['status']?.toString() ?? 'done',
        steps: (m['steps'] as num?)?.toInt() ?? 1,
      );
    }).toList();
  }

  Future<bool> sendConfirm({
    required String confirmId,
    required bool approved,
    String? note,
  }) async {
    final uri = Uri.parse('$baseUrl/api/confirm');
    final resp = await _http.post(
      uri,
      headers: {
        'Content-Type': 'application/json',
        'X-Device-Id': deviceId,
      },
      body: jsonEncode({
        'confirmId': confirmId,
        'approved': approved,
        'note': ?note,
      }),
    );
    return resp.statusCode == 200;
  }

  Stream<MihenkEvent> streamRun({
    required String text,
    String model = 'magibu-melez',
    bool agentic = true,
    bool thinking = true,
    String mode = 'confirm',
    String? image,
  }) async* {
    final uri = Uri.parse('$baseUrl/api/run');
    final req = http.Request('POST', uri)
      ..headers['Content-Type'] = 'application/json'
      ..headers['Accept'] = 'text/event-stream'
      ..headers['X-Device-Id'] = deviceId
      ..body = jsonEncode({
        'text': text,
        'model': model,
        'agentic': agentic,
        'thinking': thinking,
        'mode': mode,
        'image': ?image,
      });

    final streamed = await _http.send(req);
    if (streamed.statusCode != 200) {
      final errBody = await streamed.stream.bytesToString();
      yield ErrorEvent(
        code: 'http_${streamed.statusCode}',
        message: errBody.isEmpty ? 'Sunucu hatası (${streamed.statusCode})' : errBody,
      );
      return;
    }

    String currentEvent = 'token';
    final dataLines = <String>[];

    await for (final line in streamed.stream.transform(utf8.decoder).transform(const LineSplitter())) {
      if (line.isEmpty) {
        if (dataLines.isNotEmpty) {
          final parsed = parseSseEvent(currentEvent, dataLines.join('\n'));
          if (parsed != null) yield parsed;
          dataLines.clear();
          currentEvent = 'token';
        }
        continue;
      }
      if (line.startsWith('event:')) {
        currentEvent = line.substring(6).trim();
      } else if (line.startsWith('data:')) {
        dataLines.add(line.substring(5).trim());
      }
    }
  }
}
