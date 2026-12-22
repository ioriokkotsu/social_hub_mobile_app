import 'dart:async';
import 'dart:convert';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import 'package:image_picker/image_picker.dart';

import '../config/app_config.dart';

final ImagePicker _picker = ImagePicker();

const Set<String> _allowedExtensions = {'.jpg', '.jpeg', '.png', '.webp'};
const Set<String> _allowedMimeTypes = {
  'image/jpeg',
  'image/jpg',
  'image/png',
  'image/webp',
};

String _extractExtension(String name) {
  final clean = name.split('?').first.split('#').first;
  final dotIndex = clean.lastIndexOf('.');
  if (dotIndex < 0 || dotIndex == clean.length - 1) {
    return '';
  }
  return clean.substring(dotIndex).toLowerCase();
}

Future<XFile?> pickImage() async {
  return await _picker.pickImage(source: ImageSource.gallery);
}

Future<String?> uploadToCloudinary(XFile file) async {
  final cloudName = AppConfig.cloudinaryCloudName.trim();
  final uploadPreset = AppConfig.cloudinaryUploadPreset.trim();

  if (cloudName.isEmpty || uploadPreset.isEmpty) {
    throw StateError(
      'Cloudinary is not configured. Pass CLOUDINARY_CLOUD_NAME and CLOUDINARY_UPLOAD_PRESET via --dart-define-from-file=.env.',
    );
  }

  final nameExt = _extractExtension(file.name);
  final pathExt = _extractExtension(file.path);
  final ext = nameExt.isNotEmpty ? nameExt : pathExt;
  final mime = file.mimeType?.toLowerCase();

  final hasValidExtension = ext.isNotEmpty && _allowedExtensions.contains(ext);
  final hasValidMimeWithoutExt =
      ext.isEmpty && mime != null && _allowedMimeTypes.contains(mime);

  if (!hasValidExtension && !hasValidMimeWithoutExt) {
    throw ArgumentError(
      'Unsupported image format. Allowed formats: .jpg, .jpeg, .png, .webp.',
    );
  }

  final bytes = await file.readAsBytes();
  if (bytes.isEmpty) {
    throw ArgumentError('Selected image file is empty.');
  }
  if (bytes.length > AppConfig.maxUploadBytes) {
    final maxMb = (AppConfig.maxUploadBytes / (1024 * 1024)).toStringAsFixed(0);
    throw ArgumentError('Image exceeds the $maxMb MB upload limit.');
  }

  final filename = file.name.trim().isNotEmpty
      ? file.name.trim()
      : 'upload${ext.isNotEmpty ? ext : '.jpg'}';

  try {
    final url = Uri.https(
      'api.cloudinary.com',
      '/v1_1/$cloudName/image/upload',
    );

    final request = http.MultipartRequest('POST', url)
      ..fields['upload_preset'] = uploadPreset
      ..files.add(
        http.MultipartFile.fromBytes('file', bytes, filename: filename),
      );

    final response = await request.send().timeout(const Duration(seconds: 30));
    final resBody = await response.stream
        .bytesToString()
        .timeout(const Duration(seconds: 30));

    if (response.statusCode == 200) {
      final data = jsonDecode(resBody);
      if (data is Map<String, dynamic>) {
        final secureUrl = data['secure_url'];
        if (secureUrl is String && secureUrl.trim().isNotEmpty) {
          debugPrint('UPLOAD SUCCESS: $secureUrl');
          return secureUrl;
        }
      }
      debugPrint('UPLOAD FAILED: Missing secure_url in response');
      return null;
    } else {
      debugPrint('UPLOAD FAILED: ${response.statusCode} - $resBody');
      return null;
    }
  } on TimeoutException catch (e) {
    debugPrint('UPLOAD TIMEOUT: $e');
    return null;
  } catch (e) {
    debugPrint('UPLOAD ERROR: $e');
    return null;
  }
}

Future<String?> updateProfilePicture(String uid) async {
  if (uid.trim().isEmpty) {
    throw ArgumentError('User ID cannot be empty.');
  }

  final image = await pickImage();
  if (image == null) {
    debugPrint('No image selected');
    return null;
  }

  final imageUrl = await uploadToCloudinary(image);
  if (imageUrl == null) {
    debugPrint('Upload failed');
    return null;
  }

  await FirebaseFirestore.instance.collection('users').doc(uid).update({
    'profileURL': imageUrl,
    'updatedAt': FieldValue.serverTimestamp(),
  });

  debugPrint('PROFILE UPDATED SUCCESSFULLY');
  return imageUrl;
}