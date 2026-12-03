import 'package:web/web.dart' as web;

Future<void Function()?> openXBrowser(Uri url) async {
  final popup = web.window.open('about:blank', '_blank');
  if (popup == null) return null;
  popup.opener = null;
  popup.location.href = url.toString();
  return () {
    if (!popup.closed) popup.close();
  };
}
