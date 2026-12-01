const maxMoneyCents = 9223372036854775807;
const _minInt64 = -9223372036854775808;
final _moneyPattern = RegExp(r'^\d+(?:,\d{1,2})?$');

int? parseMoneyCents(String input) {
  final text = input.trim();
  if (text.isEmpty) return null;
  if (!_moneyPattern.hasMatch(text)) {
    throw const FormatException('Use um valor como 250,00, sem pontos.');
  }
  final parts = text.split(',');
  final fraction = parts.length == 1 ? '00' : parts[1].padRight(2, '0');
  final cents = int.tryParse('${parts[0]}$fraction');
  if (cents == null || cents < 0) {
    throw const FormatException('O valor é grande demais para ser armazenado.');
  }
  return cents;
}

String formatMoneyCents(int cents) {
  // abs() de int64 mínimo pode continuar negativo; tratar esse único extremo evita BigInt.
  if (cents == _minInt64) return '-R\$ 92233720368547758,08';
  final negative = cents < 0;
  final amount = negative ? -cents : cents;
  final whole = amount ~/ 100;
  final fraction = (amount % 100).toString().padLeft(2, '0');
  return '${negative ? '-' : ''}R\$ $whole,$fraction';
}

void validateMoneyCents(int cents) {
  if (cents < 0 || cents > maxMoneyCents) {
    throw RangeError(
      'Valores monetários devem ser centavos não negativos representáveis em 64 bits.',
    );
  }
}

int checkedMoneySum(Iterable<int> values) {
  var total = 0;
  for (final value in values) {
    validateMoneyCents(value);
    if (value > maxMoneyCents - total) {
      throw RangeError(
        'O resultado é grande demais para ser armazenado em centavos.',
      );
    }
    total += value;
  }
  return total;
}

int checkedMoneyProduct(int quantity, int unitPriceCents) {
  if (quantity <= 0) {
    throw ArgumentError.value(
      quantity,
      'quantity',
      'A quantidade deve ser maior que zero.',
    );
  }
  validateMoneyCents(unitPriceCents);
  if (unitPriceCents == 0) return 0;
  if (quantity > maxMoneyCents ~/ unitPriceCents) {
    throw RangeError(
      'O resultado é grande demais para ser armazenado em centavos.',
    );
  }
  return quantity * unitPriceCents;
}
