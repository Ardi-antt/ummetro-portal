import 'dart:io';

import 'package:flutter_inappwebview/flutter_inappwebview.dart';
import 'package:http/http.dart' as http;
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';

class DownloadService {
  DownloadService._();
  static final DownloadService instance = DownloadService._();

  Future<String> downloadAndShare(DownloadStartRequest request) async {
    final url = request.url;
    final cookies = await CookieManager.instance().getCookies(url: url);
    final cookieHeader = cookies.map((c) => '${c.name}=${c.value}').join('; ');

    final headers = <String, String>{};
    if (cookieHeader.isNotEmpty) {
      headers['Cookie'] = cookieHeader;
    }
    if (request.userAgent != null && request.userAgent!.isNotEmpty) {
      headers['User-Agent'] = request.userAgent!;
    }

    final response = await http.get(url, headers: headers);
    if (response.statusCode < 200 || response.statusCode >= 300) {
      throw HttpException(
        'Gagal mengunduh berkas (HTTP ${response.statusCode}).',
      );
    }

    final rawName = request.suggestedFilename?.trim().isNotEmpty == true
        ? request.suggestedFilename!.trim()
        : _deriveFilename(url, response.headers['content-disposition']);
    final safeName = rawName.replaceAll(RegExp(r'[\\/:*?"<>|]'), '_');

    final dir = await getTemporaryDirectory();
    final targetFile = File('${dir.path}${Platform.pathSeparator}$safeName');
    await targetFile.writeAsBytes(response.bodyBytes, flush: true);

    await SharePlus.instance.share(
      ShareParams(
        files: [XFile(targetFile.path)],
        text: safeName,
      ),
    );
    return safeName;
  }

  String _deriveFilename(Uri url, String? contentDisposition) {
    if (contentDisposition != null) {
      final match = RegExp(
        r'filename\*?=(?:UTF-8' "''" r')?"?([^";]+)"?',
        caseSensitive: false,
      ).firstMatch(contentDisposition);
      if (match != null && match.group(1) != null) {
        return Uri.decodeFull(match.group(1)!).trim();
      }
    }
    if (url.pathSegments.isNotEmpty && url.pathSegments.last.isNotEmpty) {
      return url.pathSegments.last;
    }
    return 'dokumen_ummetro_${DateTime.now().millisecondsSinceEpoch}';
  }
}
