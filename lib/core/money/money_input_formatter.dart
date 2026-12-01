import 'package:flutter/services.dart';

/// Converte um único ponto decimal digitado em teclados numéricos para vírgula,
/// preservando formatos com múltiplos pontos ou vírgula já existente para que
/// a validação continue orientando o usuário.
final class DecimalDotToCommaFormatter extends TextInputFormatter {
  const DecimalDotToCommaFormatter();

  @override
  TextEditingValue formatEditUpdate(
    TextEditingValue oldValue,
    TextEditingValue newValue,
  ) {
    final text = newValue.text;
    if (!text.contains('.')) return newValue;
    if (text.contains(',') || text.indexOf('.') != text.lastIndexOf('.')) {
      return newValue;
    }
    return newValue.copyWith(text: text.replaceFirst('.', ','));
  }
}
