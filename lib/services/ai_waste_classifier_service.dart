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
    required String
    criteriaText, // tóm tắt tiêu chí từ tài liệu hướng dẫn của bạn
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

    final j = jsonDecode(resp.body);

    // Responses API: text output nằm trong output_text (tùy model/format)
    // để đơn giản: parse tất cả text segments và decode JSON.
    final outputText = (j["output_text"] ?? "").toString();
    final out = jsonDecode(outputText) as Map<String, dynamic>;

    return out["label"] as String;
  }
}
