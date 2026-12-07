import 'dart:convert';

import 'package:http/http.dart' as http;
import 'package:neodym/services/player_preferences_service.dart';

/// Translates synced or static song lyric lines with in-memory caching.
///
/// Supports:
/// - **Optional AI poetic translation** powered by **Google Gemini** (multi-model
///   fallback), **ChatGPT (OpenAI)**, **Claude (Anthropic)**, or **DeepSeek**
/// - **Built-in zero-key automatic translation** (Google Translate public JSON
///   endpoint) so lyrics translation works out-of-the-box with zero setup.
class LyricsTranslationService {
  LyricsTranslationService._();

  static final LyricsTranslationService instance = LyricsTranslationService._();

  final Map<String, List<String>> _cache = {};

  /// Supported translation target languages shown in `Terjemahan lirik AI`.
  static const List<(String code, String label)> targetLanguages =
      <(String, String)>[
        ('id', 'Bahasa Indonesia (id)'),
        ('en', 'English (en)'),
        ('ja', '日本語 — Japanese (ja)'),
        ('ko', '한국어 — Korean (ko)'),
        ('zh-CN', '中文 — Chinese (zh)'),
        ('ar', 'العربية — Arabic (ar)'),
        ('es', 'Español — Spanish (es)'),
        ('fr', 'Français — French (fr)'),
        ('de', 'Deutsch — German (de)'),
        ('pt', 'Português — Portuguese (pt)'),
        ('ru', 'Русский — Russian (ru)'),
        ('hi', 'हिन्दी — Hindi (hi)'),
        ('th', 'ไทย — Thai (th)'),
        ('vi', 'Tiếng Việt — Vietnamese (vi)'),
        ('tr', 'Türkçe — Turkish (tr)'),
      ];

  Future<List<String>?> translateLines(
    List<String> lines, {
    required String targetLang,
    AiProviderType provider = AiProviderType.gemini,
    String apiKey = '',
    String geminiApiKey = '',
    String customModel = '',
    http.Client? httpClient,
  }) async {
    if (lines.isEmpty) return const [];
    final effectiveKey = apiKey.trim().isNotEmpty
        ? apiKey.trim()
        : geminiApiKey.trim();
    final effectiveProvider = apiKey.trim().isNotEmpty
        ? provider
        : (geminiApiKey.trim().isNotEmpty
              ? AiProviderType.gemini
              : AiProviderType.freeBuiltIn);

    final key =
        '${targetLang.toLowerCase()}|${effectiveKey.isNotEmpty ? effectiveProvider.key : 'auto'}|${lines.join('\n').hashCode}';
    final cached = _cache[key];
    if (cached != null && cached.length == lines.length) {
      return cached;
    }

    final ownsClient = httpClient == null;
    final client = httpClient ?? http.Client();
    try {
      List<String>? result;
      if (effectiveKey.isNotEmpty &&
          effectiveProvider != AiProviderType.freeBuiltIn) {
        result = await _translateWithExternalAi(
          client: client,
          provider: effectiveProvider,
          apiKey: effectiveKey,
          customModel: customModel.trim(),
          lines: lines,
          targetLang: targetLang,
        );
      }
      result ??= await _translateWithAutoEndpoint(
        client: client,
        lines: lines,
        targetLang: targetLang,
      );
      if (result != null && result.length == lines.length) {
        if (_cache.length >= 32) {
          _cache.remove(_cache.keys.first);
        }
        _cache[key] = result;
        return result;
      }
      return null;
    } catch (_) {
      return null;
    } finally {
      if (ownsClient) client.close();
    }
  }

  Future<List<String>?> _translateWithExternalAi({
    required http.Client client,
    required AiProviderType provider,
    required String apiKey,
    required String customModel,
    required List<String> lines,
    required String targetLang,
  }) async {
    final numbered = <String>[
      for (var i = 0; i < lines.length; i++) '${i + 1}. ${lines[i]}',
    ].join('\n');
    final prompt =
        'Translate each numbered song lyric line naturally and poetically into language "$targetLang". '
        'Return ONLY a JSON array of strings with exact length ${lines.length} matching line order. '
        'Keep empty or instrumental symbols as empty strings.\n\n$numbered';

    String? rawText;
    switch (provider) {
      case AiProviderType.freeBuiltIn:
        return null;
      case AiProviderType.gemini:
        final models = <String>[
          if (customModel.isNotEmpty) customModel,
          'gemini-2.5-flash',
          'gemini-2.0-flash',
          'gemini-2.0-flash-lite',
          'gemini-1.5-flash',
        ];
        for (final model in models.toSet()) {
          try {
            final uri = Uri.parse(
              'https://generativelanguage.googleapis.com/v1beta/models/$model:generateContent?key=${Uri.encodeQueryComponent(apiKey)}',
            );
            final res = await client
                .post(
                  uri,
                  headers: const {'Content-Type': 'application/json'},
                  body: jsonEncode({
                    'contents': [
                      {
                        'parts': [
                          {'text': prompt},
                        ],
                      },
                    ],
                    'generationConfig': {'temperature': 0.2},
                  }),
                )
                .timeout(const Duration(seconds: 12));
            if (res.statusCode == 200 && res.bodyBytes.isNotEmpty) {
              final decoded = jsonDecode(utf8.decode(res.bodyBytes));
              rawText =
                  decoded?['candidates']?[0]?['content']?['parts']?[0]?['text']
                      ?.toString()
                      .trim();
              if (rawText != null && rawText.isNotEmpty) break;
            } else if (res.statusCode == 400 ||
                res.statusCode == 401 ||
                res.statusCode == 403) {
              break;
            }
          } catch (_) {}
        }
      case AiProviderType.openai:
        rawText = await _callOpenAiCompatible(
          client: client,
          endpoint: 'https://api.openai.com/v1/chat/completions',
          apiKey: apiKey,
          model: customModel.isNotEmpty ? customModel : 'gpt-4o-mini',
          prompt: prompt,
        );
      case AiProviderType.deepseek:
        rawText = await _callOpenAiCompatible(
          client: client,
          endpoint: 'https://api.deepseek.com/chat/completions',
          apiKey: apiKey,
          model: customModel.isNotEmpty ? customModel : 'deepseek-chat',
          prompt: prompt,
        );
      case AiProviderType.claude:
        final models = <String>[
          if (customModel.isNotEmpty) customModel,
          'claude-3-5-haiku-latest',
          'claude-3-7-sonnet-latest',
          'claude-3-haiku-20240307',
        ];
        for (final model in models.toSet()) {
          try {
            final res = await client
                .post(
                  Uri.parse('https://api.anthropic.com/v1/messages'),
                  headers: {
                    'Content-Type': 'application/json',
                    'x-api-key': apiKey,
                    'anthropic-version': '2023-06-01',
                  },
                  body: jsonEncode({
                    'model': model,
                    'max_tokens': 1600,
                    'temperature': 0.2,
                    'messages': [
                      {'role': 'user', 'content': prompt},
                    ],
                  }),
                )
                .timeout(const Duration(seconds: 12));
            if (res.statusCode == 200 && res.bodyBytes.isNotEmpty) {
              final decoded = jsonDecode(utf8.decode(res.bodyBytes));
              final content = decoded?['content'];
              if (content is List && content.isNotEmpty) {
                rawText = content.first?['text']?.toString().trim();
                if (rawText != null && rawText.isNotEmpty) break;
              }
            } else if (res.statusCode == 401 || res.statusCode == 403) {
              break;
            }
          } catch (_) {}
        }
    }

    if (rawText == null || rawText.isEmpty) return null;
    try {
      var cleaned = rawText
          .replaceAll(RegExp(r'^```json\s*|\s*```$', multiLine: true), '')
          .trim();
      final start = cleaned.indexOf('[');
      final end = cleaned.lastIndexOf(']');
      if (start != -1 && end > start) {
        cleaned = cleaned.substring(start, end + 1);
      }
      final parsed = jsonDecode(cleaned);
      if (parsed is List && parsed.length == lines.length) {
        return parsed.map((e) => e?.toString().trim() ?? '').toList();
      }
    } catch (_) {}
    return null;
  }

  Future<String?> _callOpenAiCompatible({
    required http.Client client,
    required String endpoint,
    required String apiKey,
    required String model,
    required String prompt,
  }) async {
    try {
      final res = await client
          .post(
            Uri.parse(endpoint),
            headers: {
              'Content-Type': 'application/json',
              'Authorization': 'Bearer $apiKey',
            },
            body: jsonEncode({
              'model': model,
              'temperature': 0.2,
              'messages': [
                {'role': 'user', 'content': prompt},
              ],
            }),
          )
          .timeout(const Duration(seconds: 12));
      if (res.statusCode == 200 && res.bodyBytes.isNotEmpty) {
        final decoded = jsonDecode(utf8.decode(res.bodyBytes));
        return decoded?['choices']?[0]?['message']?['content']
            ?.toString()
            .trim();
      }
    } catch (_) {}
    return null;
  }

  Future<List<String>?> _translateWithAutoEndpoint({
    required http.Client client,
    required List<String> lines,
    required String targetLang,
  }) async {
    final translated = List<String>.filled(lines.length, '');
    // Batch lines into ~1400-character chunks separated by unique newlines
    final batches = <List<int>>[];
    var current = <int>[];
    var currentLen = 0;
    for (var i = 0; i < lines.length; i++) {
      final line = lines[i].trim();
      if (line.isEmpty || line == '♪' || line == '•••') continue;
      if (current.isNotEmpty && currentLen + line.length + 2 > 1400) {
        batches.add(current);
        current = <int>[];
        currentLen = 0;
      }
      current.add(i);
      currentLen += line.length + 2;
    }
    if (current.isNotEmpty) batches.add(current);
    if (batches.isEmpty) return translated;

    var anySuccess = false;
    for (final batch in batches) {
      final joined = batch.map((idx) => lines[idx].trim()).join('\n');
      final uri = Uri.https(
        'translate.googleapis.com',
        '/translate_a/single',
        <String, String>{
          'client': 'gtx',
          'sl': 'auto',
          'tl': targetLang,
          'dt': 't',
          'q': joined,
        },
      );
      try {
        final res = await client
            .get(uri, headers: const {'User-Agent': 'Mozilla/5.0'})
            .timeout(const Duration(seconds: 7));
        if (res.statusCode != 200 || res.bodyBytes.isEmpty) continue;
        final decoded = jsonDecode(utf8.decode(res.bodyBytes));
        if (decoded is! List || decoded.isEmpty || decoded[0] is! List) {
          continue;
        }
        final buf = StringBuffer();
        for (final seg in decoded[0] as List) {
          if (seg is List && seg.isNotEmpty && seg[0] is String) {
            buf.write(seg[0] as String);
          }
        }
        final outLines = buf.toString().split('\n');
        for (var j = 0; j < batch.length && j < outLines.length; j++) {
          final original = lines[batch[j]].trim();
          final resultLine = outLines[j].trim();
          if (resultLine.isNotEmpty &&
              resultLine.toLowerCase() != original.toLowerCase()) {
            translated[batch[j]] = resultLine;
            anySuccess = true;
          }
        }
      } catch (_) {}
    }

    return anySuccess ? translated : null;
  }

  void clearCache() => _cache.clear();
}
