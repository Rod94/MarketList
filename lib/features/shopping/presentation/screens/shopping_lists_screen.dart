import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../../../app/theme/app_spacing.dart';
import '../../../history/data/history_spreadsheet_export.dart';
import '../../../history/presentation/history_screen.dart';
import '../../../history/presentation/history_view_model.dart';
import '../../data/shopping_list_spreadsheet.dart';
import '../../data/shopping_list_spreadsheet_io.dart';
import '../../domain/models/shopping_list.dart';
import '../../domain/shopping_repository.dart';
import '../list_budget_input.dart';
import '../view_models/shopping_lists_view_model.dart';
import '../view_models/shopping_items_view_model.dart';
import '../widgets/create_list_sheet.dart';
import '../widgets/import_list_sheet.dart';
import 'scaffold_screen.dart';
import 'shopping_screen.dart';

enum _SpreadsheetMenuAction { importFile, exportTemplate }

class ShoppingListsScreen extends StatelessWidget {
  const ShoppingListsScreen({
    this.pickSpreadsheet = pickAndParseShoppingListSpreadsheet,
    this.exportTemplate = exportShoppingListTemplate,
    super.key,
  });

  final Future<ImportedShoppingList?> Function() pickSpreadsheet;
  final Future<bool> Function(HistorySpreadsheetAction) exportTemplate;

  Future<void> _createList(BuildContext context) async {
    final viewModel = context.read<ShoppingListsViewModel>();
    if (!viewModel.canEditLists) return;
    try {
      final created = await showModalBottomSheet<bool>(
        context: context,
        isScrollControlled: true,
        isDismissible: false,
        enableDrag: false,
        useSafeArea: true,
        backgroundColor: Theme.of(context).colorScheme.surfaceContainer,
        builder: (_) => const CreateListSheet(),
      );
      if (created == true && context.mounted) {
        ScaffoldMessenger.of(context)
          ..hideCurrentSnackBar()
          ..showSnackBar(const SnackBar(content: Text('Lista criada.')));
      }
    } finally {
      viewModel.clearDraft();
    }
  }

  Future<void> _deleteList(BuildContext context, ShoppingList list) async {
    final viewModel = context.read<ShoppingListsViewModel>();
    if (!viewModel.canEditLists) return;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        scrollable: true,
        title: Text('Excluir “${list.name}”?'),
        content: const Text('Esta lista e seu conteúdo serão excluídos.'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: const Text('Cancelar'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, true),
            child: const Text('Excluir'),
          ),
        ],
      ),
    );
    if (confirmed != true || !context.mounted) return;
    final removed = await viewModel.removeList(list.id);
    if (!context.mounted || viewModel.lastDeleteIgnored) return;
    final message =
        viewModel.deleteError ??
        (removed ? 'Lista excluída.' : 'Esta lista não está mais disponível.');
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(message)));
  }

  Future<void> _openSpreadsheetMenu(BuildContext context) async {
    final viewModel = context.read<ShoppingListsViewModel>();
    if (!viewModel.canEditLists) return;
    final choice = await showModalBottomSheet<_SpreadsheetMenuAction>(
      context: context,
      builder: (sheetContext) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ListTile(
              key: const ValueKey('spreadsheet-import-option'),
              leading: const Icon(Icons.file_upload_outlined),
              title: const Text('Importar planilha (.xlsx)'),
              subtitle: const Text('Cria uma nova lista a partir do Excel'),
              onTap: () => Navigator.pop(
                sheetContext,
                _SpreadsheetMenuAction.importFile,
              ),
            ),
            ListTile(
              key: const ValueKey('spreadsheet-template-option'),
              leading: const Icon(Icons.table_view_outlined),
              title: const Text('Planilha modelo (.xlsx)'),
              subtitle: const Text('Salvar ou compartilhar modelo pronto'),
              onTap: () => Navigator.pop(
                sheetContext,
                _SpreadsheetMenuAction.exportTemplate,
              ),
            ),
          ],
        ),
      ),
    );
    if (!context.mounted || choice == null) return;
    switch (choice) {
      case _SpreadsheetMenuAction.importFile:
        await _importSpreadsheet(context);
      case _SpreadsheetMenuAction.exportTemplate:
        await _exportTemplate(context);
    }
  }

  Future<void> _importSpreadsheet(BuildContext context) async {
    final viewModel = context.read<ShoppingListsViewModel>();
    if (!viewModel.canEditLists) return;
    ImportedShoppingList? parsed;
    try {
      parsed = await pickSpreadsheet();
    } on SpreadsheetImportException catch (error) {
      if (context.mounted) _showMessage(context, error.message);
      return;
    } catch (_) {
      if (context.mounted) {
        _showMessage(
          context,
          'Não foi possível ler a planilha. Verifique se o arquivo está no formato .xlsx.',
        );
      }
      return;
    }
    if (!context.mounted || parsed == null) return;

    try {
      final imported = await showModalBottomSheet<bool>(
        context: context,
        isScrollControlled: true,
        isDismissible: false,
        enableDrag: false,
        useSafeArea: true,
        backgroundColor: Theme.of(context).colorScheme.surfaceContainer,
        builder: (_) => ImportListSheet(imported: parsed!),
      );
      if (imported == true && context.mounted) {
        _showMessage(context, 'Lista importada.');
      }
    } finally {
      viewModel.clearDraft();
    }
  }

  Future<void> _exportTemplate(BuildContext context) async {
    final action = await showModalBottomSheet<HistorySpreadsheetAction>(
      context: context,
      builder: (sheetContext) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ListTile(
              leading: const Icon(Icons.save_alt),
              title: const Text('Salvar arquivo'),
              onTap: () =>
                  Navigator.pop(sheetContext, HistorySpreadsheetAction.save),
            ),
            ListTile(
              leading: const Icon(Icons.share_outlined),
              title: const Text('Compartilhar arquivo'),
              onTap: () =>
                  Navigator.pop(sheetContext, HistorySpreadsheetAction.share),
            ),
          ],
        ),
      ),
    );
    if (!context.mounted || action == null) return;
    try {
      final completed = await exportTemplate(action);
      if (context.mounted &&
          completed &&
          action == HistorySpreadsheetAction.save) {
        _showMessage(context, 'Planilha modelo salva.');
      }
    } catch (_) {
      if (context.mounted) {
        _showMessage(
          context,
          'Não foi possível exportar a planilha modelo. Tente novamente.',
        );
      }
    }
  }

  void _showMessage(BuildContext context, String message) {
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(message)));
  }

  @override
  Widget build(BuildContext context) {
    final viewModel = context.watch<ShoppingListsViewModel>();
    final labels = MaterialLocalizations.of(context);
    return Scaffold(
      appBar: AppBar(
        title: const Text('Minhas listas'),
        actions: [
          IconButton(
            key: const ValueKey('spreadsheet-menu-button'),
            tooltip: 'Planilha Excel',
            onPressed: viewModel.canEditLists
                ? () => _openSpreadsheetMenu(context)
                : null,
            icon: const Icon(Icons.upload_file_outlined),
          ),
          IconButton(
            tooltip: 'Histórico',
            onPressed: () => Navigator.of(context).push(
              MaterialPageRoute<void>(
                builder: (_) => ChangeNotifierProvider(
                  create: (_) =>
                      HistoryViewModel(context.read<ShoppingRepository>())
                        ..load(),
                  child: const HistoryScreen(),
                ),
              ),
            ),
            icon: const Icon(Icons.history),
          ),
          IconButton(
            tooltip: 'Atualizar listas',
            onPressed: viewModel.isBusy ? null : viewModel.load,
            icon: const Icon(Icons.refresh),
          ),
          IconButton(
            tooltip: 'Aparência',
            onPressed: () => Navigator.of(context).push(
              MaterialPageRoute<void>(builder: (_) => const ScaffoldScreen()),
            ),
            icon: const Icon(Icons.palette_outlined),
          ),
        ],
      ),
      body: SafeArea(
        bottom: false,
        child: Column(
          children: [
            if (viewModel.isLoading)
              const LinearProgressIndicator(
                semanticsLabel: 'Carregando listas',
              ),
            if (viewModel.loadError != null)
              Padding(
                padding: const EdgeInsets.all(AppSpacing.medium),
                child: Column(
                  children: [
                    Semantics(
                      liveRegion: true,
                      child: Text(viewModel.loadError!),
                    ),
                    TextButton(
                      onPressed: viewModel.isBusy ? null : viewModel.load,
                      child: const Text('Tentar novamente'),
                    ),
                  ],
                ),
              ),
            Expanded(
              child: viewModel.lists.isEmpty
                  ? Center(
                      child: Padding(
                        padding: const EdgeInsets.all(AppSpacing.medium),
                        child: Text(
                          viewModel.isLoading
                              ? 'Carregando listas…'
                              : viewModel.hasLoaded &&
                                    viewModel.loadError == null
                              ? 'Nenhuma lista em andamento.'
                              : '',
                          textAlign: TextAlign.center,
                        ),
                      ),
                    )
                  : ListView.separated(
                      padding: const EdgeInsets.symmetric(
                        vertical: AppSpacing.small,
                      ),
                      itemCount: viewModel.lists.length,
                      separatorBuilder: (_, _) => const Divider(height: 1),
                      itemBuilder: (context, index) {
                        final list = viewModel.lists[index];
                        final local = list.createdAt.toLocal();
                        final date = labels.formatCompactDate(local);
                        final time = labels.formatTimeOfDay(
                          TimeOfDay.fromDateTime(local),
                          alwaysUse24HourFormat: true,
                        );
                        return ListTile(
                          onTap: viewModel.canEditLists
                              ? () async {
                                  await Navigator.of(context).push(
                                    MaterialPageRoute<void>(
                                      builder: (_) => ChangeNotifierProvider(
                                        create: (_) => ShoppingItemsViewModel(
                                          context.read<ShoppingRepository>(),
                                          list,
                                        )..load(),
                                        child: const ShoppingScreen(),
                                      ),
                                    ),
                                  );
                                  if (context.mounted) await viewModel.load();
                                }
                              : null,
                          title: Text(list.name),
                          subtitle: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              const Text('Em andamento'),
                              Text('Criada em $date às $time'),
                              if (list.budgetCents != null)
                                Text(
                                  'Orçamento: ${formatListBudget(list.budgetCents!)}',
                                ),
                            ],
                          ),
                          trailing: viewModel.removingId == list.id
                              ? const SizedBox.square(
                                  dimension: 24,
                                  child: CircularProgressIndicator(
                                    strokeWidth: 2,
                                    semanticsLabel: 'Excluindo lista',
                                  ),
                                )
                              : IconButton(
                                  tooltip: 'Excluir lista ${list.name}',
                                  onPressed: viewModel.canEditLists
                                      ? () => _deleteList(context, list)
                                      : null,
                                  icon: const Icon(Icons.delete_outline),
                                ),
                        );
                      },
                    ),
            ),
          ],
        ),
      ),
      bottomNavigationBar: SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.all(AppSpacing.medium),
          child: FilledButton.icon(
            onPressed: viewModel.canEditLists
                ? () => _createList(context)
                : null,
            icon: const Icon(Icons.playlist_add),
            label: const Text('Nova lista'),
          ),
        ),
      ),
    );
  }
}
