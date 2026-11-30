import 'dart:convert';
import 'dart:typed_data';
import 'package:http/http.dart' as http;

class AiWasteClassifierService {
  final String apiKey; // KHÔNG NÊN hardcode trong app (demo thôi)
  AiWasteClassifierService(this.apiKey);

  static const Duration _requestTimeout = Duration(seconds: 20);

  static const labels = [
    "hazardous",
    "inorganic_other",
    "metal_glass",
    "organic",
    "paper",
    "plastic",
  ];

  Future<String> classifyWaste({
    required Uint8List imageBytes,
    // criteria text from the local waste guide.
    required String criteriaText,
  }) async {
    final b64 = base64Encode(imageBytes);
    final url = Uri.parse("https://api.openai.com/v1/responses");

    final body = {
      "model": "gpt-4.1-mini", // có thể đổi model
      "input": [
        {
          "role": "user",
          "content": [
            {
              "type": "text",
              "text":
                  """
Bạn là hệ thống phân loại rác. Hãy phân loại ảnh rác vào đúng 1 trong các nhãn sau:
${labels.join(", ")}.

Tiêu chí phân loại (bắt buộc tuân thủ):
$criteriaText

Chỉ trả về JSON đúng schema: {"label":"<one_of_labels>","reason":"<ngắn gọn>"}
""",
            },
            {"type": "input_image", "image_url": "data:image/jpeg;base64,$b64"},
          ],
        },
      ],
      "response_format": {
        "type": "json_schema",
        "json_schema": {
          "name": "waste_label",
          "schema": {
            "type": "object",
            "properties": {
              "label": {"type": "string", "enum": labels},
              "reason": {"type": "string"},
            },
            "required": ["label", "reason"],
            "additionalProperties": false,
          },
        },
      },
    };

    final resp = await http
        .post(
          url,
          headers: {
            "Authorization": "Bearer $apiKey",
            "Content-Type": "application/json",
          },
          body: jsonEncode(body),
        )
        .timeout(_requestTimeout);

    if (resp.statusCode < 200 || resp.statusCode >= 300) {
      throw Exception("OpenAI error ${resp.statusCode}: ${resp.body}");
    }

    final decoded = jsonDecode(resp.body);
    if (decoded is! Map<String, dynamic>) {
      throw Exception("OpenAI response is not a JSON object.");
    }

    final outputText = _extractOutputText(decoded);
    final out = _decodeClassifierJson(outputText);
    final label = (out["label"] ?? "").toString();
    if (!labels.contains(label)) {
      throw Exception("Invalid waste label from AI: $label");
    }
    return label;
  }

  String _extractOutputText(Map<String, dynamic> response) {
    final direct = response["output_text"]?.toString().trim();
    if (direct != null && direct.isNotEmpty) return direct;

    final output = response["output"];
    if (output is List) {
      final buffer = StringBuffer();
      for (final item in output) {
        if (item is! Map<String, dynamic>) continue;
        final content = item["content"];
        if (content is! List) continue;
        for (final part in content) {
          if (part is! Map<String, dynamic>) continue;
          final text = part["text"] ?? part["output_text"];
          if (text != null) buffer.write(text.toString());
        }
      }
      final merged = buffer.toString().trim();
      if (merged.isNotEmpty) return merged;
    }

    throw Exception("OpenAI response does not contain text output.");
  }

  Map<String, dynamic> _decodeClassifierJson(String outputText) {
    try {
      final decoded = jsonDecode(outputText);
      if (decoded is Map<String, dynamic>) return decoded;
    } catch (_) {
      // Some models may wrap JSON in extra text. Fallback to the first JSON object.
    }

    final start = outputText.indexOf('{');
    final end = outputText.lastIndexOf('}');
    if (start >= 0 && end > start) {
      final candidate = outputText.substring(start, end + 1);
      final decoded = jsonDecode(candidate);
      if (decoded is Map<String, dynamic>) return decoded;
    }

    throw Exception("Cannot parse classifier JSON from AI output.");
  }
}
