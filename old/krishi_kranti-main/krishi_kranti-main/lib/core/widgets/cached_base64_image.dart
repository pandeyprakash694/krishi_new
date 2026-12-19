import 'dart:typed_data';
import 'package:flutter/material.dart';
import 'package:krishi_kranti/core/services/image_cache_service.dart';

/// Decodes and caches base64 images so they are never decoded more than once
/// per unique image. Prevents CPU spikes on list scrolls and rebuilds.
/// Uses [ImageCacheService] for LRU memory + disk persistence.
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
    // Synchronous in-memory check first for instant display
    _bytes = ImageCacheService.instance.getSync(widget.base64String);
    if (mounted) setState(() {});
  }

  /// Call this to clear all cached images (e.g. on logout)
  static void clearCache() => ImageCacheService.instance.clearAll();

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

/// [ImageProvider] backed by [ImageCacheService] — use with [DecorationImage],
/// [CircleAvatar.backgroundImage], etc.
class CachedBase64ImageProvider extends MemoryImage {
  CachedBase64ImageProvider(String base64String)
    : super(ImageCacheService.instance.getSync(base64String));
}
