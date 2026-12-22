import 'package:flutter_test/flutter_test.dart';
import 'package:social_hub/models/article_model.dart';

void main() {
  group('Article.fromJson', () {
    test('parses complete JSON map correctly', () {
      final article = Article.fromJson({
        'title': 'Community Cleanup Drive',
        'description': 'Volunteers gathered to clean the local river.',
        'urlToImage': 'https://example.com/cleanup.jpg',
        'url': 'https://example.com/articles/cleanup',
        'publishedAt': '2026-12-18T08:00:00Z',
      });

      expect(article.title, 'Community Cleanup Drive');
      expect(
        article.description,
        'Volunteers gathered to clean the local river.',
      );
      expect(article.imageUrl, 'https://example.com/cleanup.jpg');
      expect(article.url, 'https://example.com/articles/cleanup');
      expect(article.publishedAt, '2026-12-18T08:00:00Z');
    });

    test('defaults missing fields to empty strings for partial JSON map', () {
      final article = Article.fromJson({
        'title': 'Food Bank Update',
        'url': 'https://example.com/food-bank',
      });

      expect(article.title, 'Food Bank Update');
      expect(article.description, '');
      expect(article.imageUrl, '');
      expect(article.url, 'https://example.com/food-bank');
      expect(article.publishedAt, '');
    });

    test('defaults all fields to empty strings for empty JSON map', () {
      final article = Article.fromJson({});

      expect(article.title, '');
      expect(article.description, '');
      expect(article.imageUrl, '');
      expect(article.url, '');
      expect(article.publishedAt, '');
    });

    test('defaults null-valued fields to empty strings', () {
      final article = Article.fromJson({
        'title': null,
        'description': null,
        'urlToImage': null,
        'url': null,
        'publishedAt': null,
      });

      expect(article.title, '');
      expect(article.description, '');
      expect(article.imageUrl, '');
      expect(article.url, '');
      expect(article.publishedAt, '');
    });
  });
}
