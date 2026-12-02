class AppConfig {
  // Chrome / web: server Laravel di komputer yang sama.
  // Nanti kalau pindah ke emulator Android, ganti jadi http://10.0.2.2:8000/api
  static const String baseUrl = 'http://127.0.0.1:8000/api';
  static const Duration timeout = Duration(seconds: 20);
}