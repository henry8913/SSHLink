import 'dart:async';
import 'dart:convert';
import 'dart:io';

enum AiRisk { safe, caution, danger }

class AiCommandResult {
  const AiCommandResult({
    required this.command,
    required this.explanation,
    required this.risk,
  });

  final String command;
  final String explanation;
  final AiRisk risk;
}

class AiException implements Exception {
  const AiException(this.message);
  final String message;

  @override
  String toString() => message;
}

/// Optional, provider-agnostic command generation. The user supplies the API
/// key; SSHLink never proxies or stores prompts on a server.
class AiCommandGenerator {
  const AiCommandGenerator._();

  static Future<AiCommandResult> generate({
    required String prompt,
    required String os,
    required String baseUrl,
    required String model,
    String? apiKey,
    Duration timeout = const Duration(seconds: 35),
  }) async {
    final trimmedPrompt = prompt.trim();
    if (trimmedPrompt.isEmpty) throw const AiException('Describe the command you need.');
    if (model.trim().isEmpty) throw const AiException('Set a model in AI settings.');

    final client = HttpClient()..connectionTimeout = timeout;
    try {
      final request = await client.postUrl(endpoint(baseUrl)).timeout(timeout);
      request.headers.contentType = ContentType.json;
      request.headers.set(HttpHeaders.acceptHeader, 'application/json');
      final key = apiKey?.trim();
      if (key != null && key.isNotEmpty) {
        request.headers.set(HttpHeaders.authorizationHeader, 'Bearer $key');
      }
      request.write(jsonEncode({
        'model': model.trim(),
        'temperature': 0.2,
        'messages': [
          {'role': 'system', 'content': _systemPrompt(os)},
          {'role': 'user', 'content': trimmedPrompt},
        ],
      }));
      final response = await request.close().timeout(timeout);
      final body = await utf8.decoder.bind(response).join();
      if (response.statusCode < 200 || response.statusCode >= 300) {
        throw AiException(_httpError(response.statusCode, body));
      }
      final decoded = jsonDecode(body);
      if (decoded is! Map<String, dynamic>) throw const AiException('Unexpected response from the provider.');
      final choices = decoded['choices'];
      if (choices is! List || choices.isEmpty) throw const AiException('The provider returned no command.');
      final message = choices.first is Map ? (choices.first as Map)['message'] : null;
      final content = message is Map ? message['content'] : null;
      if (content is! String || content.trim().isEmpty) {
        throw const AiException('The provider returned an empty response.');
      }
      return parse(content);
    } on AiException {
      rethrow;
    } on TimeoutException {
      throw const AiException('The provider did not answer in time.');
    } on SocketException {
      throw const AiException('Cannot reach the provider. Check the URL and your connection.');
    } on FormatException {
      throw const AiException('The provider returned invalid JSON.');
    } finally {
      client.close(force: true);
    }
  }

  static Uri endpoint(String baseUrl) {
    var base = baseUrl.trim();
    if (base.isEmpty) base = 'https://api.openai.com/v1';
    while (base.endsWith('/')) {
      base = base.substring(0, base.length - 1);
    }
    if (base.endsWith('/chat/completions')) return Uri.parse(base);
    if (base.endsWith('/v1') || base.endsWith('/api/v1')) {
      return Uri.parse('$base/chat/completions');
    }
    return Uri.parse('$base/v1/chat/completions');
  }

  static AiCommandResult parse(String content) {
    var text = content.trim();
    if (text.startsWith('```')) {
      text = text.replaceFirst(RegExp(r'^```[a-zA-Z]*\s*'), '');
      text = text.replaceFirst(RegExp(r'\s*```$'), '');
    }
    String command = text;
    String explanation = '';
    var risk = AiRisk.safe;
    final start = text.indexOf('{');
    final end = text.lastIndexOf('}');
    if (start >= 0 && end > start) {
      try {
        final decoded = jsonDecode(text.substring(start, end + 1));
        if (decoded is Map) {
          command = (decoded['command'] ?? '').toString().trim();
          explanation = (decoded['explanation'] ?? '').toString().trim();
          final declared = (decoded['risk'] ?? '').toString().toLowerCase();
          if (declared == 'danger' || declared == 'high') risk = AiRisk.danger;
          if (declared == 'caution' || declared == 'medium') risk = AiRisk.caution;
        }
      } catch (_) {
        // Fall back to the raw text as the command.
      }
    }
    if (command.isEmpty) throw const AiException('The provider did not return a command.');
    return AiCommandResult(
      command: command,
      explanation: explanation,
      risk: _highestRisk(risk, assessRisk(command)),
    );
  }

  static AiRisk assessRisk(String command) {
    final c = command.toLowerCase();
    if (c.contains('rm -rf /') ||
        c.contains('rm -fr /') ||
        c.contains('mkfs') ||
        RegExp(r'\bdd\b.*\bof=/dev/').hasMatch(c) ||
        RegExp(r'\b(shutdown|reboot|poweroff|halt)\b').hasMatch(c) ||
        RegExp(r'\bchmod\s+-r\s+777\s+/').hasMatch(c) ||
        RegExp(r'\b(chown|chmod)\s+-r\b.*\s/').hasMatch(c) ||
        RegExp(r'\b(curl|wget)\b.*\|\s*(sh|bash|zsh)\b').hasMatch(c) ||
        RegExp(r'\bformat\s+[a-z]:').hasMatch(c) ||
        RegExp(r'\bdel\s+/[fsq]\b').hasMatch(c) ||
        RegExp(r'\bremove-item\b.*-recurse.*-force').hasMatch(c) ||
        RegExp(r':\(\)\s*\{').hasMatch(c) ||
        RegExp(r'\bdrop\s+(database|table)\b').hasMatch(c)) {
      return AiRisk.danger;
    }
    if (c.contains('sudo ') ||
        c.contains('systemctl restart') ||
        c.contains('systemctl stop') ||
        c.contains('docker rm') ||
        c.contains('docker prune') ||
        c.contains('git reset --hard') ||
        c.contains('git clean') ||
        c.contains('apt remove') ||
        c.contains('apt purge') ||
        c.contains('brew uninstall') ||
        c.contains('kill ') ||
        c.contains('pkill ') ||
        c.contains('chmod ') ||
        c.contains('chown ') ||
        c.contains('rm ') ||
        c.contains('mv ') ||
        c.contains('truncate ')) {
      return AiRisk.caution;
    }
    return AiRisk.safe;
  }

  static AiRisk _highestRisk(AiRisk a, AiRisk b) =>
      a.index >= b.index ? a : b;

  static String _systemPrompt(String os) {
    final target = switch (os.toLowerCase()) {
      'macos' => 'macOS with zsh/bash',
      'windows' => 'Windows with PowerShell',
      _ => 'Linux with bash',
    };
    return '''
You are the command generator inside SSHLink, an SSH client. The user describes a task in natural language and you return exactly one copy-pasteable shell command for $target.

Rules:
- Reply with JSON only, no Markdown fences: {"command":"...","explanation":"one short sentence","risk":"safe|caution|danger"}.
- The command must run unchanged in a terminal on $target.
- Prefer read-only commands. If the command deletes, restarts, reboots, formats, changes permissions or pipes a download into a shell, mark risk as danger.
- Do not invent IP addresses, usernames, passwords or keys. Use placeholders like <host>, <service> or <path> when needed.
- Do not include multiple unrelated commands.
- Explain briefly what the command does and its side effects.
''';
  }

  static String _httpError(int status, String body) {
    String detail = '';
    try {
      final decoded = jsonDecode(body);
      if (decoded is Map) {
        final error = decoded['error'];
        if (error is Map && error['message'] is String) detail = ': ${error['message']}';
        if (error is String) detail = ': $error';
      }
    } catch (_) {
      // Ignore body parsing errors.
    }
    return switch (status) {
      401 || 403 => 'The API key was rejected by the provider$detail.',
      404 => 'Endpoint not found. Check the base URL and model$detail.',
      429 => 'The provider is rate limiting requests. Try again later$detail.',
      _ => 'Provider error $status$detail.',
    };
  }
}
