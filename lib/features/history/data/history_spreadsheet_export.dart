import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

import '../../shopping/domain/models/shopping_snapshot.dart';
import 'history_spreadsheet.dart';

enum HistorySpreadsheetAction { save, share }

const _channel = MethodChannel('br.com.rodolpho.marketlist/history_export');

Future<bool> exportHistorySpreadsheet(
  ShoppingSnapshot detail,
  HistorySpreadsheetAction action,
) async {
  final bytes = await compute(encodeHistorySpreadsheet, detail);
  final local = detail.list.finalizedAt!.toLocal();
  final day = local.day.toString().padLeft(2, '0');
  final month = local.month.toString().padLeft(2, '0');
  final year = local.year.toString().padLeft(4, '0');
  return await _channel.invokeMethod<bool>(action.name, {
        'fileName': 'MarketList-$day-$month-$year.xlsx',
        'bytes': bytes,
      }) ??
      false;
}
