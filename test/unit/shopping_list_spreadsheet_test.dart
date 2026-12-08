import 'dart:typed_data';

import 'package:excel/excel.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:market_list/features/history/data/history_spreadsheet.dart';
import 'package:market_list/features/shopping/data/shopping_list_spreadsheet.dart';
import 'package:market_list/features/shopping/domain/models/purchase_entry.dart';
import 'package:market_list/features/shopping/domain/models/shopping_item.dart';
import 'package:market_list/features/shopping/domain/models/shopping_list.dart';
import 'package:market_list/features/shopping/domain/models/shopping_snapshot.dart';
import 'package:market_list/features/shopping/domain/shopping_calculator.dart';

void main() {
  test('gera planilha modelo com abas Resumo e Itens no padrão do app', () {
    final bytes = encodeShoppingListTemplate();
    final workbook = Excel.decodeBytes(bytes);

    expect(workbook.tables.keys, ['Resumo', 'Itens']);
    final summary = workbook['Resumo'];
    expect(
      summary.cell(CellIndex.indexByString('A2')).value,
      TextCellValue('Lista'),
    );
    expect(
      summary.cell(CellIndex.indexByString('A3')).value,
      TextCellValue('Orçamento'),
    );
    expect(
      summary
          .cell(CellIndex.indexByString('B3'))
          .cellStyle
          ?.numberFormat
          .formatCode,
      r'"R$" #,##0.00',
    );

    final items = workbook['Itens'];
    expect(
      items.cell(CellIndex.indexByString('A1')).value,
      TextCellValue('Item'),
    );
    expect(
      items.cell(CellIndex.indexByString('B1')).value,
      TextCellValue('Produto'),
    );
    expect(
      items.cell(CellIndex.indexByString('C1')).value,
      TextCellValue('Quantidade planejada'),
    );
  });

  test('importa planilha modelo preenchida com nome, orçamento e itens', () {
    final workbook = Excel.decodeBytes(encodeShoppingListTemplate());
    workbook['Resumo'].cell(CellIndex.indexByString('B2')).value =
        TextCellValue('Compra da semana');
    workbook['Resumo'].cell(CellIndex.indexByString('B3')).value =
        DoubleCellValue(350.5);
    workbook['Itens'].appendRow([
      IntCellValue(1),
      TextCellValue('Arroz 5 kg'),
      IntCellValue(2),
    ]);
    workbook['Itens'].appendRow([
      IntCellValue(2),
      TextCellValue('Detergente'),
      null,
    ]);
    workbook['Itens'].appendRow([
      IntCellValue(3),
      TextCellValue('Feijão'),
      TextCellValue('abc'),
    ]);

    final imported = parseShoppingListSpreadsheet(
      Uint8List.fromList(workbook.encode()!),
      fileName: shoppingListTemplateFileName,
    );

    expect(imported.suggestedName, 'Compra da semana');
    expect(imported.suggestedBudgetCents, 35050);
    expect(imported.ignoredQuantities, 1);
    expect(imported.items, hasLength(3));
    expect(imported.items[0].name, 'Arroz 5 kg');
    expect(imported.items[0].plannedQuantity, 2);
    expect(imported.items[1].name, 'Detergente');
    expect(imported.items[1].plannedQuantity, isNull);
    expect(imported.items[2].name, 'Feijão');
    expect(imported.items[2].plannedQuantity, isNull);
  });

  test('reimporta planilha exportada do histórico deduplicando entradas', () {
    final created = DateTime.utc(2026, 10, 1, 12);
    final finalized = DateTime.utc(2026, 10, 2, 12);
    final items = [
      ShoppingItem(
        id: 'arroz',
        shoppingListId: 'list',
        name: 'Arroz',
        origin: ShoppingItemOrigin.planned,
        sortOrder: 0,
        plannedQuantity: 5,
      ),
      ShoppingItem(
        id: 'cafe',
        shoppingListId: 'list',
        name: 'Café',
        origin: ShoppingItemOrigin.planned,
        sortOrder: 1,
      ),
    ];
    final entries = [
      PurchaseEntry(
        id: 'e1',
        shoppingItemId: 'arroz',
        quantity: 2,
        unitPriceCents: 500,
      ),
      PurchaseEntry(
        id: 'e2',
        shoppingItemId: 'arroz',
        quantity: 3,
        unitPriceCents: 520,
      ),
    ];
    final calc = calculateShoppingList(
      shoppingListId: 'list',
      items: items,
      entries: entries,
    );
    final exported = encodeHistorySpreadsheet(
      ShoppingSnapshot(
        ShoppingList(
          id: 'list',
          name: 'Mercado de outubro',
          createdAt: created,
          status: ShoppingListStatus.finalized,
          finalizedAt: finalized,
          budgetCents: 40000,
          finalizedRegisteredTotalCents: calc.totalCents,
        ),
        calc,
      ),
    );

    final imported = parseShoppingListSpreadsheet(exported);
    expect(imported.suggestedName, 'Mercado de outubro');
    expect(imported.suggestedBudgetCents, 40000);
    expect(imported.items, hasLength(2));
    expect(imported.items[0].name, 'Arroz');
    expect(imported.items[0].plannedQuantity, 5);
    expect(imported.items[1].name, 'Café');
    expect(imported.items[1].plannedQuantity, isNull);
  });

  test(
    'importa planilha simples de 1 aba sem cabeçalho usando nome do arquivo',
    () {
      final workbook = Excel.createExcel();
      final sheet = workbook['Sheet1'];
      sheet.appendRow([TextCellValue('Leite'), IntCellValue(6)]);
      sheet.appendRow([TextCellValue('Pão')]);

      final imported = parseShoppingListSpreadsheet(
        Uint8List.fromList(workbook.encode()!),
        fileName: 'Churrasco.xlsx',
      );

      expect(imported.suggestedName, 'Churrasco');
      expect(imported.suggestedBudgetCents, isNull);
      expect(imported.items, hasLength(2));
      expect(imported.items[0].name, 'Leite');
      expect(imported.items[0].plannedQuantity, 6);
      expect(imported.items[1].name, 'Pão');
      expect(imported.items[1].plannedQuantity, isNull);
    },
  );

  test('recusa arquivo inválido ou planilha sem produtos', () {
    expect(
      () => parseShoppingListSpreadsheet(Uint8List.fromList([1, 2, 3, 4])),
      throwsA(isA<SpreadsheetImportException>()),
    );
    expect(
      () => parseShoppingListSpreadsheet(encodeShoppingListTemplate()),
      throwsA(isA<SpreadsheetImportException>()),
    );
  });
}
