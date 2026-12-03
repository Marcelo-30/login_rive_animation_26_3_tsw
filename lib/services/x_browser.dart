import 'package:url_launcher/url_launcher.dart';

Future<void Function()?> openXBrowser(Uri url) async {
  final opened = await launchUrl(url, mode: LaunchMode.externalApplication);
  return opened ? () {} : null;
}
