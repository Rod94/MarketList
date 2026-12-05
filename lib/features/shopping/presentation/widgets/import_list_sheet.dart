import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../../../app/theme/app_spacing.dart';
import '../../../../core/money/money.dart';
import '../../../../core/money/money_input_formatter.dart';
import '../../data/shopping_list_spreadsheet.dart';
import '../view_models/shopping_lists_view_model.dart';

class ImportListSheet extends StatefulWidget {
  const ImportListSheet({required this.imported, super.key});

  final ImportedShoppingList imported;

  @override
  State<ImportListSheet> createState() => _ImportListSheetState();
}

class _ImportListSheetState extends State<ImportListSheet> {
  late final TextEditingController _name;
  late final TextEditingController _budget;

  @override
  void initState() {
    super.initState();
    final viewModel = context.read<ShoppingListsViewModel>();
    final initialName = widget.imported.suggestedName ?? '';
    final budgetCents = widget.imported.suggestedBudgetCents;
    final initialBudget = budgetCents == null
        ? ''
        : formatMoneyCents(budgetCents).replaceFirst('R\$ ', '');
    viewModel.setDraftName(initialName);
    viewModel.setDraftBudget(initialBudget);
    _name = TextEditingController(text: initialName);
    _budget = TextEditingController(text: initialBudget);
  }

  @override
  void dispose() {
    _name.dispose();
    _budget.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    final saved = await context
        .read<ShoppingListsViewModel>()
        .saveImportedList(widget.imported.items);
    if (saved && mounted) Navigator.of(context).pop(true);
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final viewModel = context.watch<ShoppingListsViewModel>();
    final items = widget.imported.items;
    final ignored = widget.imported.ignoredQuantities;
    return PopScope(
      canPop: !viewModel.isSaving,
      child: SafeArea(
        top: false,
        child: Padding(
          padding: EdgeInsets.only(
            bottom: MediaQuery.viewInsetsOf(context).bottom,
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Flexible(
                child: SingleChildScrollView(
                  padding: const EdgeInsets.all(AppSpacing.medium),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Text(
                        'Importar lista',
                        style: theme.textTheme.titleLarge,
                      ),
                      const SizedBox(height: AppSpacing.medium),
                      TextField(
                        key: const ValueKey('import-list-name'),
                        controller: _name,
                        autofocus: _name.text.isEmpty,
                        enabled: !viewModel.isSaving,
                        textCapitalization: TextCapitalization.sentences,
                        textInputAction: TextInputAction.next,
                        onChanged: viewModel.setDraftName,
                        decoration: InputDecoration(
                          labelText: 'Nome da lista',
                          hintText: 'Ex.: Compra do mês',
                          errorText: viewModel.nameError,
                          errorMaxLines: 3,
                        ),
                      ),
                      const SizedBox(height: AppSpacing.medium),
                      TextField(
                        key: const ValueKey('import-list-budget'),
                        controller: _budget,
                        enabled: !viewModel.isSaving,
                        keyboardType: const TextInputType.numberWithOptions(
                          decimal: true,
                        ),
                        inputFormatters: const [DecimalDotToCommaFormatter()],
                        textInputAction: TextInputAction.done,
                        onChanged: viewModel.setDraftBudget,
                        onSubmitted: (_) => _submit(),
                        decoration: InputDecoration(
                          labelText: 'Orçamento (opcional)',
                          hintText: 'Ex.: 250,00',
                          prefixText: 'R\$ ',
                          errorText: viewModel.budgetError,
                          errorMaxLines: 3,
                        ),
                      ),
                      const SizedBox(height: AppSpacing.medium),
                      Text(
                        items.length == 1
                            ? '1 produto encontrado'
                            : '${items.length} produtos encontrados',
                        style: theme.textTheme.titleSmall,
                      ),
                      if (ignored > 0) ...[
                        const SizedBox(height: AppSpacing.small),
                        Text(
                          ignored == 1
                              ? '1 quantidade inválida foi ignorada.'
                              : '$ignored quantidades inválidas foram ignoradas.',
                          style: theme.textTheme.bodySmall?.copyWith(
                            color: theme.colorScheme.onSurfaceVariant,
                          ),
                        ),
                      ],
                      const SizedBox(height: AppSpacing.small),
                      const Divider(height: 1),
                      for (final item in items.take(20))
                        ListTile(
                          dense: true,
                          contentPadding: EdgeInsets.zero,
                          title: Text(item.name),
                          trailing: item.plannedQuantity == null
                              ? null
                              : Text('Qtd: ${item.plannedQuantity}'),
                        ),
                      if (items.length > 20)
                        Padding(
                          padding: const EdgeInsets.only(top: AppSpacing.small),
                          child: Text(
                            '… e mais ${items.length - 20} produto(s).',
                            style: theme.textTheme.bodySmall?.copyWith(
                              color: theme.colorScheme.onSurfaceVariant,
                            ),
                          ),
                        ),
                      if (viewModel.isSaving) ...[
                        const SizedBox(height: AppSpacing.medium),
                        const LinearProgressIndicator(
                          semanticsLabel: 'Importando lista',
                        ),
                      ],
                      if (viewModel.saveError != null) ...[
                        const SizedBox(height: AppSpacing.medium),
                        Semantics(
                          liveRegion: true,
                          child: Text(
                            viewModel.saveError!,
                            style: TextStyle(color: theme.colorScheme.error),
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
              ),
              Padding(
                padding: const EdgeInsets.all(AppSpacing.medium),
                child: Row(
                  children: [
                    Expanded(
                      child: TextButton(
                        key: const ValueKey('cancel-import'),
                        onPressed: viewModel.isSaving
                            ? null
                            : () => Navigator.pop(context, false),
                        child: const Text('Cancelar'),
                      ),
                    ),
                    const SizedBox(width: AppSpacing.small),
                    Expanded(
                      child: FilledButton(
                        key: const ValueKey('confirm-import'),
                        onPressed: viewModel.isSaving ? null : _submit,
                        child: Text(
                          viewModel.isSaving
                              ? 'Importando…'
                              : 'Importar lista',
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
