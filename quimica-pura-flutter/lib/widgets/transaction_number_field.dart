import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../services/accent.dart';

/// Casilla «N.º de transacción» del pago por transferencia (Premium y
/// puntos), 2026-12-30. Kristian quiere el número en el aviso de cada
/// pago para confirmarlo en su banco, así que es obligatorio («*» rojo)
/// y «ENVIAR SOLICITUD» no aparece hasta que esté puesto junto con la
/// captura.
class TransactionNumberField extends StatelessWidget {
  const TransactionNumberField({super.key, required this.controller});

  final TextEditingController controller;

  /// Mínimo de caracteres para darlo por puesto.
  static const int minLength = 4;

  static bool isFilled(TextEditingController c) =>
      c.text.trim().length >= minLength;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text.rich(
          TextSpan(
            text: 'N.º de transacción',
            style: TextStyle(
              fontSize: 16,
              fontWeight: FontWeight.w800,
              color: scheme.onSurface,
            ),
            children: const [
              TextSpan(
                text: ' *',
                style: TextStyle(color: Color(0xFFE53935)),
              ),
            ],
          ),
        ),
        const SizedBox(height: 8),
        TextField(
          key: const Key('transactionNumberField'),
          controller: controller,
          textCapitalization: TextCapitalization.characters,
          inputFormatters: [
            FilteringTextInputFormatter.allow(RegExp(r'[A-Za-z0-9\-]')),
            LengthLimitingTextInputFormatter(40),
          ],
          style: TextStyle(
            fontSize: 18,
            fontWeight: FontWeight.w800,
            letterSpacing: 1,
            color: scheme.onSurface,
          ),
          decoration: InputDecoration(
            hintText: 'Ej. KW8842517',
            hintStyle: TextStyle(
              fontWeight: FontWeight.w600,
              letterSpacing: 0,
              color: scheme.onSurface.withValues(alpha: 0.35),
            ),
            filled: true,
            fillColor: isDark ? AppAccent.darkCard : Colors.white,
            contentPadding:
                const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
            border: OutlineInputBorder(
              borderRadius: BorderRadius.circular(16),
              borderSide: BorderSide(
                color: isDark ? AppAccent.darkBorder : const Color(0xFFE5E5E5),
                width: 2,
              ),
            ),
            enabledBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(16),
              borderSide: BorderSide(
                color: isDark ? AppAccent.darkBorder : const Color(0xFFE5E5E5),
                width: 2,
              ),
            ),
            focusedBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(16),
              borderSide: BorderSide(color: scheme.primary, width: 2),
            ),
          ),
        ),
      ],
    );
  }
}
