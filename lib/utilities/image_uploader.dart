import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:dio/dio.dart';
import 'package:image_picker/image_picker.dart';
import 'package:vancroft/utilities/appClient.dart';

class ImageUploadUtils {
  final ApiClient _apiClient = ApiClient();
  final ImagePicker _picker = ImagePicker();

  /// Converts a File to a Base64 string
  Future<String> convertToBase64(File imageFile) async {
    try {
      final bytes = await imageFile.readAsBytes();
      final base64String = base64Encode(bytes);
      return base64String;
    } catch (e) {
      print('Error converting image to Base64: $e');
      rethrow;
    }
  }

  Future<File?> pickFromGallery({
    double? maxWidth,
    double? maxHeight,
    int imageQuality = 85,
  }) async {
    final XFile? picked = await _picker.pickImage(
      source: ImageSource.gallery,
      maxWidth: maxWidth,
      maxHeight: maxHeight,
      imageQuality: imageQuality,
    );
    return picked != null ? File(picked.path) : null;
  }

  Future<File?> pickFromCamera({
    double? maxWidth,
    double? maxHeight,
    int imageQuality = 85,
    CameraDevice preferredCamera = CameraDevice.rear,
  }) async {
    final XFile? picked = await _picker.pickImage(
      source: ImageSource.camera,
      maxWidth: maxWidth,
      maxHeight: maxHeight,
      imageQuality: imageQuality,
      preferredCameraDevice: preferredCamera,
    );
    return picked != null ? File(picked.path) : null;
  }

  Future<File?> showPickerSheet(
    BuildContext context, {
    double? maxWidth,
    double? maxHeight,
    int imageQuality = 85,
  }) async {
    final File? result = await showModalBottomSheet<File?>(
      context: context,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(16)),
      ),
      builder: (bottomSheetContext) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const SizedBox(height: 8),
            Container(
              width: 40,
              height: 4,
              decoration: BoxDecoration(
                color: Colors.grey.shade300,
                borderRadius: BorderRadius.circular(2),
              ),
            ),
            const SizedBox(height: 12),
            ListTile(
              leading: const Icon(Icons.photo_library_outlined),
              title: const Text('Choose from Gallery'),
              onTap: () async {
                final file = await pickFromGallery(
                  maxWidth: maxWidth,
                  maxHeight: maxHeight,
                  imageQuality: imageQuality,
                );
                if (bottomSheetContext.mounted) {
                  Navigator.pop(bottomSheetContext, file);
                }
              },
            ),
            ListTile(
              leading: const Icon(Icons.camera_alt_outlined),
              title: const Text('Take a Photo'),
              onTap: () async {
                final file = await pickFromCamera(
                  maxWidth: maxWidth,
                  maxHeight: maxHeight,
                  imageQuality: imageQuality,
                );
                if (bottomSheetContext.mounted) {
                  Navigator.pop(bottomSheetContext, file);
                }
              },
            ),
            const SizedBox(height: 8),
          ],
        ),
      ),
    );

    return result;
  }

  /// Uploads a Base64 encoded image to the specified endpoint
  Future<Response> uploadImageBase64(
    String endpoint,
    File imageFile, {
    String imageKey = 'image',
  }) async {
    try {
      // 1. Convert the image file to base64
      final base64Image = await convertToBase64(imageFile);

      // 2. Prepare the payload
      final data = {imageKey: base64Image};

      // 3. Upload using the existing ApiClient
      final response = await _apiClient.post(endpoint, data);
      return response;
    } catch (e) {
      print('Error uploading image: $e');
      rethrow;
    }
  }
}
