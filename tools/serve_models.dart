import 'dart:async';
import 'dart:io';

/// Minimal static file server for VLM GGUF sideloading during dev.
///
/// Usage:
///   dart run tools/serve_models.dart [directory] [port]
Future<void> main(List<String> args) async {
  final directory = Directory(
    args.isNotEmpty
        ? args.first
        : '${Directory.current.path}${Platform.pathSeparator}vlm_serve',
  );
  final port = args.length > 1 ? int.parse(args[1]) : 8080;

  if (!await directory.exists()) {
    stderr.writeln('Directory not found: ${directory.path}');
    exitCode = 1;
    return;
  }

  final server = await HttpServer.bind(InternetAddress.anyIPv4, port);
  stdout.writeln('Serving ${directory.absolute.path}');
  stdout.writeln('Local URL: http://127.0.0.1:$port/');
  stdout.writeln('Press Ctrl+C to stop.');

  await for (final request in server) {
    unawaited(_handleRequest(request, directory));
  }
}

Future<void> _handleRequest(HttpRequest request, Directory root) async {
  try {
    var segment = Uri.decodeComponent(request.uri.path);
    if (segment.startsWith('/')) {
      segment = segment.substring(1);
    }

    if (segment.isEmpty) {
      await _writeResponse(
        request,
        status: HttpStatus.ok,
        body: 'Food Tracker VLM dev server\n',
      );
      return;
    }

    final file = File('${root.path}${Platform.pathSeparator}$segment');
    if (!await file.exists()) {
      await _writeResponse(
        request,
        status: HttpStatus.notFound,
        body: 'Not found: $segment\n',
      );
      return;
    }

    final bytes = await file.readAsBytes();
    request.response.headers.set('content-length', bytes.length);
    request.response.headers.contentType = ContentType.binary;
    request.response.statusCode = HttpStatus.ok;
    request.response.add(bytes);
    await request.response.close();
  } catch (error) {
    try {
      await _writeResponse(
        request,
        status: HttpStatus.internalServerError,
        body: 'Server error: $error\n',
      );
    } catch (_) {}
  }
}

Future<void> _writeResponse(
  HttpRequest request, {
  required int status,
  required String body,
}) async {
  request.response.statusCode = status;
  request.response.write(body);
  await request.response.close();
}
