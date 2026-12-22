class AppConfig {
  static const String newsApiKey = String.fromEnvironment('NEWS_API_KEY');
  static const String cloudinaryCloudName =
      String.fromEnvironment('CLOUDINARY_CLOUD_NAME');
  static const String cloudinaryUploadPreset =
      String.fromEnvironment('CLOUDINARY_UPLOAD_PRESET');
  static const int maxUploadBytes = 5 * 1024 * 1024;
}
