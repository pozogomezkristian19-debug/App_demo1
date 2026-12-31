// Contacto de soporte de Quemia (1.0.6, Kristian 2026-12-18:
// «ponle soporte.quemia@gmail.com como forma de soporte»). Es el
// ÚNICO contacto que muestra la app: ningún teléfono personal.

import 'package:url_launcher/url_launcher.dart';

/// Correo de soporte que se enseña en Acerca de, en la pantalla de
/// cuenta suspendida y en el aviso de pagos en pausa.
const String kSupportEmail = 'soporte.quemia@gmail.com';

/// Abre la app de correo con el destinatario y el asunto puestos.
/// Devuelve false si el teléfono no tiene app de correo (por eso
/// el correo también se enseña escrito, para copiarlo).
Future<bool> openSupportEmail({String subject = 'Soporte Quemia'}) async {
  final uri = Uri(
    scheme: 'mailto',
    path: kSupportEmail,
    query: 'subject=${Uri.encodeComponent(subject)}',
  );
  try {
    return await launchUrl(uri, mode: LaunchMode.externalApplication);
  } catch (_) {
    return false;
  }
}
