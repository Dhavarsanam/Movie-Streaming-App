import 'dart:io';

/// Video files kept on the device for offline viewing.
class OfflineStore {
  OfflineStore(this.directory);

  final String directory;
  int _jobs = 0;

  File _file(String id) => File('$directory/$id.mp4');

  /// The saved video, or null when this title has not been fully downloaded.
  String? path(String id) {
    final file = _file(id);
    return file.existsSync() ? file.path : null;
  }

  /// Streams [url] to disk. Writes to a temporary file first, so a broken or
  /// cancelled download never looks complete. Returns false when cancelled.
  Future<bool> download(
    String id,
    Uri url, {
    required void Function(double progress) onProgress,
    required bool Function() cancelled,
  }) async {
    await Directory(directory).create(recursive: true);
    final part = File('$directory/$id.${_jobs++}.part');
    final client = HttpClient()..connectionTimeout = const Duration(seconds: 15);
    try {
      final response = await (await client.getUrl(url)).close();
      if (response.statusCode != HttpStatus.ok) {
        throw HttpException('HTTP ${response.statusCode}', uri: url);
      }
      final total = response.contentLength;
      var received = 0;
      final sink = part.openWrite();
      try {
        await for (final chunk in response.timeout(const Duration(seconds: 30))) {
          if (cancelled()) return false;
          sink.add(chunk);
          received += chunk.length;
          if (total > 0) onProgress(received / total);
        }
      } finally {
        await sink.close();
      }
      if (cancelled()) return false;
      if (total > 0 && received < total) throw HttpException('Incomplete download', uri: url);
      await part.rename(_file(id).path);
      return true;
    } finally {
      client.close(force: true);
      if (part.existsSync()) await part.delete();
    }
  }

  Future<void> delete(String id) async {
    final file = _file(id);
    if (file.existsSync()) await file.delete();
  }
}
