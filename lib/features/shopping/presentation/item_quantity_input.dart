final _quantityPattern = RegExp(r'^\d+$');

int? parsePlannedQuantity(String input) {
  final value = input.trim();
  if (value.isEmpty) return null;
  final quantity = _quantityPattern.hasMatch(value)
      ? int.tryParse(value)
      : null;
  if (quantity == null || quantity <= 0) {
    throw const FormatException(
      'Informe uma quantidade inteira maior que zero ou deixe em branco.',
    );
  }
  return quantity;
}
