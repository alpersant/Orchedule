import 'package:file_selector/file_selector.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../teams/presentation/teams_controller.dart';
import '../domain/import_kind.dart';
import '../domain/import_models.dart';
import 'import_providers.dart';

/// Guided CSV import: choose data, copy the template, pick a file, review errors, confirm.
class ImportPage extends ConsumerStatefulWidget {
  const ImportPage({this.initialKind = ImportKind.teams, super.key});

  final ImportKind initialKind;

  @override
  ConsumerState<ImportPage> createState() => _ImportPageState();
}

class _ImportPageState extends ConsumerState<ImportPage> {
  @override
  void initState() {
    super.initState();
    _selectInitialKind();
  }

  @override
  void didUpdateWidget(covariant ImportPage oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.initialKind != widget.initialKind) {
      _selectInitialKind();
    }
  }

  void _selectInitialKind() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) {
        ref.read(importControllerProvider.notifier).selectKind(widget.initialKind);
      }
    });
  }

  Future<void> _pickFile() async {
    const group = XTypeGroup(
      label: 'CSV',
      extensions: <String>['csv'],
      mimeTypes: <String>['text/csv'],
      uniformTypeIdentifiers: <String>['public.comma-separated-values-text'],
    );
    final file = await openFile(acceptedTypeGroups: const <XTypeGroup>[group]);
    if (file == null || !mounted) {
      return;
    }
    final size = await file.length();
    if (!mounted) {
      return;
    }
    await ref.read(importControllerProvider.notifier).loadFile(
          name: file.name,
          size: size,
          read: file.readAsBytes,
        );
  }

  Future<void> _copyTemplate(ImportKind kind) async {
    await Clipboard.setData(ClipboardData(text: kind.templateCsv));
    if (!mounted) {
      return;
    }
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('Plantilla copiada. Pégala en un editor y guárdala como CSV (UTF-8).')),
    );
  }

  Future<void> _confirm(ImportState state) async {
    final preview = state.preview;
    if (preview == null) {
      return;
    }
    final replacing = preview.rows.where((row) => row.replacing).length;
    final extra = replacing > 0 ? '\n\nSe sustituirán las preferencias de $replacing equipos.' : '';
    final accepted = await showDialog<bool>(
      context: context,
      builder: (dialogContext) {
        return AlertDialog(
          title: const Text('Confirmar importación'),
          content: Text('Se guardarán ${preview.count} registros en "${state.kind.title}". '
              'Si algo falla no se guardará nada.$extra'),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(dialogContext).pop(false),
              child: const Text('Cancelar'),
            ),
            FilledButton(
              onPressed: () => Navigator.of(dialogContext).pop(true),
              child: const Text('Importar'),
            ),
          ],
        );
      },
    );
    if (accepted == true && mounted) {
      await ref.read(importControllerProvider.notifier).confirm();
    }
  }

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(importControllerProvider);
    final controller = ref.read(importControllerProvider.notifier);

    // Teams are cached by their list provider; drop the cache after a successful import.
    ref.listen<ImportState>(importControllerProvider, (previous, next) {
      if (previous?.result == null && next.result != null && next.kind == ImportKind.teams) {
        ref.invalidate(teamsProvider);
      }
    });

    return Scaffold(
      appBar: AppBar(title: const Text('Importar datos')),
      body: Align(
        alignment: Alignment.topCenter,
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 840),
          child: ListView(
            padding: const EdgeInsets.all(16),
            children: [
              if (state.error != null) _ErrorBanner(message: state.error!),
              _Section(
                number: 1,
                title: 'Qué quieres importar',
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: [
                        for (final kind in ImportKind.values)
                          ChoiceChip(
                            label: Text(kind.title),
                            selected: kind == state.kind,
                            onSelected: state.busy ? null : (_) => controller.selectKind(kind),
                          ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    Text(state.kind.description),
                  ],
                ),
              ),
              if (state.result != null)
                _ResultCard(kind: state.kind, result: state.result!, onAnother: controller.reset)
              else ...[
                if (state.kind.needsTarget)
                  _Section(
                    number: 2,
                    title: state.kind.targetLabel!,
                    child: _TargetSelector(state: state, onChanged: controller.setTarget),
                  ),
                _Section(
                  number: state.kind.needsTarget ? 3 : 2,
                  title: 'Plantilla',
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(state.kind.formatHint),
                      const SizedBox(height: 8),
                      Container(
                        width: double.infinity,
                        padding: const EdgeInsets.all(12),
                        decoration: BoxDecoration(
                          color: Theme.of(context).colorScheme.surfaceContainerHighest,
                          borderRadius: BorderRadius.circular(8),
                        ),
                        child: SingleChildScrollView(
                          scrollDirection: Axis.horizontal,
                          child: SelectableText(
                            state.kind.templateCsv,
                            style: const TextStyle(fontFamily: 'monospace', fontSize: 12),
                          ),
                        ),
                      ),
                      const SizedBox(height: 8),
                      OutlinedButton.icon(
                        onPressed: () => _copyTemplate(state.kind),
                        icon: const Icon(Icons.copy_outlined),
                        label: const Text('Copiar plantilla'),
                      ),
                    ],
                  ),
                ),
                _Section(
                  number: state.kind.needsTarget ? 4 : 3,
                  title: 'Archivo CSV',
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      OutlinedButton.icon(
                        onPressed: state.busy ? null : _pickFile,
                        icon: const Icon(Icons.upload_file_outlined),
                        label: const Text('Seleccionar archivo CSV'),
                      ),
                      if (state.fileName != null) ...[
                        const SizedBox(height: 8),
                        Text('${state.fileName} (${_formatSize(state.fileSize ?? 0)})'),
                      ],
                      if (state.kind.supportsReplace)
                        SwitchListTile(
                          contentPadding: EdgeInsets.zero,
                          title: const Text('Sustituir preferencias existentes'),
                          subtitle: const Text(
                            'Si está desactivado, los equipos que ya tienen preferencias se marcan como error.',
                          ),
                          value: state.replaceExisting,
                          onChanged: state.busy ? null : controller.setReplaceExisting,
                        ),
                    ],
                  ),
                ),
                _Section(
                  number: state.kind.needsTarget ? 5 : 4,
                  title: 'Revisar y confirmar',
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      FilledButton.icon(
                        onPressed: state.canPreview ? controller.preview : null,
                        icon: state.busy && state.preview == null
                            ? const SizedBox(
                                width: 16,
                                height: 16,
                                child: CircularProgressIndicator(strokeWidth: 2),
                              )
                            : const Icon(Icons.fact_check_outlined),
                        label: const Text('Revisar archivo'),
                      ),
                      if (state.preview != null) ...[
                        const SizedBox(height: 16),
                        _PreviewPanel(key: ValueKey(state.preview!.sha256), preview: state.preview!),
                        const SizedBox(height: 16),
                        FilledButton.icon(
                          onPressed: state.canConfirm ? () => _confirm(state) : null,
                          icon: state.busy
                              ? const SizedBox(
                                  width: 16,
                                  height: 16,
                                  child: CircularProgressIndicator(strokeWidth: 2),
                                )
                              : const Icon(Icons.check),
                          label: Text('Importar ${state.preview!.count} registros'),
                        ),
                        if (!state.preview!.valid)
                          const Padding(
                            padding: EdgeInsets.only(top: 8),
                            child: Text('Corrige el archivo y vuelve a revisarlo para poder importar.'),
                          ),
                      ],
                    ],
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }

  String _formatSize(int bytes) {
    if (bytes < 1024) {
      return '$bytes B';
    }
    return '${(bytes / 1024).toStringAsFixed(1)} KiB';
  }
}

class _Section extends StatelessWidget {
  const _Section({required this.number, required this.title, required this.child});

  final int number;
  final String title;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return Card(
      margin: const EdgeInsets.only(bottom: 12),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('$number. $title', style: Theme.of(context).textTheme.titleMedium),
            const SizedBox(height: 12),
            child,
          ],
        ),
      ),
    );
  }
}

class _TargetSelector extends StatelessWidget {
  const _TargetSelector({required this.state, required this.onChanged});

  final ImportState state;
  final ValueChanged<String?> onChanged;

  @override
  Widget build(BuildContext context) {
    if (state.targetsLoading) {
      return const LinearProgressIndicator();
    }
    if (state.targets.isEmpty) {
      return Text(state.kind.targetEmpty);
    }
    return DropdownButtonFormField<String>(
      key: ValueKey('${state.kind.slug}-${state.targetId}'),
      isExpanded: true,
      initialValue: state.targets.any((t) => t.id == state.targetId) ? state.targetId : null,
      decoration: InputDecoration(labelText: 'Selecciona: ${state.kind.targetLabel!.toLowerCase()}'),
      items: [
        for (final target in state.targets)
          DropdownMenuItem<String>(value: target.id, child: Text(target.name, overflow: TextOverflow.ellipsis)),
      ],
      onChanged: state.busy ? null : onChanged,
    );
  }
}

class _PreviewPanel extends StatefulWidget {
  const _PreviewPanel({required this.preview, super.key});

  final ImportPreview preview;

  @override
  State<_PreviewPanel> createState() => _PreviewPanelState();
}

class _PreviewPanelState extends State<_PreviewPanel> {
  late bool _onlyErrors = !widget.preview.valid;

  @override
  Widget build(BuildContext context) {
    final preview = widget.preview;
    final scheme = Theme.of(context).colorScheme;
    final rows = _onlyErrors ? preview.rows.where((row) => row.hasErrors).toList() : preview.rows;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Icon(
              preview.valid ? Icons.check_circle_outline : Icons.error_outline,
              color: preview.valid ? Colors.green : scheme.error,
            ),
            const SizedBox(width: 8),
            Expanded(
              child: Text(
                preview.valid
                    ? 'El archivo es válido: ${preview.count} registros listos para importar.'
                    : '${preview.errorRows} de ${preview.count} filas tienen errores.',
                style: Theme.of(context).textTheme.titleSmall,
              ),
            ),
          ],
        ),
        if (!preview.valid)
          SwitchListTile(
            contentPadding: EdgeInsets.zero,
            title: const Text('Mostrar solo filas con errores'),
            value: _onlyErrors,
            onChanged: (value) => setState(() => _onlyErrors = value),
          ),
        ListView.builder(
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          itemCount: rows.length,
          itemBuilder: (context, index) {
            final row = rows[index];
            final label = row.label.isEmpty ? '(vacío)' : row.label;
            final ok = !row.hasErrors;
            return ListTile(
              dense: true,
              contentPadding: EdgeInsets.zero,
              leading: Icon(
                ok ? Icons.check_circle_outline : Icons.error_outline,
                color: ok ? Colors.green : scheme.error,
              ),
              title: Text('Línea ${row.line} · $label'),
              subtitle: ok
                  ? (row.replacing ? const Text('Sustituirá las preferencias existentes') : null)
                  : Text(row.errors.join('\n')),
            );
          },
        ),
      ],
    );
  }
}

class _ResultCard extends StatelessWidget {
  const _ResultCard({required this.kind, required this.result, required this.onAnother});

  final ImportKind kind;
  final ImportResult result;
  final VoidCallback onAnother;

  @override
  Widget build(BuildContext context) {
    final text = kind == ImportKind.preferences
        ? 'Preferencias creadas: ${result.created}. Sustituidas: ${result.replaced}.'
        : 'Se han importado ${result.created} registros.';
    return Card(
      margin: const EdgeInsets.only(bottom: 12),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                const Icon(Icons.check_circle, color: Colors.green),
                const SizedBox(width: 8),
                Expanded(child: Text('Importación completada', style: Theme.of(context).textTheme.titleMedium)),
              ],
            ),
            const SizedBox(height: 8),
            Text(text),
            const SizedBox(height: 12),
            OutlinedButton.icon(
              onPressed: onAnother,
              icon: const Icon(Icons.add),
              label: const Text('Importar otro archivo'),
            ),
          ],
        ),
      ),
    );
  }
}

class _ErrorBanner extends StatelessWidget {
  const _ErrorBanner({required this.message});

  final String message;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Card(
      color: scheme.errorContainer,
      margin: const EdgeInsets.only(bottom: 12),
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Row(
          children: [
            Icon(Icons.error_outline, color: scheme.onErrorContainer),
            const SizedBox(width: 8),
            Expanded(child: Text(message, style: TextStyle(color: scheme.onErrorContainer))),
          ],
        ),
      ),
    );
  }
}
