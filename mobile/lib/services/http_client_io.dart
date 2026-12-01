import 'dart:io';
import 'package:http/http.dart' as http;
import 'package:http/io_client.dart';

/// Android / iOS / desktop client.
http.Client createHttpClient(String host) {
  final hc = HttpClient()
    ..connectionTimeout = const Duration(seconds: 6)
    // DEV ONLY: accept the self-signed certificate of OUR local server.
    // In production install the school CA on the phones and remove this line.
    ..badCertificateCallback = (cert, h, port) => h == host;
  return IOClient(hc);
}
