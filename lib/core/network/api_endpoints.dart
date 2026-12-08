/// Centralised API endpoint constants.
abstract final class ApiEndpoints {
  static const String baseUrl = 'https://api.example.com/v1';

  static const String feedItems = '/items';
  static String feedItemById(String id) => '/items/$id';
}
