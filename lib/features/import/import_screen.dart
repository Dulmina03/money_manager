// lib/features/import/import_screen.dart
//
// Full import workflow:
//   Step 1 – Select file (CSV or JSON)
//   Step 2 – Preview detected rows with any parse errors
//   Step 3 – Confirm & import
//   Step 4 – Summary

import 'package:file_picker/file_picker.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/theme/app_colors.dart';
import '../../core/theme/app_spacing.dart';
import '../../shared/widgets/app_card.dart';
import '../../shared/widgets/primary_button.dart';
import 'import_models.dart';
import 'import_service.dart';

enum _Step { pick, importing, summary }

class ImportScreen extends ConsumerStatefulWidget {
  const ImportScreen({super.key});

  @override
  ConsumerState<ImportScreen> createState() => _ImportScreenState();
}

class _ImportScreenState extends ConsumerState<ImportScreen> {
  _Step _step = _Step.pick;
  String? _filePath;
  String? _fileError;
  ImportResult? _result;
  String? _importError;

  // ── File picking ───────────────────────────────────────────────────────────

  Future<void> _pickFile() async {
    setState(() {
      _fileError = null;
      _importError = null;
      _result = null;
    });

    List<PlatformFile> picked;
    try {
      picked = await FilePicker.pickFiles(
        type: FileType.custom,
        allowedExtensions: const ['csv', 'json'],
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

    setState(() => _filePath = path);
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
            'Only Sri Lankan Rupees (LKR) are supported. '
            'Remove or update the Currency column and try again.';
        _step = _Step.pick;
      });
    } on ImportValidationException catch (e) {
      setState(() {
        _importError = e.message;
        _step = _Step.pick;
      });
    } catch (e) {
      setState(() {
        _importError = 'Import failed: $e';
        _step = _Step.pick;
      });
    }
  }

  void _reset() {
    setState(() {
      _step = _Step.pick;
      _filePath = null;
      _fileError = null;
      _importError = null;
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
        _Step.importing => _buildImportingStep(),
        _Step.summary => _buildSummaryStep(context),
      },
    );
  }

  // ── Step 1: pick ──────────────────────────────────────────────────────────

  Widget _buildPickStep(BuildContext context) {
    final filename = _filePath?.split('/').last;
    return ListView(
      padding: const EdgeInsets.all(AppSpacing.lg),
      children: [
        // Instructions card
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
                'CSV — must have columns: Date, Type, Amount.\n'
                'Optional: Time, Currency, Category, Title, Note.\n\n'
                'JSON — app backup export or a list of transaction objects.\n\n'
                'All amounts must be in Sri Lankan Rupees (LKR).\n'
                'Duplicate transactions are automatically skipped.',
              ),
            ],
          ),
        ),

        const SizedBox(height: AppSpacing.xl),

        // File picker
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
                onPressed: _pickFile,
                icon: const Icon(Icons.attach_file),
                label: const Text('Choose CSV or JSON file'),
              ),
              if (filename != null) ...[
                const SizedBox(height: AppSpacing.sm),
                Row(
                  children: [
                    const Icon(
                      Icons.check_circle_outline,
                      color: Colors.green,
                      size: 16,
                    ),
                    const SizedBox(width: AppSpacing.xs),
                    Flexible(
                      child: Text(
                        filename,
                        style: Theme.of(context).textTheme.bodyMedium,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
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

        // Error from last import attempt
        if (_importError != null) ...[
          const SizedBox(height: AppSpacing.md),
          AppCard(
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Icon(Icons.error_outline, color: AppColors.error, size: 20),
                const SizedBox(width: AppSpacing.sm),
                Flexible(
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

        const SizedBox(height: AppSpacing.xxl),

        PrimaryButton(
          label: 'Import File',
          onPressed: _filePath == null ? null : _startImport,
        ),
      ],
    );
  }

  // ── Step 2: importing ─────────────────────────────────────────────────────

  Widget _buildImportingStep() {
    return const Center(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          CircularProgressIndicator(),
          SizedBox(height: AppSpacing.lg),
          Text('Importing transactions…'),
        ],
      ),
    );
  }

  // ── Step 3: summary ───────────────────────────────────────────────────────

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
                        : AppColors.textSecondary,
                  ),
                  const SizedBox(width: AppSpacing.sm),
                  Text(
                    'Import complete',
                    style: Theme.of(context).textTheme.titleSmall,
                  ),
                ],
              ),
              const SizedBox(height: AppSpacing.md),
              _SummaryRow(label: 'Imported', value: '${r.importedCount}'),
              _SummaryRow(
                label: 'Duplicates skipped',
                value: '${r.duplicateCount}',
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

        // Per-row errors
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
