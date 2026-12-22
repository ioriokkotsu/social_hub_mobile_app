import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:shimmer/shimmer.dart';

class FirestoreFutureBuilder<T> extends StatelessWidget {
  final Future<T> future;
  final Widget Function(T data) builder;

  final Widget? loading;
  final Widget Function(Object error)? errorBuilder;
  final Widget? empty;

  final double? width;
  final double? height;
  final double? radius;

  const FirestoreFutureBuilder({
    super.key,
    required this.future,
    required this.builder,
    this.width,
    this.height,
    this.loading,
    this.errorBuilder,
    this.empty,
    this.radius,
  });

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<T>(
      future: future,
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting) {
          return loading ?? _defaultShimmer();
        }

        if (snapshot.hasError) {
          return errorBuilder != null
              ? errorBuilder!(snapshot.error!)
              : Center(child: Text("Error: ${snapshot.error}"));
        }

        if (!snapshot.hasData) {
          return empty ?? const Center(child: Text("No data"));
        }

        final data = snapshot.data as T;

        if (data is List && data.isEmpty) {
          return empty ?? const Center(child: Text("No data"));
        }

        if (data is DocumentSnapshot && !data.exists) {
          return empty ?? const Center(child: Text("No data"));
        }

        return builder(data);
      },
    );
  }

  Widget _defaultShimmer() {
    return Shimmer.fromColors(
      baseColor: Colors.grey.shade300,
      highlightColor: Colors.grey.shade100,
      child: IntrinsicWidth(
        child: IntrinsicHeight(
          child: Container(
            constraints: BoxConstraints(
              minWidth: width ?? 50,
              minHeight: height ?? 20,
            ),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(radius ?? 10),
              color: Colors.grey[300],
            ),
          ),
        ),
      ),
    );
  }
}
