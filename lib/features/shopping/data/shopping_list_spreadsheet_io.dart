import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

import '../../history/data/history_spreadsheet_export.dart';
import 'shopping_list_spreadsheet.dart';

final class PickedSpreadsheet {
  const PickedSpreadsheet({required this.bytes, this.fileName});

  final String? fileName;
  final Uint8List bytes;
}

const _channel = MethodChannel('br.com.rodolpho.marketlist/history_export');

Future<bool> exportShoppingListTemplate(HistorySpreadsheetAction action) async {
  final bytes = await compute((_) => encodeShoppingListTemplate(), null);
  return await _channel.invokeMethod<bool>(action.name, {
        'fileName': shoppingListTemplateFileName,
        'bytes': bytes,
      }) ??
      false;
}

ImportedShoppingList _parsePickedSpreadsheet(PickedSpreadsheet picked) =>
    parseShoppingListSpreadsheet(picked.bytes, fileName: picked.fileName);

Future<ImportedShoppingList?> pickAndParseShoppingListSpreadsheet() async {
  final picked = await pickShoppingListSpreadsheet();
  if (picked == null) return null;
  return compute(_parsePickedSpreadsheet, picked);
}

Future<PickedSpreadsheet?> pickShoppingListSpreadsheet() async {
  final result = await _channel.invokeMapMethod<String, Object?>('pick');
  if (result == null) return null;
  final bytes = result['bytes'];
  if (bytes is! Uint8List) {
    throw const SpreadsheetImportException(
      'Não foi possível ler o arquivo selecionado.',
    );
  }
  final fileName = result['fileName'] as String?;
  return PickedSpreadsheet(fileName: fileName, bytes: bytes);
}
