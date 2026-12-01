// lib/features/import/import_screen.dart
//
// Full import workflow:
//   Step 1 – Select file (XLSX, CSV, or JSON)
//   Step 2 – Preview parsed rows and totals
//   Step 3 – Importing indicator
//   Step 4 – Summary

import 'package:file_picker/file_picker.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/theme/app_colors.dart';
import '../../core/theme/app_spacing.dart';
import '../../shared/widgets/app_card.dart';
import '../../shared/widgets/primary_button.dart';
import 'import_models.dart';
import 'import_service.dart';

enum _Step { pick, preview, importing, summary }

class ImportScreen extends ConsumerStatefulWidget {
  const ImportScreen({super.key});

  @override
  ConsumerState<ImportScreen> createState() => _ImportScreenState();
}

class _ImportScreenState extends ConsumerState<ImportScreen> {
  _Step _step = _Step.pick;
  String? _filePath;
  String? _fileError;
  ImportPreview? _preview;
  ImportResult? _result;
  String? _importError;
  bool _loadingPreview = false;

  // ── File picking ───────────────────────────────────────────────────────────

  Future<void> _pickFile() async {
    setState(() {
      _fileError = null;
      _importError = null;
      _preview = null;
      _result = null;
    });

    List<PlatformFile> picked;
    try {
      picked = await FilePicker.pickFiles(
        type: FileType.custom,
        allowedExtensions: const ['xlsx', 'csv', 'json'],
      );
    } catch (e) {
      setState(() => _fileError = 'Could not open file picker: $e');
      return;
    }

    if (picked.isEmpty) return; // cancelled

    final path = picked.single.path;
    if (path == null) {
      setState(() => _fileError = 'File path unavailable on this platform.');
      return;
    }

    setState(() {
      _filePath = path;
      _loadingPreview = true;
    });

    try {
      final service = ref.read(importServiceProvider);
      final preview = await service.previewFile(path);
      setState(() {
        _preview = preview;
        _step = _Step.preview;
        _loadingPreview = false;
      });
    } on ForeignCurrencyException catch (e) {
      setState(() {
        _fileError =
            'File contains non-LKR currency: "${e.currency}". Only LKR is supported.';
        _loadingPreview = false;
      });
    } catch (e) {
      setState(() {
        _fileError = 'Could not preview file: $e';
        _loadingPreview = false;
      });
    }
  }

  // ── Import ─────────────────────────────────────────────────────────────────

  Future<void> _startImport() async {
    if (_filePath == null) return;

    setState(() {
      _step = _Step.importing;
      _importError = null;
    });

    try {
      final service = ref.read(importServiceProvider);
      final result = await service.importFile(_filePath!);
      setState(() {
        _result = result;
        _step = _Step.summary;
      });
    } on ForeignCurrencyException catch (e) {
      setState(() {
        _importError =
            'This file contains a non-LKR currency (${e.currency}).\n'
            'Only Sri Lankan Rupees (LKR) are supported.';
        _step = _Step.preview;
      });
    } on ImportValidationException catch (e) {
      setState(() {
        _importError = e.message;
        _step = _Step.preview;
      });
    } catch (e) {
      setState(() {
        _importError = 'Import failed: $e';
        _step = _Step.preview;
      });
    }
  }

  void _reset() {
    setState(() {
      _step = _Step.pick;
      _filePath = null;
      _fileError = null;
      _importError = null;
      _preview = null;
      _result = null;
    });
  }

  // ── Build ──────────────────────────────────────────────────────────────────

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Import Transactions'),
        leading: BackButton(onPressed: () => context.pop()),
      ),
      body: switch (_step) {
        _Step.pick => _buildPickStep(context),
        _Step.preview => _buildPreviewStep(context),
        _Step.importing => _buildImportingStep(),
        _Step.summary => _buildSummaryStep(context),
      },
    );
  }

  // ── Step 1: pick ──────────────────────────────────────────────────────────

  Widget _buildPickStep(BuildContext context) {
    return ListView(
      padding: const EdgeInsets.all(AppSpacing.lg),
      children: [
        AppCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Icon(Icons.info_outline, color: AppColors.primary, size: 20),
                  const SizedBox(width: AppSpacing.sm),
                  Text(
                    'Supported formats',
                    style: Theme.of(context).textTheme.titleSmall,
                  ),
                ],
              ),
              const SizedBox(height: AppSpacing.sm),
              const Text(
                '• Excel (.xlsx) — "Money Manager" sheet with Date, Category, Amount, etc.\n'
                '• CSV (.csv) — with Date, Type, Amount columns.\n'
                '• JSON (.json) — app backup export or transaction list.\n\n'
                'Currency requirement: Sri Lankan Rupees (LKR) only.\n'
                'Existing data & duplicate imports are safely preserved.',
              ),
            ],
          ),
        ),
        const SizedBox(height: AppSpacing.xl),
        AppCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Select file',
                style: Theme.of(context).textTheme.titleSmall,
              ),
              const SizedBox(height: AppSpacing.md),
              OutlinedButton.icon(
                onPressed: _loadingPreview ? null : _pickFile,
                icon: const Icon(Icons.attach_file),
                label: const Text('Choose Excel, CSV or JSON file'),
              ),
              if (_loadingPreview) ...[
                const SizedBox(height: AppSpacing.md),
                const Row(
                  children: [
                    SizedBox(
                      width: 16,
                      height: 16,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    ),
                    SizedBox(width: AppSpacing.sm),
                    Text('Reading and parsing file preview...'),
                  ],
                ),
              ],
              if (_fileError != null) ...[
                const SizedBox(height: AppSpacing.sm),
                Text(
                  _fileError!,
                  style: Theme.of(context).textTheme.bodySmall
                      ?.copyWith(color: AppColors.error),
                ),
              ],
            ],
          ),
        ),
      ],
    );
  }

  // ── Step 2: preview ───────────────────────────────────────────────────────

  Widget _buildPreviewStep(BuildContext context) {
    final preview = _preview!;
    final filename = _filePath?.split('/').last ?? 'Selected file';
    final dateFmt = DateFormat('d MMM yyyy');

    return ListView(
      padding: const EdgeInsets.all(AppSpacing.lg),
      children: [
        AppCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Icon(
                    Icons.description_outlined,
                    color: AppColors.primary,
                    size: 20,
                  ),
                  const SizedBox(width: AppSpacing.sm),
                  Expanded(
                    child: Text(
                      filename,
                      style: Theme.of(context).textTheme.titleSmall,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                ],
              ),
              if (preview.sheetName != null) ...[
                const SizedBox(height: AppSpacing.xs),
                Text(
                  'Sheet: ${preview.sheetName}',
                  style: Theme.of(context).textTheme.bodySmall
                      ?.copyWith(color: context.appColors.textSecondary),
                ),
              ],
              const Divider(height: 24),
              _SummaryRow(label: 'Total Rows', value: '${preview.totalRows}'),
              _SummaryRow(
                label: 'Expenses',
                value:
                    '${preview.expenseCount} (${preview.totalExpenseAmount.format()})',
              ),
              _SummaryRow(
                label: 'Income',
                value:
                    '${preview.incomeCount} (${preview.totalIncomeAmount.format()})',
              ),
              if (preview.earliestDate != null && preview.latestDate != null)
                _SummaryRow(
                  label: 'Date Range',
                  value:
                      '${dateFmt.format(preview.earliestDate!)} – ${dateFmt.format(preview.latestDate!)}',
                ),
            ],
          ),
        ),
        const SizedBox(height: AppSpacing.lg),
        Text(
          'Category Breakdown',
          style: Theme.of(context).textTheme.titleSmall,
        ),
        const SizedBox(height: AppSpacing.sm),
        AppCard(
          child: Column(
            children: [
              for (final cat in preview.categorySummaries)
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 4),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text('${cat.name} (${cat.count})'),
                      Text(
                        cat.totalAmount.format(),
                        style: const TextStyle(fontWeight: FontWeight.w600),
                      ),
                    ],
                  ),
                ),
            ],
          ),
        ),
        if (_importError != null) ...[
          const SizedBox(height: AppSpacing.md),
          AppCard(
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Icon(Icons.error_outline, color: AppColors.error, size: 20),
                const SizedBox(width: AppSpacing.sm),
                Expanded(
                  child: Text(
                    _importError!,
                    style: Theme.of(context).textTheme.bodySmall
                        ?.copyWith(color: AppColors.error),
                  ),
                ),
              ],
            ),
          ),
        ],
        const SizedBox(height: AppSpacing.xl),
        PrimaryButton(
          label: 'Confirm & Import (${preview.totalRows} transactions)',
          onPressed: _startImport,
        ),
        const SizedBox(height: AppSpacing.md),
        OutlinedButton(
          onPressed: _reset,
          child: const Text('Choose a different file'),
        ),
      ],
    );
  }

  // ── Step 3: importing ─────────────────────────────────────────────────────

  Widget _buildImportingStep() {
    return const Center(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          CircularProgressIndicator(),
          SizedBox(height: AppSpacing.lg),
          Text('Importing transactions into database…'),
        ],
      ),
    );
  }

  // ── Step 4: summary ───────────────────────────────────────────────────────

  Widget _buildSummaryStep(BuildContext context) {
    final r = _result!;
    return ListView(
      padding: const EdgeInsets.all(AppSpacing.lg),
      children: [
        AppCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Icon(
                    r.importedCount > 0
                        ? Icons.check_circle_outline
                        : Icons.info_outline,
                    color: r.importedCount > 0
                        ? Colors.green
                        : context.appColors.textSecondary,
                  ),
                  const SizedBox(width: AppSpacing.sm),
                  Text(
                    'Import complete',
                    style: Theme.of(context).textTheme.titleSmall,
                  ),
                ],
              ),
              const SizedBox(height: AppSpacing.md),
              _SummaryRow(
                label: 'Transactions Imported',
                value: '${r.importedCount}',
              ),
              _SummaryRow(
                label: 'Duplicates Skipped',
                value: '${r.duplicateCount}',
              ),
              if (r.totalExpenseAmount != null)
                _SummaryRow(
                  label: 'Total Expenses',
                  value: r.totalExpenseAmount!.format(),
                ),
              if (r.totalIncomeAmount != null && !r.totalIncomeAmount!.isZero)
                _SummaryRow(
                  label: 'Total Income',
                  value: r.totalIncomeAmount!.format(),
                ),
              if (r.hasErrors)
                _SummaryRow(
                  label: 'Rows with errors',
                  value: '${r.errors.length}',
                  valueColor: AppColors.error,
                ),
            ],
          ),
        ),
        if (r.categorySummaries.isNotEmpty) ...[
          const SizedBox(height: AppSpacing.lg),
          Text(
            'Imported by Category',
            style: Theme.of(context).textTheme.titleSmall,
          ),
          const SizedBox(height: AppSpacing.sm),
          AppCard(
            child: Column(
              children: [
                for (final cat in r.categorySummaries)
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: 4),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Text('${cat.name} (${cat.count})'),
                        Text(
                          cat.totalAmount.format(),
                          style: const TextStyle(fontWeight: FontWeight.w600),
                        ),
                      ],
                    ),
                  ),
              ],
            ),
          ),
        ],
        if (r.hasErrors) ...[
          const SizedBox(height: AppSpacing.lg),
          Text('Row errors', style: Theme.of(context).textTheme.titleSmall),
          const SizedBox(height: AppSpacing.sm),
          AppCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: r.errors
                  .map(
                    (e) => Padding(
                      padding: const EdgeInsets.symmetric(vertical: 2),
                      child: Text(
                        e,
                        style: Theme.of(context).textTheme.bodySmall
                            ?.copyWith(color: AppColors.error),
                      ),
                    ),
                  )
                  .toList(),
            ),
          ),
        ],
        const SizedBox(height: AppSpacing.xxl),
        PrimaryButton(label: 'Import another file', onPressed: _reset),
        const SizedBox(height: AppSpacing.md),
        OutlinedButton(
          onPressed: () => context.pop(),
          child: const Text('Back to Settings'),
        ),
      ],
    );
  }
}

class _SummaryRow extends StatelessWidget {
  const _SummaryRow({
    required this.label,
    required this.value,
    this.valueColor,
  });

  final String label;
  final String value;
  final Color? valueColor;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(label, style: Theme.of(context).textTheme.bodyMedium),
          Text(
            value,
            style: Theme.of(context).textTheme.bodyMedium
                ?.copyWith(fontWeight: FontWeight.bold, color: valueColor),
          ),
        ],
      ),
    );
  }
}
