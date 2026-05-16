import 'dart:io';
import 'package:flutter/services.dart';
import 'package:flutter/foundation.dart';
import 'package:tflite_flutter/tflite_flutter.dart';
import 'package:image/image.dart' as img;

class ClassifierService {
  Interpreter? _interpreter;
  List<String> _labels = [];
  static const int _inputSize = 224;
  bool _modelLoaded = false;
  bool _labelsLoaded = false;

  ClassifierService() {
    _loadModel();
  }

  Future<void> _loadModel() async {
    // Try to load model
    try {
      _interpreter = await Interpreter.fromAsset('assets/model.tflite');
      _modelLoaded = true;
      debugPrint('✅ TFLITE MODEL LOADED');
      
      // Print model details
      final inputShape = _interpreter!.getInputTensor(0).shape;
      final outputShape = _interpreter!.getOutputTensor(0).shape;
      final inputType = _interpreter!.getInputTensor(0).type;
      final outputType = _interpreter!.getOutputTensor(0).type;
      debugPrint('   Input shape: $inputShape');
      debugPrint('   Output shape: $outputShape');
      debugPrint('   Input type: $inputType');
      debugPrint('   Output type: $outputType');
    } catch (e) {
      _modelLoaded = false;
      debugPrint('❌ MODEL LOAD FAILED: $e');
    }
    
    // Try to load labels - try multiple filenames
    final labelFilenames = [
      'assets/labels.txt',
      'assets/labels (1).txt',
    ];
    
    for (final filename in labelFilenames) {
      try {
        final labelsData = await rootBundle.loadString(filename);
        _labels = labelsData
            .split('\n')
            .where((l) => l.trim().isNotEmpty)
            .map((l) => l.trim())
            .toList();
        _labelsLoaded = true;
        debugPrint('✅ LABELS LOADED from $filename');
        debugPrint('   Labels: $_labels');
        break;
      } catch (e) {
        debugPrint('⚠️ Could not load $filename: $e');
      }
    }
    
    if (!_labelsLoaded) {
      debugPrint('❌ NO LABELS FILE FOUND - using fallback [garbage, normal, pothole]');
      _labels = ['garbage', 'normal', 'pothole'];
    }
  }

  Future<Map<String, dynamic>> classifyImage(File imageFile) async {
    if (_interpreter == null) {
      await _loadModel();
    }
    if (_interpreter == null) {
      debugPrint('❌ Cannot classify: model not loaded');
      return {'label': 'normal', 'confidence': 0.0};
    }

    try {
      final bytes = await imageFile.readAsBytes();
      final rawImage = img.decodeImage(Uint8List.fromList(bytes));
      if (rawImage == null) {
        debugPrint('❌ Failed to decode image');
        return {'label': 'normal', 'confidence': 0.0};
      }

      debugPrint('📸 Image: ${rawImage.width}x${rawImage.height}');

      final resized = img.copyResize(rawImage, width: _inputSize, height: _inputSize);

      // Sample a few pixels to verify preprocessing
      final samplePixel = resized.getPixel(112, 112); // center pixel
      final sampleR = samplePixel.r;
      final sampleG = samplePixel.g;
      final sampleB = samplePixel.b;
      debugPrint('   Center pixel raw RGB: ($sampleR, $sampleG, $sampleB)');
      debugPrint('   Normalized to [-1,1]: (${(sampleR/127.5)-1.0}, ${(sampleG/127.5)-1.0}, ${(sampleB/127.5)-1.0})');

      // Build input tensor with [-1, 1] normalization (MobileNetV2 standard)
      final input = List.generate(
        1,
        (_) => List.generate(
          _inputSize,
          (y) => List.generate(
            _inputSize,
            (x) {
              final pixel = resized.getPixel(x, y);
              return [
                (pixel.r / 127.5) - 1.0,
                (pixel.g / 127.5) - 1.0,
                (pixel.b / 127.5) - 1.0,
              ];
            },
          ),
        ),
      );

      final outputSize = _labels.isNotEmpty ? _labels.length : 3;
      final output = List.filled(outputSize, 0.0).reshape([1, outputSize]);
      _interpreter!.run(input, output);

      final scores = List<double>.from(output[0] as List);
      
      // Print ALL probabilities for debugging
      debugPrint('🎯 Model output:');
      for (int i = 0; i < scores.length; i++) {
        final lbl = i < _labels.length ? _labels[i] : 'class_$i';
        debugPrint('   [$i] $lbl: ${(scores[i] * 100).toStringAsFixed(2)}%');
      }
      
      // Find max
      double maxScore = scores[0];
      int maxIdx = 0;
      for (int i = 1; i < scores.length; i++) {
        if (scores[i] > maxScore) {
          maxScore = scores[i];
          maxIdx = i;
        }
      }

      final label = _labels.isNotEmpty && maxIdx < _labels.length
          ? _labels[maxIdx].toLowerCase()
          : ['garbage', 'normal', 'pothole'][maxIdx.clamp(0, 2)];

      debugPrint('✅ FINAL: "$label" with ${(maxScore * 100).toStringAsFixed(2)}% confidence');
      debugPrint('---');

      return {'label': label, 'confidence': maxScore};
    } catch (e, stack) {
      debugPrint('❌ Classification error: $e');
      debugPrint('   Stack: $stack');
      return {'label': 'normal', 'confidence': 0.0};
    }
  }

  void dispose() {
    _interpreter?.close();
  }
}
