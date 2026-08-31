import 'dart:io';
import 'package:flutter/material.dart';
import 'package:file_picker/file_picker.dart';
import 'package:image_picker/image_picker.dart';
import 'package:image_cropper/image_cropper.dart';
import 'package:permission_handler/permission_handler.dart';
import '../../core/vault/vault.dart';

class CaptureService {
  final Vault vault;
  CaptureService(this.vault);

  Future<String?> pickAndCropPhoto({bool fromCamera = true}) async {
    try {
      // permissions
      if (fromCamera) {
        final s = await Permission.camera.request();
        if (!s.isGranted) return null;
      } else {
        final s = await Permission.photos.request();
        // on Android 13+ photos permission may be limited; still try
        if (!s.isGranted && !s.isLimited) {
          // fallback to file_picker
        }
      }
      final picker = ImagePicker();
      final XFile? picked = await picker.pickImage(
        source: fromCamera ? ImageSource.camera : ImageSource.gallery,
        imageQuality: 92,
        maxWidth: 2048,
      );
      if (picked == null) return null;
      final cropped = await ImageCropper().cropImage(
        sourcePath: picked.path,
        compressQuality: 90,
        uiSettings: [
          AndroidUiSettings(toolbarTitle: 'Crop', toolbarColor: const Color(0xFF0E0D12), activeControlsWidgetColor: const Color(0xFF8B7FF5), initAspectRatio: CropAspectRatioPreset.original, lockAspectRatio: false),
          IOSUiSettings(title: 'Crop'),
        ],
      );
      final src = cropped?.path ?? picked.path;
      return await vault.copyAsset(src);
    } catch (_) {
      // fallback to file picker
      try {
        final res = await FilePicker.platform.pickFiles(type: FileType.image, allowMultiple: false);
        if (res == null || res.files.single.path == null) return null;
        return await vault.copyAsset(res.files.single.path!);
      } catch (_) {
        return null;
      }
    }
  }

  Future<List<String>> pickMultipleImages() async {
    try {
      final res = await FilePicker.platform.pickFiles(type: FileType.image, allowMultiple: true, withData: false);
      if (res == null) return [];
      final out = <String>[];
      for (final f in res.files) {
        if (f.path == null) continue;
        out.add(await vault.copyAsset(f.path!));
      }
      return out;
    } catch (_) {
      return [];
    }
  }
}
