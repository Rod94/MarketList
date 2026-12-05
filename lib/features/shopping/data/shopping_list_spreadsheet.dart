import 'dart:typed_data';

import 'package:excel/excel.dart';

import '../../../core/money/money.dart';
import '../presentation/item_quantity_input.dart';
import '../presentation/list_budget_input.dart';

final class ImportedShoppingItem {
  const ImportedShoppingItem({
    required this.name,
    this.plannedQuantity,
  });

  final String name;
  final int? plannedQuantity;
}

final class ImportedShoppingList {
  const ImportedShoppingList({
    required this.items,
    this.suggestedName,
    this.suggestedBudgetCents,
    this.ignoredQuantities = 0,
  });

  final String? suggestedName;
  final int? suggestedBudgetCents;
  final List<ImportedShoppingItem> items;
  final int ignoredQuantities;
}

final class SpreadsheetImportException implements Exception {
  const SpreadsheetImportException(this.message);

  final String message;

  @override
  String toString() => message;
}

const shoppingListTemplateFileName = 'MarketList-modelo.xlsx';

Uint8List encodeShoppingListTemplate() {
  final workbook = Excel.createExcel();
  workbook.rename('Sheet1', 'Resumo');
  workbook.setDefaultSheet('Resumo');

  final summary = workbook['Resumo'];
  summary.setColumnWidth(0, 24);
  summary.setColumnWidth(1, 36);
  _appendBoldHeader(summary, const ['Resumo', 'Valor']);
  summary.appendRow([TextCellValue('Lista'), TextCellValue('')]);
  summary.appendRow([TextCellValue('Orçamento'), null]);
  summary
      .cell(CellIndex.indexByColumnRow(columnIndex: 1, rowIndex: 2))
      .cellStyle = CellStyle(
    numberFormat: const CustomNumericNumFormat(formatCode: r'"R$" #,##0.00'),
  );

  final items = workbook['Itens'];
  items.setColumnWidth(0, 8.0);
  items.setColumnWidth(1, 32.0);
  items.setColumnWidth(2, 24.0);
  _appendBoldHeader(items, const ['Item', 'Produto', 'Quantidade planejada']);

  final bytes = workbook.encode();
  if (bytes == null) {
    throw StateError('Não foi possível gerar a planilha modelo.');
  }
  return Uint8List.fromList(bytes);
}

ImportedShoppingList parseShoppingListSpreadsheet(
  Uint8List bytes, {
  String? fileName,
}) {
  final Excel workbook;
  try {
    workbook = Excel.decodeBytes(bytes);
  } catch (_) {
    throw const SpreadsheetImportException(
      'Não foi possível ler a planilha. Verifique se o arquivo está no formato .xlsx.',
    );
  }

  if (workbook.tables.isEmpty) {
    throw const SpreadsheetImportException('A planilha não contém abas.');
  }

  String? suggestedName;
  int? suggestedBudgetCents;

  final summarySheet = _findSheetByName(workbook, 'resumo');
  if (summarySheet != null) {
    for (final row in summarySheet.rows) {
      if (row.length < 2) continue;
      final label = _normalize(_cellText(row[0]));
      final valueCell = row[1];
      if (label == 'lista' || label == 'nome da lista' || label == 'nome') {
        final name = _cellText(valueCell).trim();
        if (name.isNotEmpty) suggestedName = name;
      } else if (label == 'orcamento') {
        suggestedBudgetCents = _parseBudgetCell(valueCell);
      }
    }
  }

  if (suggestedName == null && fileName != null) {
    final candidate = _suggestNameFromFileName(fileName);
    if (candidate != null) suggestedName = candidate;
  }

  final itemsSheet = _pickItemsSheet(workbook, summarySheet);
  if (itemsSheet == null || itemsSheet.rows.isEmpty) {
    throw const SpreadsheetImportException(
      'Nenhum produto encontrado na planilha.',
    );
  }

  final rows = itemsSheet.rows;
  final header = _detectHeader(rows.first);
  final startRow = header.hasHeader ? 1 : 0;
  final nameCol = header.nameCol;
  final qtyCol = header.qtyCol;
  final itemNumberCol = header.itemNumberCol;

  final parsedItems = <ImportedShoppingItem>[];
  var ignoredQuantities = 0;
  String? lastItemNumber;
  String? lastNormalizedName;

  for (var r = startRow; r < rows.length; r++) {
    final row = rows[r];
    if (nameCol >= row.length) continue;
    final rawName = _cellText(row[nameCol]).trim();
    if (rawName.isEmpty) continue;

    final normalizedName = _normalize(rawName);
    final itemNumber = itemNumberCol != null && itemNumberCol < row.length
        ? _cellText(row[itemNumberCol]).trim()
        : '';

    // Na planilha exportada pelo MarketList, um produto com múltiplas entradas
    // repete o mesmo número de Item em linhas consecutivas.
    if (itemNumber.isNotEmpty &&
        itemNumber == lastItemNumber &&
        normalizedName == lastNormalizedName) {
      continue;
    }

    int? quantity;
    if (qtyCol != null && qtyCol < row.length) {
      final cell = row[qtyCol];
      if (cell?.value != null) {
        final parsed = _parseQuantityCell(cell);
        if (parsed.valid) {
          quantity = parsed.value;
        } else {
          ignoredQuantities++;
        }
      }
    }

    parsedItems.add(
      ImportedShoppingItem(name: rawName, plannedQuantity: quantity),
    );
    lastItemNumber = itemNumber.isNotEmpty ? itemNumber : null;
    lastNormalizedName = normalizedName;
  }

  if (parsedItems.isEmpty) {
    throw const SpreadsheetImportException(
      'Nenhum produto encontrado na planilha.',
    );
  }

  return ImportedShoppingList(
    suggestedName: suggestedName,
    suggestedBudgetCents: suggestedBudgetCents,
    items: List.unmodifiable(parsedItems),
    ignoredQuantities: ignoredQuantities,
  );
}

void _appendBoldHeader(Sheet sheet, List<String> labels) {
  sheet.appendRow(labels.map(TextCellValue.new).toList());
  for (var column = 0; column < labels.length; column++) {
    sheet
        .cell(CellIndex.indexByColumnRow(columnIndex: column, rowIndex: 0))
        .cellStyle = CellStyle(
      bold: true,
    );
  }
}

Sheet? _findSheetByName(Excel workbook, String normalizedName) {
  for (final entry in workbook.tables.entries) {
    if (_normalize(entry.key) == normalizedName) {
      return entry.value;
    }
  }
  return null;
}

Sheet? _pickItemsSheet(Excel workbook, Sheet? summarySheet) {
  final named =
      _findSheetByName(workbook, 'itens') ??
      _findSheetByName(workbook, 'produtos') ??
      _findSheetByName(workbook, 'lista');
  if (named != null) return named;

  for (final sheet in workbook.tables.values) {
    if (!identical(sheet, summarySheet)) return sheet;
  }
  return workbook.tables.values.first;
}

({bool hasHeader, int nameCol, int? qtyCol, int? itemNumberCol}) _detectHeader(
  List<Data?> firstRow,
) {
  int? nameCol;
  int? qtyCol;
  int? itemNumberCol;

  for (var col = 0; col < firstRow.length; col++) {
    final text = _normalize(_cellText(firstRow[col]));
    if (text.isEmpty) continue;
    if (nameCol == null &&
        (text == 'produto' ||
            text == 'nome' ||
            text == 'nome do produto' ||
            text == 'descricao')) {
      nameCol = col;
    } else if (qtyCol == null &&
        (text == 'quantidade planejada' ||
            text == 'quantidade' ||
            text == 'qtd' ||
            text == 'qtde' ||
            text == 'qtd planejada')) {
      qtyCol = col;
    } else if (itemNumberCol == null &&
        (text == 'item' || text == '#' || text == 'n' || text == 'numero')) {
      itemNumberCol = col;
    }
  }

  if (nameCol != null) {
    return (
      hasHeader: true,
      nameCol: nameCol,
      qtyCol: qtyCol,
      itemNumberCol: itemNumberCol,
    );
  }

  // Planilha simples sem cabeçalho: 1ª coluna = produto, 2ª coluna = quantidade.
  return (
    hasHeader: false,
    nameCol: 0,
    qtyCol: firstRow.length >= 2 ? 1 : null,
    itemNumberCol: null,
  );
}

String _cellText(Data? data) {
  final value = data?.value;
  if (value == null) return '';
  return switch (value) {
    TextCellValue(:final value) => value.text ?? value.toString(),
    IntCellValue(:final value) => value.toString(),
    DoubleCellValue(:final value) =>
      value == value.truncateToDouble()
          ? value.toInt().toString()
          : value.toString(),
    BoolCellValue(:final value) => value.toString(),
    _ => value.toString(),
  };
}

({bool valid, int? value}) _parseQuantityCell(Data? data) {
  final value = data?.value;
  if (value == null) return (valid: true, value: null);
  switch (value) {
    case IntCellValue(:final value):
      return value > 0
          ? (valid: true, value: value)
          : (valid: false, value: null);
    case DoubleCellValue(:final value):
      if (value.isFinite && value > 0 && value == value.truncateToDouble()) {
        return (valid: true, value: value.toInt());
      }
      return (valid: false, value: null);
    default:
      final text = _cellText(data).trim();
      if (text.isEmpty) return (valid: true, value: null);
      try {
        return (valid: true, value: parsePlannedQuantity(text));
      } on FormatException {
        return (valid: false, value: null);
      }
  }
}

int? _parseBudgetCell(Data? data) {
  final value = data?.value;
  if (value == null) return null;
  switch (value) {
    case IntCellValue(:final value):
      if (value < 0) return null;
      final cents = value * 100;
      return cents <= maxMoneyCents ? cents : null;
    case DoubleCellValue(:final value):
      if (!value.isFinite || value < 0) return null;
      final cents = (value * 100).round();
      return cents <= maxMoneyCents ? cents : null;
    default:
      var text = _cellText(data).trim();
      if (text.isEmpty) return null;
      text = text.replaceFirst(RegExp(r'^r\$\s*', caseSensitive: false), '');
      try {
        return parseListBudget(text);
      } on FormatException {
        return null;
      }
  }
}

String? _suggestNameFromFileName(String fileName) {
  var name = fileName.trim();
  if (name.isEmpty) return null;
  name = name.replaceFirst(RegExp(r'\.xlsx$', caseSensitive: false), '').trim();
  if (name.isEmpty) return null;
  if (_normalize(name) == 'marketlist-modelo') return null;
  return name;
}

String _normalize(String input) {
  final lower = input.trim().toLowerCase();
  final buffer = StringBuffer();
  for (var i = 0; i < lower.length; i++) {
    final char = lower[i];
    buffer.write(switch (char) {
      'á' || 'à' || 'â' || 'ã' || 'ä' => 'a',
      'é' || 'è' || 'ê' || 'ë' => 'e',
      'í' || 'ì' || 'î' || 'ï' => 'i',
      'ó' || 'ò' || 'ô' || 'õ' || 'ö' => 'o',
      'ú' || 'ù' || 'û' || 'ü' => 'u',
      'ç' => 'c',
      'ñ' => 'n',
      _ => char,
    });
  }
  return buffer.toString();
}
