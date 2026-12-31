import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../services/accent.dart';
import 'lucide_icons.dart';

/// Tarjeta de pago por transferencia (Premium y puntos), 2026-12-30.
/// Kristian: «los números, la tarjeta y el monto, márcalos bien que se
/// note; por arribita se nota demasiado texto». Por eso: el monto y la
/// tarjeta van GRANDES, solos en su línea, y casi nada de texto aparte.
/// Copiar no saca cartelito: el icono se pone verde con ✓ un momento.
class TransferPayCard extends StatelessWidget {
  const TransferPayCard({
    super.key,
    required this.amountLabel,
    required this.amountCopy,
    required this.card,
    this.details = '',
  });

  /// Monto ya formateado, p. ej. «1,800 CUP».
  final String amountLabel;

  /// Lo que se copia al tocar copiar en el monto (solo dígitos).
  final String amountCopy;

  /// Número de tarjeta destino tal como viene del servidor.
  final String card;

  /// Línea secundaria del servidor (titular / concepto). Opcional.
  final String details;

  /// Agrupa la tarjeta de 4 en 4 si son solo dígitos.
  static String groupCard(String raw) {
    final digits = raw.replaceAll(' ', '');
    if (!RegExp(r'^\d{8,19}$').hasMatch(digits)) return raw;
    final out = StringBuffer();
    for (var i = 0; i < digits.length; i++) {
      if (i > 0 && i % 4 == 0) out.write(' ');
      out.write(digits[i]);
    }
    return out.toString();
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final muted = scheme.onSurface.withValues(alpha: 0.6);
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.fromLTRB(16, 14, 8, 14),
      decoration: BoxDecoration(
        color: isDark ? AppAccent.darkCard : Colors.white,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(
          color: isDark ? AppAccent.darkBorder : const Color(0xFFE5E5E5),
          width: 2,
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('Transfiere',
              style: TextStyle(
                  fontSize: 14, fontWeight: FontWeight.w700, color: muted)),
          _BigCopyRow(
            value: amountLabel,
            copyValue: amountCopy,
            fontSize: 34,
          ),
          const SizedBox(height: 10),
          Text('a esta tarjeta',
              style: TextStyle(
                  fontSize: 14, fontWeight: FontWeight.w700, color: muted)),
          _BigCopyRow(
            value: groupCard(card),
            copyValue: card.replaceAll(' ', ''),
            fontSize: 25,
            letterSpacing: 0.5,
          ),
          if (details.isNotEmpty) ...[
            const SizedBox(height: 6),
            Text(details, style: TextStyle(fontSize: 13, color: muted)),
          ],
        ],
      ),
    );
  }
}

class _BigCopyRow extends StatefulWidget {
  const _BigCopyRow({
    required this.value,
    required this.copyValue,
    required this.fontSize,
    this.letterSpacing = 0,
  });

  final String value;
  final String copyValue;
  final double fontSize;
  final double letterSpacing;

  @override
  State<_BigCopyRow> createState() => _BigCopyRowState();
}

class _BigCopyRowState extends State<_BigCopyRow> {
  bool _done = false;
  Timer? _t;

  @override
  void dispose() {
    _t?.cancel();
    super.dispose();
  }

  Future<void> _copy() async {
    await Clipboard.setData(ClipboardData(text: widget.copyValue));
    if (!mounted) return;
    setState(() => _done = true);
    _t?.cancel();
    _t = Timer(const Duration(milliseconds: 700), () {
      if (mounted) setState(() => _done = false);
    });
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Row(
      children: [
        Expanded(
          child: FittedBox(
            fit: BoxFit.scaleDown,
            alignment: Alignment.centerLeft,
            child: Text(
              widget.value,
              maxLines: 1,
              style: TextStyle(
                fontSize: widget.fontSize,
                fontWeight: FontWeight.w900,
                letterSpacing: widget.letterSpacing,
                color: scheme.onSurface,
                height: 1.15,
              ),
            ),
          ),
        ),
        IconButton(
          onPressed: _copy,
          tooltip: 'Copiar',
          icon: AnimatedSwitcher(
            duration: const Duration(milliseconds: 150),
            child: _done
                ? const Icon(Icons.check_circle,
                    key: ValueKey('ok'), color: Color(0xFF22C55E), size: 26)
                : LucideIcon(LucideIcons.copy,
                    key: const ValueKey('copy'), size: 22),
          ),
        ),
      ],
    );
  }
}
