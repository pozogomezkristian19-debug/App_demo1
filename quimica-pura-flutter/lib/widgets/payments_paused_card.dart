// Aviso de «Pagos en pausa» (1.0.6, Kristian 2026-12-18: «desactiva
// el pago porque no tenemos tarjeta»). Lo enseñan el paywall de
// Premium y Comprar puntos mientras RemoteTuning.paymentsEnabled sea
// false (el servidor lo puede volver a encender sin compilar).
// Nucle pensativo, texto corto y el correo de soporte para copiar o
// escribir. Sin botones que lleven a un pago que no existe.

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../services/accent.dart';
import '../services/localization.dart';
import '../services/support_contact.dart';
import 'lucide_icons.dart';

class PaymentsPausedCard extends StatelessWidget {
  const PaymentsPausedCard({
    super.key,
    required this.message,
    this.nucleSize = 96,
  });

  /// Texto del aviso (Premium o puntos).
  final String message;

  /// Alto de Nucle (más chico en pantallas fijas sin scroll).
  final double nucleSize;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final cardColor = isDark ? AppAccent.darkCard : Colors.white;
    final borderColor =
        isDark ? AppAccent.darkBorder : const Color(0xFFE5E5E5);
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.fromLTRB(16, 14, 16, 14),
      decoration: BoxDecoration(
        color: cardColor,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: borderColor, width: 2),
      ),
      child: Column(
        children: [
          Image.asset(
            'assets/nucle/piensa.png',
            height: nucleSize,
            fit: BoxFit.contain,
          ),
          const SizedBox(height: 8),
          Text(
            tr('paymentsPausedTitle'),
            textAlign: TextAlign.center,
            style: TextStyle(
              fontSize: 20,
              fontWeight: FontWeight.w800,
              color: scheme.onSurface,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            message,
            textAlign: TextAlign.center,
            style: TextStyle(
              fontSize: 15,
              height: 1.35,
              color: scheme.onSurface.withValues(alpha: 0.8),
            ),
          ),
          const SizedBox(height: 12),
          Text(
            tr('paymentsPausedContact'),
            textAlign: TextAlign.center,
            style: TextStyle(
              fontSize: 13,
              fontWeight: FontWeight.w700,
              color: scheme.onSurface.withValues(alpha: 0.7),
            ),
          ),
          const SizedBox(height: 6),
          SupportEmailRow(subject: 'Pagos Quemia'),
        ],
      ),
    );
  }
}

/// Fila con el correo de soporte: tocar el correo abre la app de
/// correo; el botón de la derecha lo copia (por si no hay app).
class SupportEmailRow extends StatelessWidget {
  const SupportEmailRow({super.key, this.subject = 'Soporte Quemia'});

  final String subject;

  @override
  Widget build(BuildContext context) {
    final teal = AppAccent.primary;
    return Container(
      padding: const EdgeInsets.fromLTRB(12, 4, 4, 4),
      decoration: BoxDecoration(
        color: teal.withValues(alpha: 0.10),
        borderRadius: BorderRadius.circular(14),
      ),
      child: Row(
        children: [
          LucideIcon(LucideIcons.mail, size: 20, color: teal),
          const SizedBox(width: 8),
          Expanded(
            child: InkWell(
              onTap: () => openSupportEmail(subject: subject),
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: 8),
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  alignment: Alignment.centerLeft,
                  child: Text(
                    kSupportEmail,
                    style: TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.w800,
                      color: AppAccent.primaryDark,
                    ),
                  ),
                ),
              ),
            ),
          ),
          IconButton(
            tooltip: tr('copyEmail'),
            onPressed: () async {
              await Clipboard.setData(
                  const ClipboardData(text: kSupportEmail));
              if (!context.mounted) return;
              ScaffoldMessenger.of(context).showSnackBar(
                SnackBar(content: Text(tr('emailCopied'))),
              );
            },
            icon: LucideIcon(LucideIcons.copy, size: 20, color: teal),
          ),
        ],
      ),
    );
  }
}
