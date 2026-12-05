import 'dart:typed_data';

import 'package:excel/excel.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:market_list/features/history/data/history_spreadsheet_export.dart';
import 'package:market_list/features/shopping/data/shopping_list_spreadsheet.dart';
import 'package:market_list/features/shopping/domain/shopping_repository.dart';
import 'package:market_list/features/shopping/presentation/screens/shopping_lists_screen.dart';
import 'package:market_list/features/shopping/presentation/view_models/shopping_lists_view_model.dart';
import 'package:provider/provider.dart';

import '../support/fake_shopping_repository.dart';

void main() {
  Future<void> pumpListsScreen(
    WidgetTester tester, {
    required FakeShoppingRepository repository,
    Future<ImportedShoppingList?> Function()? pickSpreadsheet,
    Future<bool> Function(HistorySpreadsheetAction)? exportTemplate,
  }) async {
    await tester.pumpWidget(
      MultiProvider(
        providers: [
          Provider<ShoppingRepository>.value(value: repository),
          ChangeNotifierProvider(
            create: (_) => ShoppingListsViewModel(repository)..load(),
          ),
        ],
        child: MaterialApp(
          home: ShoppingListsScreen(
            pickSpreadsheet: pickSpreadsheet ?? () async => null,
            exportTemplate: exportTemplate ?? (_) async => true,
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
  }

  testWidgets('importa planilha pela tela de listas criando lista e produtos', (
    tester,
  ) async {
    final repository = FakeShoppingRepository();
    final workbook = Excel.decodeBytes(encodeShoppingListTemplate());
    workbook['Resumo']
        .cell(CellIndex.indexByString('B2'))
        .value = TextCellValue('Compra importada');
    workbook['Resumo']
        .cell(CellIndex.indexByString('B3'))
        .value = DoubleCellValue(250);
    workbook['Itens'].appendRow([
      IntCellValue(1),
      TextCellValue('Arroz'),
      IntCellValue(2),
    ]);
    workbook['Itens'].appendRow([
      IntCellValue(2),
      TextCellValue('Café'),
      null,
    ]);
    final bytes = Uint8List.fromList(workbook.encode()!);

    await pumpListsScreen(
      tester,
      repository: repository,
      pickSpreadsheet: () async =>
          parseShoppingListSpreadsheet(bytes, fileName: 'lista.xlsx'),
    );

    await tester.tap(find.byKey(const ValueKey('spreadsheet-menu-button')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('spreadsheet-import-option')));
    await tester.pumpAndSettle();

    expect(find.text('Importar lista'), findsNWidgets(2));
    expect(find.text('2 produtos encontrados'), findsOneWidget);
    expect(find.text('Arroz'), findsOneWidget);
    expect(find.text('Qtd: 2'), findsOneWidget);
    expect(find.text('Café'), findsOneWidget);

    await tester.tap(find.byKey(const ValueKey('confirm-import')));
    await tester.pumpAndSettle();

    expect(find.text('Lista importada.'), findsOneWidget);
    expect(find.text('Compra importada'), findsOneWidget);
    expect(repository.lists, hasLength(1));
    expect(repository.lists.single.budgetCents, 25000);
    expect(repository.items, hasLength(2));
    expect(repository.items[0].name, 'Arroz');
    expect(repository.items[0].plannedQuantity, 2);
    expect(repository.items[1].name, 'Café');
    expect(repository.items[1].plannedQuantity, isNull);
  });

  testWidgets('permite salvar planilha modelo pelo menu Excel', (tester) async {
    final repository = FakeShoppingRepository();
    HistorySpreadsheetAction? receivedAction;

    await pumpListsScreen(
      tester,
      repository: repository,
      exportTemplate: (action) async {
        receivedAction = action;
        return true;
      },
    );

    await tester.tap(find.byKey(const ValueKey('spreadsheet-menu-button')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('spreadsheet-template-option')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Salvar arquivo'));
    await tester.pumpAndSettle();

    expect(receivedAction, HistorySpreadsheetAction.save);
    expect(find.text('Planilha modelo salva.'), findsOneWidget);
  });
}
