import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

class PickedStudyFile {
  const PickedStudyFile({
    required this.path,
    required this.name,
    required this.size,
    required this.mimeType,
  });

  final String path;
  final String name;
  final int size;
  final String mimeType;

  String get extension {
    final idx = name.lastIndexOf('.');
    if (idx < 0 || idx == name.length - 1) return '';
    return name.substring(idx + 1).toUpperCase();
  }

  String get readableSize {
    if (size <= 0) return '0 KB';
    if (size < 1024) return '$size B';
    final kb = size / 1024;
    if (kb < 1024) return '${kb.toStringAsFixed(1)} KB';
    final mb = kb / 1024;
    return '${mb.toStringAsFixed(2)} MB';
  }
}

class FilePickerService {
  static const int maxStudyMaterialBytes = 30 * 1024 * 1024; // 30 MB
  static const List<String> allowedExtensions = [
    'PDF',
    'DOC',
    'DOCX',
    'PPT',
    'PPTX',
    'JPG',
    'PNG',
  ];

  static const _channel = MethodChannel('blumark/files');

  Future<PickedStudyFile?> pickStudyMaterial() async {
    final result = await _channel.invokeMapMethod<String, dynamic>(
      'pickStudyMaterial',
    );
    if (result == null) return null;
    final path = result['path']?.toString() ?? '';
    final name = result['name']?.toString() ?? 'document';
    final mimeType =
        result['mimeType']?.toString() ?? 'application/octet-stream';
    final size = (result['size'] as num?)?.toInt() ?? 0;
    if (path.isEmpty) return null;
    return PickedStudyFile(
      path: path,
      name: name,
      size: size,
      mimeType: mimeType,
    );
  }
}

final filePickerServiceProvider = Provider<FilePickerService>(
  (ref) => FilePickerService(),
);
