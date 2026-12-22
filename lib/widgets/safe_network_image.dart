import 'package:flutter/material.dart';
import 'package:social_hub/utils/firestore_helpers.dart';

class SafeNetworkImage extends StatelessWidget {
  final String? imageUrl;
  final double? width;
  final double? height;
  final BoxFit fit;
  final BorderRadius? borderRadius;
  final IconData fallbackIcon;
  final Color? backgroundColor;
  final Color? iconColor;

  const SafeNetworkImage({
    super.key,
    required this.imageUrl,
    this.width,
    this.height,
    this.fit = BoxFit.cover,
    this.borderRadius,
    this.fallbackIcon = Icons.image_outlined,
    this.backgroundColor,
    this.iconColor,
  });

  Widget _buildFallback(BuildContext context) {
    final bg = backgroundColor ?? Colors.grey.shade200;
    final ic = iconColor ?? Colors.grey.shade500;
    double iconSize = 28;
    if (width != null && width!.isFinite && height != null && height!.isFinite) {
      final minDim = width! < height! ? width! : height!;
      iconSize = (minDim * 0.4).clamp(16.0, 48.0);
    }

    return Container(
      width: width,
      height: height,
      color: bg,
      alignment: Alignment.center,
      child: Icon(fallbackIcon, color: ic, size: iconSize),
    );
  }

  @override
  Widget build(BuildContext context) {
    final Widget content;
    if (!isValidHttpUrl(imageUrl)) {
      content = _buildFallback(context);
    } else {
      content = Image.network(
        imageUrl!.trim(),
        width: width,
        height: height,
        fit: fit,
        loadingBuilder: (context, child, progress) {
          if (progress == null) {
            return child;
          }
          return Container(
            width: width,
            height: height,
            color: backgroundColor ?? Colors.grey.shade200,
          );
        },
        errorBuilder: (context, error, stackTrace) => _buildFallback(context),
      );
    }

    if (borderRadius != null) {
      return ClipRRect(borderRadius: borderRadius!, child: content);
    }
    return content;
  }
}

class SafeAvatar extends StatelessWidget {
  final String? imageUrl;
  final double radius;
  final String? fallbackText;
  final Color? backgroundColor;
  final Color? textColor;

  const SafeAvatar({
    super.key,
    required this.imageUrl,
    this.radius = 20,
    this.fallbackText,
    this.backgroundColor,
    this.textColor,
  });

  String _resolveLabel() {
    final trimmed = fallbackText?.trim() ?? '';
    if (trimmed.isEmpty) {
      return '?';
    }
    if (trimmed.length <= 2 && !trimmed.contains(RegExp(r'\s'))) {
      return trimmed.toUpperCase();
    }
    return initialsFromName(trimmed);
  }

  @override
  Widget build(BuildContext context) {
    final bg = backgroundColor ?? Colors.grey.shade300;
    final fg = textColor ?? Colors.grey.shade800;
    final diameter = radius * 2;
    final label = _resolveLabel();

    final fallback = Center(
      child: Text(
        label,
        maxLines: 1,
        overflow: TextOverflow.clip,
        style: TextStyle(
          color: fg,
          fontWeight: FontWeight.w600,
          fontSize: (radius * 0.72).clamp(10.0, 32.0),
        ),
      ),
    );

    if (!isValidHttpUrl(imageUrl)) {
      return CircleAvatar(
        radius: radius,
        backgroundColor: bg,
        child: fallback,
      );
    }

    return ClipOval(
      child: SizedBox(
        width: diameter,
        height: diameter,
        child: ColoredBox(
          color: bg,
          child: Image.network(
            imageUrl!.trim(),
            width: diameter,
            height: diameter,
            fit: BoxFit.cover,
            loadingBuilder: (context, child, progress) {
              if (progress == null) {
                return child;
              }
              return fallback;
            },
            errorBuilder: (context, error, stackTrace) => fallback,
          ),
        ),
      ),
    );
  }
}
