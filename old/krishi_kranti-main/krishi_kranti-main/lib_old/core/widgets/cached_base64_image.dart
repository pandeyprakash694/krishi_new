import 'dart:convert';
import 'dart:typed_data';
import 'package:flutter/material.dart';

/// Decodes and caches base64 images so they are never decoded more than once
/// per unique image. Prevents CPU spikes on list scrolls and rebuilds.
class CachedBase64Image extends StatefulWidget {
  final String base64String;
  final double? height;
  final double? width;
  final BoxFit fit;
  final BorderRadius? borderRadius;
  final VoidCallback? onTap;

  const CachedBase64Image({
    super.key,
    required this.base64String,
    this.height,
    this.width,
    this.fit = BoxFit.cover,
    this.borderRadius,
    this.onTap,
  });

  @override
  State<CachedBase64Image> createState() => _CachedBase64ImageState();
}

class _CachedBase64ImageState extends State<CachedBase64Image> {
  // Static cache shared across all instances — survives widget rebuilds
  static final Map<String, Uint8List> _cache = {};

  Uint8List? _bytes;

  @override
  void initState() {
    super.initState();
    _loadImage();
  }

  @override
  void didUpdateWidget(CachedBase64Image oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.base64String != widget.base64String) {
      _loadImage();
    }
  }

  void _loadImage() {
    // Use cache key = first 32 chars (unique enough, avoids huge map keys)
    final key = widget.base64String.length > 32
        ? widget.base64String.substring(0, 32)
        : widget.base64String;

    if (_cache.containsKey(key)) {
      _bytes = _cache[key];
      return;
    }

    // Decode once and cache
    final decoded = base64Decode(widget.base64String);
    _cache[key] = decoded;
    if (mounted) setState(() => _bytes = decoded);
  }

  /// Call this to clear the cache if needed (e.g. on logout)
  static void clearCache() => _cache.clear();

  @override
  Widget build(BuildContext context) {
    if (_bytes == null) {
      return SizedBox(
        height: widget.height ?? 80,
        width: widget.width,
        child: const Center(
          child: SizedBox(
            width: 20,
            height: 20,
            child: CircularProgressIndicator(strokeWidth: 2),
          ),
        ),
      );
    }

    Widget image = Image.memory(
      _bytes!,
      height: widget.height,
      width: widget.width,
      fit: widget.fit,
      // Caches the decoded image in Flutter's image cache too
      cacheWidth: widget.width?.toInt(),
    );

    if (widget.borderRadius != null) {
      image = ClipRRect(borderRadius: widget.borderRadius!, child: image);
    }

    if (widget.onTap != null) {
      return GestureDetector(onTap: widget.onTap, child: image);
    }

    return image;
  }
}
