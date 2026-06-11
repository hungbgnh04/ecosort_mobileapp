import 'dart:math';
import 'dart:typed_data';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart' show rootBundle;
import 'package:image/image.dart' as img;
import 'package:flutter_onnxruntime/flutter_onnxruntime.dart';

class GarbagePrediction {
  final int index;
  final String label;
  final double confidence; // 0..1
  final List<double> probs;

  const GarbagePrediction({
    required this.index,
    required this.label,
    required this.confidence,
    required this.probs,
  });
}

class GarbageClassifier {
  GarbageClassifier._();
  static final GarbageClassifier instance = GarbageClassifier._();

  static const String _modelAssetPath =
      'assets/models/ecosort_transport_model.onnx';

  /// Nếu ONNX của bạn export theo NCHW (thường là vậy với Ultralytics), để true.
  /// Nếu model ONNX là NHWC, set false.
  static const bool _defaultIsNchw = true;

  final OnnxRuntime _ort = OnnxRuntime();
  OrtSession? _session;

  late String _inputName;
  late String _outputName;

  // Input model
  int _inH = 224;
  int _inW = 224;
  int _inC = 3;
  bool _isNchw = _defaultIsNchw;

  // Output classes for assets/models/ecosort_transport_model.onnx.
  // ONNX metadata names: hazardous(0), metal(1), organic(2), paper_carton(3), plastic(4), rubber_tire(5)
  static const List<String> keys = [
    'hazardous',
    'metal',
    'organic',
    'paper_carton',
    'plastic',
    'rubber_tire',
  ];

  static const List<String> labelsVi = [
    'Rác nguy hại',
    'Kim loại',
    'Rác hữu cơ',
    'Giấy / Carton',
    'Rác nhựa',
    'Cao su / Lốp xe',
  ];

  Future<void> load() async {
    if (_session != null) return;

    // Create session from assets
    _session = await _ort.createSessionFromAsset(_modelAssetPath);

    // Names from model
    _inputName = _session!.inputNames.isNotEmpty
        ? _session!.inputNames.first
        : 'images';
    _outputName = _session!.outputNames.isNotEmpty
        ? _session!.outputNames.first
        : _session!.outputNames.first;

    debugPrint(
      '[EcoSort][ONNX] session ready: input=$_inputName output=$_outputName layout=${_isNchw ? "NCHW" : "NHWC"}',
    );
  }

  Future<void> dispose() async {
    final s = _session;
    _session = null;
    if (s != null) {
      await s.close(); // flutter_onnxruntime dùng close()
    }
  }

  List<double> _softmax(List<double> logits) {
    if (logits.isEmpty) return const [];
    final m = logits.reduce(max);
    final exps = logits.map((v) => exp(v - m)).toList();
    final s = exps.fold<double>(0, (a, b) => a + b);
    if (s == 0) return List.filled(logits.length, 1.0 / logits.length);
    return exps.map((e) => e / s).toList();
  }

  bool _looksLikeProbs(List<double> raw) {
    if (raw.isEmpty) return false;
    double mn = raw[0], mx = raw[0], sum = 0;
    for (final v in raw) {
      if (v < mn) mn = v;
      if (v > mx) mx = v;
      sum += v;
    }
    return mn >= 0.0 && mx <= 1.0 && (sum - 1.0).abs() < 0.02;
  }

  // NOTE: Đã bỏ debug dump (ghi ảnh ra thư mục tạm) để clean code + bỏ dependency path_provider.

  Float32List _buildInputFromRgbImage(img.Image resized) {
    // resized is RGB
    if (_isNchw) {
      // [1,3,H,W]
      final out = Float32List(_inC * _inH * _inW);
      final hw = _inH * _inW;
      var rBase = 0;
      var gBase = hw;
      var bBase = hw * 2;

      for (int y = 0; y < _inH; y++) {
        for (int x = 0; x < _inW; x++) {
          final p = resized.getPixel(x, y); // Pixel
          final r = p.r / 255.0;
          final g = p.g / 255.0;
          final b = p.b / 255.0;
          final i = y * _inW + x;
          out[rBase + i] = r.toDouble();
          out[gBase + i] = g.toDouble();
          out[bBase + i] = b.toDouble();
        }
      }
      return out;
    } else {
      // [1,H,W,3]
      final out = Float32List(_inH * _inW * _inC);
      var idx = 0;
      for (int y = 0; y < _inH; y++) {
        for (int x = 0; x < _inW; x++) {
          final p = resized.getPixel(x, y); // Pixel
          out[idx++] = (p.r / 255.0).toDouble();
          out[idx++] = (p.g / 255.0).toDouble();
          out[idx++] = (p.b / 255.0).toDouble();
        }
      }
      return out;
    }
  }

  Future<List<double>> _run(Float32List input) async {
    await load();
    final session = _session!;

    final shape = _isNchw ? <int>[1, 3, _inH, _inW] : <int>[1, _inH, _inW, 3];
    final inputOrt = await OrtValue.fromList(input, shape);

    try {
      final outputs = await session.run({_inputName: inputOrt});

      // Lấy output theo outputName, nếu không có thì lấy phần tử đầu
      OrtValue? out = outputs[_outputName];
      out ??= outputs.isNotEmpty ? outputs.values.first : null;
      if (out == null) throw Exception('ONNX output is empty.');

      final outList = await out.asList();
      // outList thường là List<dynamic> nested => flatten
      final flat = <double>[];

      void flatten(dynamic v) {
        if (v is num) {
          flat.add(v.toDouble());
        } else if (v is List) {
          for (final e in v) flatten(e);
        }
      }

      flatten(outList);
      return flat;
    } finally {
      // Dispose tensors/outputs
      inputOrt.dispose();
    }
  }

  Future<List<double>> predictProbsFromImageBytes(Uint8List bytes) async {
    await load();

    final decoded0 = img.decodeImage(bytes);
    if (decoded0 == null) throw Exception('Không decode được ảnh.');

    final baked = img.bakeOrientation(decoded0);
    return predictProbsFromDecodedImage(baked);
  }

  Future<List<double>> predictProbsFromDecodedImage(img.Image image) async {
    await load();

    final resized = img.copyResize(image, width: _inW, height: _inH);
    final input = _buildInputFromRgbImage(resized);
    final raw = await _run(input);

    if (kDebugMode) {
      final sum = raw.fold<double>(0, (a, b) => a + b);
      debugPrint(
        '[EcoSort][ONNX] raw(len=${raw.length}, sum=${sum.toStringAsFixed(4)})',
      );
    }

    final probs = _looksLikeProbs(raw) ? raw : _softmax(raw);

    // Clamp về 6 class nếu output dài hơn
    final out = probs.length > labelsVi.length
        ? probs.sublist(0, labelsVi.length)
        : probs;
    return out;
  }

  Future<GarbagePrediction> predictFromDecodedImage(img.Image image) async {
    final probs = await predictProbsFromDecodedImage(image);

    int best = 0;
    for (int i = 1; i < probs.length; i++) {
      if (probs[i] > probs[best]) best = i;
    }

    return GarbagePrediction(
      index: best,
      label: best < labelsVi.length ? labelsVi[best] : 'Unknown',
      confidence: probs[best],
      probs: probs,
    );
  }

  Future<GarbagePrediction> predictFromImageBytes(Uint8List bytes) async {
    final probs = await predictProbsFromImageBytes(bytes);

    int best = 0;
    for (int i = 1; i < probs.length; i++) {
      if (probs[i] > probs[best]) best = i;
    }

    return GarbagePrediction(
      index: best,
      label: best < labelsVi.length ? labelsVi[best] : 'Unknown',
      confidence: probs[best],
      probs: probs,
    );
  }

  /// Preview grayscale (Y plane) – vẫn chạy được nhưng chỉ để gating nhanh.
  Future<GarbagePrediction> predictFromPreviewGray(
    Uint8List yPlane,
    int srcW,
    int srcH,
  ) async {
    await load();

    // Build a fake RGB image from grayscale
    final rgb = img.Image(width: _inW, height: _inH);
    for (int y = 0; y < _inH; y++) {
      final sy = (y * srcH) ~/ _inH;
      final rowBase = sy * srcW;
      for (int x = 0; x < _inW; x++) {
        final sx = (x * srcW) ~/ _inW;
        final l = yPlane[rowBase + sx];
        rgb.setPixelRgba(x, y, l, l, l, 255);
      }
    }

    final input = _buildInputFromRgbImage(rgb);
    final raw = await _run(input);
    final probs = _looksLikeProbs(raw) ? raw : _softmax(raw);
    final out = probs.length > labelsVi.length
        ? probs.sublist(0, labelsVi.length)
        : probs;

    int best = 0;
    for (int i = 1; i < out.length; i++) {
      if (out[i] > out[best]) best = i;
    }

    return GarbagePrediction(
      index: best,
      label: best < labelsVi.length ? labelsVi[best] : 'Unknown',
      confidence: out[best],
      probs: out,
    );
  }

  /// Return top-k indexes sorted by probability (desc).
  /// Example: topK([0.1, 0.7, 0.2], k:2) => [1,2]
  /// Return top-k as (classIndex, probability) sorted desc.
  List<MapEntry<int, double>> topK(List<double> probs, {int k = 2}) {
    if (probs.isEmpty) return const [];
    final kk = k.clamp(1, probs.length);

    final entries = List<MapEntry<int, double>>.generate(
      probs.length,
      (i) => MapEntry(i, probs[i]),
    );

    entries.sort((a, b) => b.value.compareTo(a.value));
    return entries.take(kk).toList();
  }
}
