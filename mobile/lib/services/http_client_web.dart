import 'package:http/http.dart' as http;

/// Browser client (the browser itself decides which certificates it trusts).
http.Client createHttpClient(String host) => http.Client();
