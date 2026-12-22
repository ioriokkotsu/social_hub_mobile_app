import 'dart:convert';
import 'package:http/http.dart' as http;

import '../config/app_config.dart';
import '../models/article_model.dart';

class NewsService {
  String get apiKey => AppConfig.newsApiKey;

  Future<List<Article>> fetchNews() async {
    if (apiKey.trim().isEmpty) {
      throw Exception(
        'NEWS_API_KEY is not configured. Pass --dart-define-from-file=.env when running or building the app.',
      );
    }

    final url = Uri.https(
      'newsapi.org',
      '/v2/everything',
      <String, String>{
        'q': 'charity OR donation OR volunteering OR ngo OR fundraising',
        'language': 'en',
        'sortBy': 'publishedAt',
        'pageSize': '20',
        'apiKey': apiKey,
      },
    );

    final response = await http.get(url).timeout(const Duration(seconds: 15));

    if (response.statusCode != 200) {
      String detail = response.reasonPhrase ?? 'Unknown error';
      try {
        final decoded = jsonDecode(response.body);
        if (decoded is Map<String, dynamic> && decoded['message'] != null) {
          detail = decoded['message'].toString();
        }
      } catch (_) {
        if (response.body.trim().isNotEmpty) {
          detail = response.body.trim();
        }
      }
      throw Exception('Failed to load news (${response.statusCode}): $detail');
    }

    final decoded = jsonDecode(response.body);
    if (decoded is! Map<String, dynamic>) {
      throw Exception('Unexpected news response format.');
    }

    final rawArticles = decoded['articles'];
    if (rawArticles is! List) {
      return [];
    }

    return rawArticles
        .whereType<Map<String, dynamic>>()
        .where((json) {
          final title = (json['title'] as String?)?.trim() ?? '';
          final description = (json['description'] as String?)?.trim() ?? '';
          return title.isNotEmpty &&
              title != '[Removed]' &&
              description != '[Removed]';
        })
        .map(Article.fromJson)
        .toList();
  }
}
