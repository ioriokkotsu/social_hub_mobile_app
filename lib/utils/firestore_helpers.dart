import 'package:cloud_firestore/cloud_firestore.dart';

double asDouble(dynamic value, [double fallback = 0.0]) {
  if (value is num) {
    return value.isFinite ? value.toDouble() : fallback;
  }
  if (value is String) {
    final parsed = double.tryParse(value.trim());
    if (parsed != null && parsed.isFinite) {
      return parsed;
    }
  }
  return fallback;
}

int asInt(dynamic value, [int fallback = 0]) {
  if (value is int) {
    return value;
  }
  if (value is num) {
    return value.isFinite ? value.toInt() : fallback;
  }
  if (value is String) {
    final trimmed = value.trim();
    final intParsed = int.tryParse(trimmed);
    if (intParsed != null) {
      return intParsed;
    }
    final doubleParsed = double.tryParse(trimmed);
    if (doubleParsed != null && doubleParsed.isFinite) {
      return doubleParsed.toInt();
    }
  }
  return fallback;
}

DateTime? asDateTime(dynamic value) {
  if (value is Timestamp) {
    return value.toDate();
  }
  if (value is DateTime) {
    return value;
  }
  if (value is String) {
    final trimmed = value.trim();
    if (trimmed.isEmpty) {
      return null;
    }
    return DateTime.tryParse(trimmed);
  }
  return null;
}

double safeProgress(num raised, num target) {
  if (!raised.isFinite || !target.isFinite || target <= 0) {
    return 0.0;
  }
  return (raised / target).clamp(0.0, 1.0).toDouble();
}

String eventImageUrl(Map<String, dynamic>? data) {
  if (data == null) {
    return '';
  }
  final eventUrl = data['eventImageURL'];
  if (eventUrl is String && eventUrl.trim().isNotEmpty) {
    return eventUrl.trim();
  }
  final profileUrl = data['profileURL'];
  if (profileUrl is String && profileUrl.trim().isNotEmpty) {
    return profileUrl.trim();
  }
  return '';
}

String ngoDisplayName(Map<String, dynamic>? data, [String fallback = 'NGO']) {
  if (data == null) {
    return fallback;
  }
  final ngoName = data['ngoName'];
  if (ngoName is String && ngoName.trim().isNotEmpty) {
    return ngoName.trim();
  }
  final organizationName = data['organizationName'];
  if (organizationName is String && organizationName.trim().isNotEmpty) {
    return organizationName.trim();
  }
  return fallback;
}

String ngoDisplayEmail(
  Map<String, dynamic>? data, [
  String fallback = 'No email available',
]) {
  if (data == null) {
    return fallback;
  }
  final ngoEmail = data['ngoEmail'];
  if (ngoEmail is String && ngoEmail.trim().isNotEmpty) {
    return ngoEmail.trim();
  }
  final email = data['email'];
  if (email is String && email.trim().isNotEmpty) {
    return email.trim();
  }
  return fallback;
}

String initialsFromName(String name) {
  final parts = name
      .trim()
      .split(RegExp(r'\s+'))
      .where((part) => part.isNotEmpty)
      .toList();
  if (parts.isEmpty) {
    return '?';
  }
  final buffer = StringBuffer();
  for (final part in parts.take(2)) {
    buffer.write(String.fromCharCode(part.runes.first).toUpperCase());
  }
  return buffer.toString();
}

bool isValidHttpUrl(String? url) {
  if (url == null) {
    return false;
  }
  final trimmed = url.trim();
  if (trimmed.isEmpty) {
    return false;
  }
  final uri = Uri.tryParse(trimmed);
  if (uri == null || !uri.hasScheme || uri.host.isEmpty) {
    return false;
  }
  final scheme = uri.scheme.toLowerCase();
  return scheme == 'http' || scheme == 'https';
}
