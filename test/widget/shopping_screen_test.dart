import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:market_list/app/app.dart';
import 'package:market_list/core/money/money.dart';
import 'package:market_list/features/shopping/domain/models/purchase_entry.dart';
import 'package:market_list/features/shopping/domain/models/shopping_item.dart';
import 'package:market_list/features/shopping/domain/models/shopping_list.dart';

import '../support/fake_shopping_repository.dart';

void main() {
  final list = ShoppingList(
    id: 'list',
    name: 'Compra teste',
    createdAt: DateTime.utc(2026),
  );
  late FakeShoppingRepository repository;
  setUp(() {
    repository = FakeShoppingRepository(lists: [list]);
  });
  Future<void> open(WidgetTester tester) async {
    await tester.pumpWidget(MarketListApp(repository: repository));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Compra teste'));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('add-item')), findsOneWidget);
  }

  Future<void> form(WidgetTester tester) async {
    await tester.tap(find.byKey(const ValueKey('add-item')));
    await tester.pumpAndSettle();
  }

  testWidgets('F7-03 nome longo e centavos no limite cabem na lista', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(360, 760);
    tester.view.devicePixelRatio = 1;
    tester.platformDispatcher.textScaleFactorTestValue = 1.4;
    addTearDown(() {
      tester.view.resetPhysicalSize();
      tester.view.resetDevicePixelRatio();
      tester.platformDispatcher.clearTextScaleFactorTestValue();
    });
    const name = 'Produto com nome comprido para conferir quebra de linha';
    repository.items.add(
      ShoppingItem(
        id: 'limit',
        shoppingListId: list.id,
        name: name,
        origin: ShoppingItemOrigin.atStore,
        sortOrder: 0,
      ),
    );
    repository.entries.add(
      PurchaseEntry(
        id: 'max',
        shoppingItemId: 'limit',
        directAmountCents: maxMoneyCents,
      ),
    );
    await open(tester);
    const amount = 'R\$ 92233720368547758,07';
    expect(find.text(amount), findsOneWidget);
    expect(find.text('Total registrado: $amount'), findsOneWidget);
    expect(tester.getSize(find.text(name)).width, greaterThan(100));
    expect(tester.takeException(), isNull);
  });

  testWidgets('F7-03 preço acima do limite preserva o rascunho e o total', (
    tester,
  ) async {
    await open(tester);
    await form(tester);
    final price = find.byKey(const ValueKey('item-price'));
    final save = find.byKey(const ValueKey('save-item'));
    await tester.enterText(
      find.byKey(const ValueKey('item-name')),
      'Produto limite',
    );
    await tester.enterText(price, '92233720368547758,08');
    await tester.tap(save);
    await tester.pumpAndSettle();
    expect(find.textContaining('grande demais'), findsOneWidget);
    expect(
      tester.widget<TextField>(price).controller!.text,
      '92233720368547758,08',
    );
    expect(find.text('Total registrado: R\$ 0,00'), findsOneWidget);
    expect(repository.entries, isEmpty);
    await tester.enterText(price, '92233720368547758,07');
    await tester.tap(save);
    await tester.pumpAndSettle();
    expect(repository.entries.single.directAmountCents, maxMoneyCents);
    expect(
      find.text('Total registrado: R\$ 92233720368547758,07'),
      findsOneWidget,
    );
  });

  void seedPurchaseStatuses() {
    for (final (index, name) in ['Arroz', 'Feijão', 'Leite', 'Carne'].indexed) {
      repository.items.add(
        ShoppingItem(
          id: 'status-$index',
          shoppingListId: list.id,
          name: name,
          origin: ShoppingItemOrigin.planned,
          sortOrder: index,
          plannedQuantity: 5,
        ),
      );
    }
    repository.entries.addAll([
      PurchaseEntry(
        id: 'partial',
        shoppingItemId: 'status-1',
        quantity: 3,
        unitPriceCents: 350,
      ),
      PurchaseEntry(
        id: 'purchased',
        shoppingItemId: 'status-2',
        quantity: 5,
        unitPriceCents: 422,
      ),
      PurchaseEntry(
        id: 'unknown',
        shoppingItemId: 'status-3',
        directAmountCents: 4782,
      ),
    ]);
  }

  testWidgets('F4-01 diferencia os quatro estados por texto e ícone', (
    tester,
  ) async {
    seedPurchaseStatuses();
    await open(tester);

    for (final (index, (label, icon)) in [
      ('Pendente · Planejado: 5', Icons.shopping_cart_outlined),
      ('Parcial · 3 de 5', Icons.incomplete_circle),
      ('Comprado · 5 unidade(s)', Icons.check_circle),
      ('Quantidade não confirmada · Planejado: 5', Icons.warning_amber_rounded),
    ].indexed) {
      final row = find.byKey(ValueKey('item-status-$index'));
      expect(
        find.descendant(of: row, matching: find.text(label)),
        findsOneWidget,
      );
      expect(
        find.descendant(of: row, matching: find.byIcon(icon)),
        findsOneWidget,
      );
      expect(tester.getSize(row).height, greaterThanOrEqualTo(48));
    }
  });

  testWidgets('UX-019 agrupa nome, estado, quantidade e subtotal no leitor', (
    tester,
  ) async {
    final semantics = tester.ensureSemantics();
    try {
      seedPurchaseStatuses();
      await open(tester);
      expect(
        find.bySemanticsLabel(RegExp(r'Feijão\nParcial · 3 de 5\nR\$ 10,50')),
        findsOneWidget,
      );
    } finally {
      semantics.dispose();
    }
  });

  testWidgets('F4-02 filtra a compra sem mudar posição nem total', (
    tester,
  ) async {
    seedPurchaseStatuses();
    await open(tester);
    expect(find.text('Total registrado: R\$ 79,42'), findsOneWidget);
    expect(find.text('(4)'), findsOneWidget);
    expect(find.text('(3)'), findsOneWidget);

    await tester.tap(find.text('A comprar'));
    await tester.pumpAndSettle();
    expect(find.text('Arroz'), findsOneWidget);
    expect(find.text('Feijão'), findsOneWidget);
    expect(find.text('Leite'), findsNothing);
    expect(find.text('Carne'), findsOneWidget);
    expect(find.text('Total registrado: R\$ 79,42'), findsOneWidget);

    await tester.tap(find.text('Feijão'));
    await tester.pumpAndSettle();
    final addPrice = find.text('Adicionar outro preço');
    await tester.ensureVisible(addPrice);
    await tester.tap(addPrice);
    await tester.pumpAndSettle();
    await tester.enterText(
      find.byKey(const ValueKey('purchase-quantity')),
      '2',
    );
    await tester.enterText(
      find.byKey(const ValueKey('purchase-price')),
      '4,20',
    );
    await tester.tap(find.byKey(const ValueKey('save-purchase')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Cancelar'));
    await tester.pumpAndSettle();
    expect(find.text('Feijão'), findsNothing);
    expect(find.text('Carne'), findsOneWidget);
    expect(find.text('Total registrado: R\$ 87,82'), findsOneWidget);
    expect(find.text('(2)'), findsOneWidget);

    await tester.tap(find.text('Todos'));
    await tester.pumpAndSettle();
    final positions = [
      for (final name in ['Arroz', 'Feijão', 'Leite', 'Carne'])
        tester.getTopLeft(find.text(name)).dy,
    ];
    expect(positions, orderedEquals([...positions]..sort()));
    expect(positions.toSet(), hasLength(4));
    expect(find.text('Total registrado: R\$ 87,82'), findsOneWidget);
  });

  testWidgets(
    'UX-017 mantém total e inclusão acessíveis ao rolar 100 produtos',
    (tester) async {
      repository.items.addAll([
        for (var index = 0; index < 100; index++)
          ShoppingItem(
            id: 'row-$index',
            shoppingListId: list.id,
            name: 'Produto $index',
            origin: ShoppingItemOrigin.planned,
            sortOrder: index,
          ),
      ]);
      repository.entries.add(
        PurchaseEntry(
          id: 'first-price',
          shoppingItemId: 'row-0',
          directAmountCents: 199,
        ),
      );
      await open(tester);
      final total = find.text('Total registrado: R\$ 1,99');
      final add = find.byKey(const ValueKey('add-item'));
      final totalPosition = tester.getCenter(total);
      final addPosition = tester.getCenter(add);
      expect(
        totalPosition.dy,
        greaterThan(tester.getBottomLeft(find.byType(ListView)).dy),
      );
      await tester.scrollUntilVisible(
        find.text('Produto 99'),
        400,
        maxScrolls: 40,
      );
      await tester.pumpAndSettle();
      expect(find.text('Produto 99').hitTestable(), findsOneWidget);
      expect(tester.getCenter(total), totalPosition);
      expect(tester.getCenter(add), addPosition);
      expect(add.hitTestable(), findsOneWidget);
    },
  );

  testWidgets('CT-028 a CT-031 orçamento opcional informa e não bloqueia', (
    tester,
  ) async {
    seedPurchaseStatuses();
    await open(tester);
    const total = 'Total registrado: R\$ 79,42';
    final amount = find.byKey(const ValueKey('edit-budget'));
    final submit = find.text('Salvar orçamento');
    expect(find.text(total), findsOneWidget);
    expect(find.textContaining('disponíveis'), findsNothing);

    Future<void> enter(String tooltip, String value) async {
      await tester.tap(find.byTooltip(tooltip));
      await tester.pumpAndSettle();
      await tester.enterText(amount, value);
    }

    Future<void> save() async {
      await tester.tap(submit);
      await tester.pumpAndSettle();
      expect(find.text(total), findsOneWidget);
    }

    await enter('Definir orçamento', '100,00');
    repository.budgetHandler = (_, _) async => throw StateError('falha');
    await save();
    expect(tester.widget<TextField>(amount).controller!.text, '100,00');
    expect(find.textContaining('O valor digitado foi mantido'), findsOneWidget);
    repository.budgetHandler = null;
    await save();
    expect(find.text('R\$ 20,58 disponíveis'), findsOneWidget);

    await enter('Editar orçamento', '79,42');
    await save();
    expect(find.text('Limite atingido'), findsOneWidget);
    await enter('Editar orçamento', '0,00');
    await save();
    expect(find.text('R\$ 79,42 acima do orçamento'), findsOneWidget);
    expect(
      tester
          .widget<FilledButton>(find.byKey(const ValueKey('add-item')))
          .onPressed,
      isNotNull,
    );
    await tester.tap(find.byType(BackButton));
    await tester.pumpAndSettle();
    expect(find.text('Orçamento: R\$ 0,00'), findsOneWidget);

    await tester.tap(find.text('Compra teste'));
    await tester.pumpAndSettle();
    await enter('Editar orçamento', '');
    await save();
    expect(find.textContaining('acima do orçamento'), findsNothing);
    expect(find.byTooltip('Definir orçamento'), findsOneWidget);
  });

  Future<void> removeProduct(WidgetTester tester, String name) async {
    await tester.tap(find.text(name));
    await tester.pumpAndSettle();
    final remove = find.byKey(const ValueKey('remove-item'));
    await tester.ensureVisible(remove);
    await tester.tap(remove);
    await tester.pumpAndSettle();
  }

  testWidgets('D-032 restaura subtotal e ordem ao desfazer a remoção', (
    tester,
  ) async {
    seedPurchaseStatuses();
    await open(tester);
    await removeProduct(tester, 'Leite');
    expect(find.text('Leite'), findsNothing);
    expect(find.text('Total registrado: R\$ 58,32'), findsOneWidget);
    await tester.tap(find.text('Desfazer'));
    await tester.pumpAndSettle();
    expect(find.text('Total registrado: R\$ 79,42'), findsOneWidget);
    expect(find.text('Produto restaurado.'), findsOneWidget);
    expect(find.text('Desfazer'), findsNothing);
    expect(
      tester.getTopLeft(find.text('Leite')).dy,
      lessThan(tester.getTopLeft(find.text('Carne')).dy),
    );
  });

  testWidgets('D-032 oportunidade termina após cinco segundos ou ao voltar', (
    tester,
  ) async {
    seedPurchaseStatuses();
    await open(tester);
    await removeProduct(tester, 'Arroz');
    expect(find.text('Desfazer'), findsOneWidget);
    await tester.pump(const Duration(seconds: 5));
    expect(find.text('Desfazer'), findsNothing);
    expect(find.text('Arroz'), findsNothing);

    await removeProduct(tester, 'Feijão');
    expect(find.text('Desfazer'), findsOneWidget);
    await tester.tap(find.byType(BackButton));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Compra teste'));
    await tester.pumpAndSettle();
    expect(find.text('Desfazer'), findsNothing);
    expect(find.text('Feijão'), findsNothing);
  });

  testWidgets(
    'F3-07 confirma a prévia somente após salvar e mantém o preço em falha',
    (tester) async {
      repository.quickPurchaseHandler = (_, _, _, _) async =>
          throw StateError('falha');
      await open(tester);
      await form(tester);
      await tester.enterText(find.byKey(const ValueKey('item-name')), 'Leite');
      await tester.enterText(find.byKey(const ValueKey('item-quantity')), '3');
      await tester.enterText(find.byKey(const ValueKey('item-price')), '4,22');
      await tester.pumpAndSettle();
      expect(find.text('Prévia do subtotal: R\$ 12,66'), findsOneWidget);
      expect(find.text('Total registrado: R\$ 0,00'), findsOneWidget);
      await tester.tap(find.byKey(const ValueKey('save-item')));
      await tester.pumpAndSettle();
      expect(find.textContaining('Seus campos foram mantidos'), findsOneWidget);
      expect(
        tester
            .widget<TextField>(find.byKey(const ValueKey('item-price')))
            .controller!
            .text,
        '4,22',
      );
      expect(repository.items, isEmpty);
      repository.quickPurchaseHandler = null;
      await tester.tap(find.byKey(const ValueKey('save-item')));
      await tester.pumpAndSettle();
      expect(find.text('Total registrado: R\$ 12,66'), findsOneWidget);
      expect(repository.items.single.plannedQuantity, isNull);
      expect(repository.entries.single.quantity, 3);
    },
  );

  testWidgets('F3-07 registra valor direto gratuito sem inventar quantidade', (
    tester,
  ) async {
    await open(tester);
    await form(tester);
    await tester.enterText(find.byKey(const ValueKey('item-name')), 'Amostra');
    await tester.enterText(find.byKey(const ValueKey('item-price')), '0,00');
    await tester.pumpAndSettle();
    expect(find.text('Valor total (opcional)'), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('save-item')));
    await tester.pumpAndSettle();
    expect(repository.entries.single.directAmountCents, 0);
    expect(repository.entries.single.quantity, isNull);
    expect(find.text('Comprado'), findsOneWidget);
  });

  testWidgets(
    'F2-05 oculta removidos da carga e remove somente o produto selecionado',
    (tester) async {
      repository.items.addAll([
        for (var i = 0; i < 3; i++)
          ShoppingItem(
            id: 'i$i',
            shoppingListId: 'list',
            name: 'Produto $i',
            origin: ShoppingItemOrigin.planned,
            sortOrder: i,
            removedAt: i == 2 ? DateTime.utc(2026) : null,
          ),
      ]);
      await open(tester);
      expect(find.text('Produto 2'), findsNothing);
      await tester.tap(find.text('Produto 0'));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('remove-item')));
      await tester.pumpAndSettle();
      expect(find.text('Produto 0'), findsNothing);
      expect(find.text('Produto 1'), findsOneWidget);
      expect(find.text('Produto removido.'), findsOneWidget);
      expect(repository.items.length, 3);
      expect(repository.items.first.removedAt, isNotNull);
      await tester.tap(find.byTooltip('Atualizar produtos'));
      await tester.pumpAndSettle();
      expect(find.text('Produto 0'), findsNothing);
      expect(find.text('Produto 2'), findsNothing);
    },
  );
  testWidgets(
    'F2-05 falha mantém campos e produto; retry remove depois de confirmar',
    (tester) async {
      repository.items.add(
        ShoppingItem(
          id: 'i',
          shoppingListId: 'list',
          name: 'Carne',
          plannedQuantity: 5,
          origin: ShoppingItemOrigin.planned,
          sortOrder: 0,
        ),
      );
      repository.itemRemoveHandler = (_, _) async =>
          throw StateError('storage');
      await open(tester);
      await tester.tap(find.text('Carne'));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('remove-item')));
      await tester.pumpAndSettle();
      expect(find.textContaining('Não foi possível remover'), findsOneWidget);
      expect(
        tester
            .widget<TextField>(find.byKey(const ValueKey('item-quantity')))
            .controller!
            .text,
        '5',
      );
      expect(find.text('Produto removido.'), findsNothing);
      repository.itemRemoveHandler = null;
      await tester.tap(find.byKey(const ValueKey('remove-item')));
      await tester.pumpAndSettle();
      expect(find.text('Nenhum produto nesta lista.'), findsOneWidget);
    },
  );
  testWidgets('F2-05 remoção pendente bloqueia novo toque, salvar e cancelar', (
    tester,
  ) async {
    repository.items.add(
      ShoppingItem(
        id: 'i',
        shoppingListId: 'list',
        name: 'Carne',
        origin: ShoppingItemOrigin.planned,
        sortOrder: 0,
      ),
    );
    final pending = Completer<bool>();
    repository.itemRemoveHandler = (_, _) => pending.future;
    await open(tester);
    await tester.tap(find.text('Carne'));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('remove-item')));
    await tester.pump();
    expect(
      tester
          .widget<TextButton>(find.byKey(const ValueKey('remove-item')))
          .onPressed,
      isNull,
    );
    expect(
      tester
          .widget<FilledButton>(find.byKey(const ValueKey('save-item')))
          .onPressed,
      isNull,
    );
    expect(
      tester
          .widget<TextButton>(find.byKey(const ValueKey('cancel-item')))
          .onPressed,
      isNull,
    );
    await tester.binding.handlePopRoute();
    await tester.pump();
    expect(find.byKey(const ValueKey('item-name')), findsOneWidget);
    pending.complete(true);
    await tester.pumpAndSettle();
    expect(repository.itemRemoveCalls, 1);
    expect(find.text('Produto removido.'), findsOneWidget);
  });

  testWidgets('F2-04 editar item no meio mantém a linha após recarregar', (
    tester,
  ) async {
    repository.items.addAll([
      for (final i in [2, 0, 1])
        ShoppingItem(
          id: 'i$i',
          shoppingListId: 'list',
          name: ['Zebra', 'Leite', 'Arroz'][i],
          origin: ShoppingItemOrigin.planned,
          sortOrder: i,
        ),
    ]);
    await open(tester);
    expect(
      tester.getTopLeft(find.text('Zebra')).dy,
      lessThan(tester.getTopLeft(find.text('Leite')).dy),
    );
    expect(
      tester.getTopLeft(find.text('Leite')).dy,
      lessThan(tester.getTopLeft(find.text('Arroz')).dy),
    );
    await tester.tap(find.text('Leite'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byKey(const ValueKey('item-name')), 'Abacate');
    await tester.tap(find.byKey(const ValueKey('save-item')));
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Atualizar produtos'));
    await tester.pumpAndSettle();
    expect(
      tester.getTopLeft(find.text('Zebra')).dy,
      lessThan(tester.getTopLeft(find.text('Abacate')).dy),
    );
    expect(
      tester.getTopLeft(find.text('Abacate')).dy,
      lessThan(tester.getTopLeft(find.text('Arroz')).dy),
    );
  });

  testWidgets(
    'F2-03 abre lista e inclui nome sozinho sem quantidade implícita',
    (tester) async {
      await open(tester);
      await form(tester);
      expect(
        tester
            .widget<TextField>(find.byKey(const ValueKey('item-quantity')))
            .controller!
            .text,
        isEmpty,
      );
      expect(find.byType(TextField), findsNWidgets(3));
      await tester.enterText(find.byKey(const ValueKey('item-name')), 'Carne');
      await tester.tap(find.byKey(const ValueKey('save-item')));
      await tester.pumpAndSettle();
      expect(find.text('Carne'), findsOneWidget);
      expect(find.textContaining('Quantidade não informada'), findsOneWidget);
      expect(repository.items.single.plannedQuantity, isNull);
    },
  );
  testWidgets('F2-03 edita nome e retira quantidade mantendo identidade', (
    tester,
  ) async {
    repository.items.add(
      ShoppingItem(
        id: 'i',
        shoppingListId: 'list',
        name: 'Leite',
        plannedQuantity: 5,
        origin: ShoppingItemOrigin.planned,
        sortOrder: 0,
      ),
    );
    await open(tester);
    await tester.tap(find.text('Leite'));
    await tester.pumpAndSettle();
    await tester.enterText(
      find.byKey(const ValueKey('item-name')),
      'Leite integral',
    );
    await tester.enterText(find.byKey(const ValueKey('item-quantity')), '');
    await tester.tap(find.byKey(const ValueKey('save-item')));
    await tester.pumpAndSettle();
    expect(repository.items.single.id, 'i');
    expect(repository.items.single.plannedQuantity, isNull);
    expect(find.text('Leite integral'), findsOneWidget);
  });
  testWidgets('F2-03 valida sem fechar nem gravar e cancelar preserva lista', (
    tester,
  ) async {
    await open(tester);
    await form(tester);
    await tester.enterText(find.byKey(const ValueKey('item-quantity')), '0');
    await tester.tap(find.byKey(const ValueKey('save-item')));
    await tester.pumpAndSettle();
    expect(find.text('Informe o nome do produto.'), findsOneWidget);
    expect(find.textContaining('maior que zero'), findsOneWidget);
    expect(repository.itemCreateCalls, 0);
    await tester.tap(find.byKey(const ValueKey('cancel-item')));
    await tester.pumpAndSettle();
    expect(repository.items, isEmpty);
  });
  testWidgets('F2-03 erro mantém campos; retry usa o mesmo ID', (tester) async {
    repository.itemCreateHandler = (_, _, _, _, _) async =>
        throw StateError('storage');
    await open(tester);
    await form(tester);
    await tester.enterText(find.byKey(const ValueKey('item-name')), 'Sabonete');
    await tester.enterText(find.byKey(const ValueKey('item-quantity')), '5');
    await tester.tap(find.byKey(const ValueKey('save-item')));
    await tester.pumpAndSettle();
    expect(find.textContaining('Seus campos foram mantidos'), findsOneWidget);
    expect(
      tester
          .widget<TextField>(find.byKey(const ValueKey('item-name')))
          .controller!
          .text,
      'Sabonete',
    );
    repository.itemCreateHandler = null;
    await tester.tap(find.byKey(const ValueKey('save-item')));
    await tester.pumpAndSettle();
    expect(repository.itemCreationIds.toSet().length, 1);
    expect(find.text('Sabonete'), findsOneWidget);
  });
  testWidgets(
    'F2-03 gravação bloqueia salvar/cancelar/voltar e não antecipa sucesso',
    (tester) async {
      final pending = Completer<ShoppingItem>();
      repository.itemCreateHandler = (_, _, _, _, _) => pending.future;
      await open(tester);
      await form(tester);
      await tester.enterText(find.byKey(const ValueKey('item-name')), 'Carne');
      await tester.tap(find.byKey(const ValueKey('save-item')));
      await tester.pump();
      expect(
        tester
            .widget<FilledButton>(find.byKey(const ValueKey('save-item')))
            .onPressed,
        isNull,
      );
      expect(
        tester
            .widget<TextButton>(find.byKey(const ValueKey('cancel-item')))
            .onPressed,
        isNull,
      );
      expect(find.text('Produto salvo.'), findsNothing);
      await tester.binding.handlePopRoute();
      await tester.pump();
      expect(find.byKey(const ValueKey('item-name')), findsOneWidget);
      pending.complete(
        ShoppingItem(
          id: 'i',
          shoppingListId: 'list',
          name: 'Carne',
          origin: ShoppingItemOrigin.planned,
          sortOrder: 0,
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('Produto salvo.'), findsOneWidget);
      expect(repository.itemCreateCalls, 1);
    },
  );
  testWidgets('F2-03 carga com falha oferece retry sem falso vazio', (
    tester,
  ) async {
    repository.itemsLoadHandler = (_) async => throw StateError('storage');
    await open(tester);
    expect(find.text('Nenhum produto nesta lista.'), findsNothing);
    expect(find.text('Tentar novamente'), findsOneWidget);
    repository.itemsLoadHandler = null;
    await tester.tap(find.text('Tentar novamente'));
    await tester.pumpAndSettle();
    expect(find.text('Nenhum produto nesta lista.'), findsOneWidget);
  });
  testWidgets('F2-03 ações acima do teclado em tela pequena e fonte 2x', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(320, 568);
    tester.view.devicePixelRatio = 1;
    tester.platformDispatcher.textScaleFactorTestValue = 2;
    addTearDown(() {
      tester.view.resetPhysicalSize();
      tester.view.resetDevicePixelRatio();
      tester.platformDispatcher.clearTextScaleFactorTestValue();
      tester.view.resetViewInsets();
    });
    await open(tester);
    await form(tester);
    tester.view.viewInsets = const FakeViewPadding(bottom: 250);
    await tester.pumpAndSettle();
    final save = find.byKey(const ValueKey('save-item'));
    expect(tester.getBottomRight(save).dy, lessThanOrEqualTo(318));
    expect(tester.takeException(), isNull);
    await tester.tap(find.byKey(const ValueKey('cancel-item')));
    await tester.pumpAndSettle();
  });

  testWidgets(
    'prioriza itens sem valor no topo e coloca itens com valor embaixo',
    (tester) async {
      repository.items.addAll([
        ShoppingItem(
          id: 'p1',
          shoppingListId: list.id,
          name: 'Leite',
          origin: ShoppingItemOrigin.planned,
          sortOrder: 0,
          plannedQuantity: 2,
        ),
        ShoppingItem(
          id: 'p2',
          shoppingListId: list.id,
          name: 'Arroz',
          origin: ShoppingItemOrigin.planned,
          sortOrder: 1,
        ),
        ShoppingItem(
          id: 'p3',
          shoppingListId: list.id,
          name: 'Feijão',
          origin: ShoppingItemOrigin.planned,
          sortOrder: 2,
          plannedQuantity: 3,
        ),
        ShoppingItem(
          id: 'p4',
          shoppingListId: list.id,
          name: 'Café',
          origin: ShoppingItemOrigin.planned,
          sortOrder: 3,
        ),
      ]);
      repository.entries.addAll([
        PurchaseEntry(
          id: 'e1',
          shoppingItemId: 'p1',
          quantity: 2,
          unitPriceCents: 500,
        ),
        PurchaseEntry(
          id: 'e2',
          shoppingItemId: 'p3',
          quantity: 1,
          unitPriceCents: 800,
        ),
      ]);

      await open(tester);

      // Sem valor (Arroz, Café) devem vir antes dos com valor (Leite, Feijão parcial).
      final positions = [
        for (final name in ['Arroz', 'Café', 'Leite', 'Feijão'])
          tester.getTopLeft(find.text(name)).dy,
      ];
      expect(positions, orderedEquals([...positions]..sort()));
      expect(positions.toSet(), hasLength(4));
    },
  );

  testWidgets('lupa abre busca na lista com filtro sem acento e limpeza', (
    tester,
  ) async {
    seedPurchaseStatuses();
    await open(tester);

    await tester.tap(find.byKey(const ValueKey('shopping-search-toggle')));
    await tester.pumpAndSettle();

    final input = find.byKey(const ValueKey('shopping-search-input'));
    expect(input, findsOneWidget);

    // Busca sem acento encontra "Feijão"
    await tester.enterText(input, 'feijao');
    await tester.pumpAndSettle();
    expect(find.text('Feijão'), findsOneWidget);
    expect(find.text('Arroz'), findsNothing);
    expect(find.text('Leite'), findsNothing);

    // Busca sem resultado exibe mensagem específica
    await tester.enterText(input, 'chocolate');
    await tester.pumpAndSettle();
    expect(
      find.text('Nenhum produto encontrado para "chocolate".'),
      findsOneWidget,
    );

    // Limpar restaura todos os itens
    await tester.tap(find.byKey(const ValueKey('shopping-search-clear')));
    await tester.pumpAndSettle();
    expect(find.text('Arroz'), findsOneWidget);
    expect(find.text('Feijão'), findsOneWidget);

    // Fechar busca volta para a barra padrão
    await tester.tap(find.byKey(const ValueKey('shopping-search-close')));
    await tester.pumpAndSettle();
    expect(input, findsNothing);
    expect(find.text('Compra teste'), findsOneWidget);
  });
}
