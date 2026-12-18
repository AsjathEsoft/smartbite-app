import 'dart:io';

import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'package:path/path.dart' as p;
import 'package:sqflite/sqflite.dart';

class SmartBiteAdminImage extends StatefulWidget {
  const SmartBiteAdminImage({
    super.key,
    required this.imageUrl,
    required this.fallback,
    this.fit = BoxFit.cover,
  });

  final String? imageUrl;
  final Widget fallback;
  final BoxFit fit;

  @override
  State<SmartBiteAdminImage> createState() => _SmartBiteAdminImageState();
}

class _SmartBiteAdminImageState extends State<SmartBiteAdminImage> {
  File? _cachedFile;
  String _loadedRef = '';

  @override
  void initState() {
    super.initState();
    _loadCache();
  }

  @override
  void didUpdateWidget(covariant SmartBiteAdminImage oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.imageUrl != widget.imageUrl) {
      _cachedFile = null;
      _loadedRef = '';
      _loadCache();
    }
  }

  Future<void> _loadCache() async {
    final ref = widget.imageUrl?.trim() ?? '';
    final uri = Uri.tryParse(ref);
    if (uri == null || (uri.scheme != 'https' && uri.scheme != 'http') || uri.pathSegments.isEmpty) return;
    final filename = uri.pathSegments.last;
    if (filename.isEmpty) return;
    try {
      final folder = Directory(p.join(await getDatabasesPath(), 'smartbite_image_cache'));
      await folder.create(recursive: true);
      final file = File(p.join(folder.path, '${uri.host}_$filename'));
      if (await file.exists() && await file.length() > 0) {
        if (mounted && widget.imageUrl?.trim() == ref) {
          setState(() {
            _cachedFile = file;
            _loadedRef = ref;
          });
        }
        return;
      }
      final response = await http.get(uri).timeout(const Duration(seconds: 10));
      if (response.statusCode < 200 || response.statusCode >= 300) return;
      await file.writeAsBytes(response.bodyBytes, flush: true);
      if (mounted && widget.imageUrl?.trim() == ref) {
        setState(() {
          _cachedFile = file;
          _loadedRef = ref;
        });
      }
    } catch (_) {}
  }

  @override
  Widget build(BuildContext context) {
    final ref = widget.imageUrl?.trim() ?? '';
    if (ref.isEmpty) return widget.fallback;
    if (_cachedFile != null && _loadedRef == ref) {
      return Image.file(
        _cachedFile!,
        fit: widget.fit,
        errorBuilder: (_, _, _) => widget.fallback,
      );
    }
    return Image.network(
      ref,
      fit: widget.fit,
      errorBuilder: (_, _, _) => widget.fallback,
      loadingBuilder: (context, child, progress) =>
          progress == null ? child : widget.fallback,
    );
  }
}
