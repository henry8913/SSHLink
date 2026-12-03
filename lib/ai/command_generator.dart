import 'dart:async';
import 'dart:convert';
import 'dart:io';

enum AiProvider {
  openai,
  openrouter,
  anthropic,
  gemini,
  custom;

  static AiProvider parse(String? value) {
    return AiProvider.values.firstWhere((item) => item.name == value, orElse: () => AiProvider.openai);
  }

  String get label => switch (this) {
        AiProvider.openai => 'OpenAI',
        AiProvider.openrouter => 'OpenRouter',
        AiProvider.anthropic => 'Claude',
        AiProvider.gemini => 'Gemini',
        AiProvider.custom => 'Custom',
      };

  String get defaultBaseUrl => switch (this) {
        AiProvider.openai => 'https://api.openai.com/v1',
        AiProvider.openrouter => 'https://openrouter.ai/api/v1',
        AiProvider.anthropic => 'https://api.anthropic.com',
        AiProvider.gemini => 'https://generativelanguage.googleapis.com',
        AiProvider.custom => 'https://',
      };

  String get defaultModel => switch (this) {
        AiProvider.openai => 'gpt-4o-mini',
        AiProvider.openrouter => 'openai/gpt-4o-mini',
        AiProvider.anthropic => 'claude-sonnet-4-5',
        AiProvider.gemini => 'gemini-2.5-flash',
        AiProvider.custom => 'gpt-4o-mini',
      };
}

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
    AiProvider provider = AiProvider.openai,
    String? apiKey,
    Duration timeout = const Duration(seconds: 35),
  }) async {
    final trimmedPrompt = prompt.trim();
    if (trimmedPrompt.isEmpty) throw const AiException('Describe the command you need.');
    if (model.trim().isEmpty) throw const AiException('Set a model in AI settings.');
    final key = apiKey?.trim() ?? '';
    final system = _systemPrompt(os);

    try {
      final content = switch (provider) {
        AiProvider.anthropic => await _anthropic(
            prompt: trimmedPrompt,
            system: system,
            baseUrl: baseUrl,
            model: model,
            apiKey: key,
            timeout: timeout,
          ),
        AiProvider.gemini => await _gemini(
            prompt: trimmedPrompt,
            system: system,
            baseUrl: baseUrl,
            model: model,
            apiKey: key,
            timeout: timeout,
          ),
        AiProvider.openai || AiProvider.openrouter || AiProvider.custom => await _openAi(
            prompt: trimmedPrompt,
            system: system,
            baseUrl: baseUrl,
            model: model,
            apiKey: key,
            timeout: timeout,
          ),
      };
      return parse(content);
    } on AiException {
      rethrow;
    } on TimeoutException {
      throw const AiException('The provider did not answer in time.');
    } on SocketException {
      throw const AiException('Cannot reach the provider. Check the URL and your connection.');
    } on FormatException {
      throw const AiException('The provider returned invalid JSON.');
    }
  }

  static Future<String> _openAi({
    required String prompt,
    required String system,
    required String baseUrl,
    required String model,
    required String apiKey,
    required Duration timeout,
  }) async {
    final headers = <String, String>{};
    if (apiKey.isNotEmpty) headers[HttpHeaders.authorizationHeader] = 'Bearer $apiKey';
    final decoded = await _post(
      endpoint(baseUrl),
      headers,
      {
        'model': model.trim(),
        'temperature': 0.2,
        'messages': [
          {'role': 'system', 'content': system},
          {'role': 'user', 'content': prompt},
        ],
      },
      timeout,
    );
    final choices = decoded['choices'];
    if (choices is! List || choices.isEmpty) throw const AiException('The provider returned no command.');
    final message = choices.first is Map ? (choices.first as Map)['message'] : null;
    final content = message is Map ? message['content'] : null;
    if (content is! String || content.trim().isEmpty) {
      throw const AiException('The provider returned an empty response.');
    }
    return content;
  }

  static Future<String> _anthropic({
    required String prompt,
    required String system,
    required String baseUrl,
    required String model,
    required String apiKey,
    required Duration timeout,
  }) async {
    if (apiKey.isEmpty) throw const AiException('Add the Claude API key in AI settings.');
    final decoded = await _post(
      anthropicEndpoint(baseUrl),
      {
        'x-api-key': apiKey,
        'anthropic-version': '2023-06-01',
      },
      {
        'model': model.trim(),
        'max_tokens': 1024,
        'temperature': 0.2,
        'system': system,
        'messages': [
          {'role': 'user', 'content': prompt},
        ],
      },
      timeout,
    );
    final blocks = decoded['content'];
    if (blocks is List) {
      final text = blocks
          .whereType<Map>()
          .where((block) => block['type'] == 'text')
          .map((block) => block['text']?.toString() ?? '')
          .join('\n')
          .trim();
      if (text.isNotEmpty) return text;
    }
    throw const AiException('Claude returned an empty response.');
  }

  static Future<String> _gemini({
    required String prompt,
    required String system,
    required String baseUrl,
    required String model,
    required String apiKey,
    required Duration timeout,
  }) async {
    if (apiKey.isEmpty) throw const AiException('Add the Gemini API key in AI settings.');
    final decoded = await _post(
      geminiEndpoint(baseUrl, model),
      {'x-goog-api-key': apiKey},
      {
        'systemInstruction': {
          'parts': [
            {'text': system},
          ],
        },
        'contents': [
          {
            'role': 'user',
            'parts': [
              {'text': prompt},
            ],
          },
        ],
        'generationConfig': {'temperature': 0.2},
      },
      timeout,
    );
    final candidates = decoded['candidates'];
    if (candidates is List && candidates.isNotEmpty) {
      final content = candidates.first is Map ? (candidates.first as Map)['content'] : null;
      final parts = content is Map ? content['parts'] : null;
      if (parts is List) {
        final text = parts.whereType<Map>().map((part) => part['text']?.toString() ?? '').join('').trim();
        if (text.isNotEmpty) return text;
      }
    }
    throw const AiException('Gemini returned an empty response.');
  }

  static Future<Map<String, dynamic>> _post(
    Uri uri,
    Map<String, String> headers,
    Map<String, Object?> body,
    Duration timeout,
  ) async {
    if (uri.scheme != 'https' && !_isLocalHost(uri.host)) {
      throw const AiException('Use an https:// endpoint for AI requests.');
    }
    final client = HttpClient()..connectionTimeout = timeout;
    try {
      final request = await client.postUrl(uri).timeout(timeout);
      request.headers.contentType = ContentType.json;
      request.headers.set(HttpHeaders.acceptHeader, 'application/json');
      headers.forEach(request.headers.set);
      request.write(jsonEncode(body));
      final response = await request.close().timeout(timeout);
      final text = await utf8.decoder.bind(response).join();
      if (response.statusCode < 200 || response.statusCode >= 300) {
        throw AiException(_httpError(response.statusCode, text));
      }
      final decoded = jsonDecode(text);
      if (decoded is! Map<String, dynamic>) throw const AiException('Unexpected response from the provider.');
      return decoded;
    } finally {
      client.close(force: true);
    }
  }

  static bool _isLocalHost(String host) {
    if (host == 'localhost' || host == '127.0.0.1' || host == '::1' || host.endsWith('.local')) return true;
    if (host.startsWith('10.') || host.startsWith('192.168.')) return true;
    if (host.startsWith('172.')) {
      final parts = host.split('.');
      if (parts.length > 1) {
        final second = int.tryParse(parts[1]) ?? 0;
        return second >= 16 && second <= 31;
      }
    }
    return false;
  }

  static Uri anthropicEndpoint(String baseUrl) {
    var base = baseUrl.trim();
    if (base.isEmpty) base = AiProvider.anthropic.defaultBaseUrl;
    while (base.endsWith('/')) {
      base = base.substring(0, base.length - 1);
    }
    if (base.endsWith('/v1/messages')) return Uri.parse(base);
    if (base.endsWith('/v1')) return Uri.parse('$base/messages');
    return Uri.parse('$base/v1/messages');
  }

  static Uri geminiEndpoint(String baseUrl, String model) {
    final cleanModel = model.trim().replaceFirst(RegExp(r'^models/'), '');
    var base = baseUrl.trim();
    if (base.isEmpty) base = AiProvider.gemini.defaultBaseUrl;
    while (base.endsWith('/')) {
      base = base.substring(0, base.length - 1);
    }
    final path = base.endsWith('/v1beta')
        ? '$base/models/$cleanModel:generateContent'
        : '$base/v1beta/models/$cleanModel:generateContent';
    return Uri.parse(path);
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
