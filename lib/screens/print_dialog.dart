// Vyskakovací okno tisku: položky tiskové fronty (rok + termín), přepínač
// „s řešením“ u každé zvlášť + jeden celkový, volba tiskárny a tisk.
import 'dart:typed_data';

import 'package:flutter/material.dart';

import '../models.dart';
import '../services/pdf_service.dart';
import '../services/printers.dart';
import '../services/storage.dart';
import 'printers_screen.dart';

Future<void> showPrintDialog(BuildContext context) async {
  final catalog = await Catalog.load();
  if (!context.mounted) return;
  await showDialog<void>(context: context, builder: (_) => _PrintDialog(catalog: catalog));
}

class _PrintDialog extends StatefulWidget {
  const _PrintDialog({required this.catalog});
  final Catalog catalog;

  @override
  State<_PrintDialog> createState() => _PrintDialogState();
}

class _PrintDialogState extends State<_PrintDialog> {
  late List<QueueItem> _queue = Store.I.queue;
  late List<SavedPrinter> _printers = Store.I.printers;
  String? _printerId = Store.I.defaultPrinterId;
  bool _busy = false;
  String _status = '';

  bool? get _allSolutions {
    final eligible = _queue.where((q) => widget.catalog.byId(q.testId)?.pdfKey != null).toList();
    if (eligible.isEmpty) return false;
    if (eligible.every((q) => q.withSolution)) return true;
    if (eligible.every((q) => !q.withSolution)) return false;
    return null;
  }

  Future<void> _persist() => Store.I.saveQueue(_queue);

  Future<void> _print() async {
    setState(() {
      _busy = true;
      _status = 'Stahuji PDF…';
    });
    try {
      final parts = <Uint8List>[];
      for (final q in _queue) {
        final t = widget.catalog.byId(q.testId);
        if (t?.pdfTest == null) continue;
        setState(() => _status = 'Stahuji: ${t!.yearLabel} ${t.term}');
        parts.add(await PdfService.fetch(t!.pdfTest!));
        if (q.withSolution && t.pdfKey != null) parts.add(await PdfService.fetch(t.pdfKey!));
      }
      if (parts.isEmpty) throw Exception('Fronta je prázdná.');
      setState(() => _status = 'Připravuji tiskový dokument…');
      final pdf = await PdfService.merge(parts);
      final printer = _printers.where((p) => p.id == _printerId).firstOrNull;
      setState(() => _status = 'Odesílám na ${printer?.name ?? 'systémový tisk'}…');
      await PrinterService.printPdf(printer, pdf, 'Testy (${_queue.length})');
      await Store.I.setDefaultPrinter(_printerId);
      if (!mounted) return;
      final clear = await showDialog<bool>(
        context: context,
        builder: (c) => AlertDialog(
          title: const Text('Odesláno k tisku'),
          content: const Text('Vyprázdnit tiskovou frontu?'),
          actions: [
            TextButton(onPressed: () => Navigator.pop(c, false), child: const Text('Ponechat')),
            FilledButton(onPressed: () => Navigator.pop(c, true), child: const Text('Vyprázdnit')),
          ],
        ),
      );
      if (clear == true) {
        _queue = [];
        await _persist();
      }
      if (mounted) Navigator.pop(context);
    } catch (e) {
      setState(() => _status = 'Chyba: $e');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final all = _allSolutions;
    return AlertDialog(
      title: const Text('Tisk testů'),
      content: SizedBox(
        width: 520,
        child: _queue.isEmpty
            ? const Text('Tisková fronta je prázdná. Testy přidáš tlačítkem „Přidat do tiskové fronty“ u konkrétního roku.')
            : Column(mainAxisSize: MainAxisSize.min, children: [
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  title: const Text('Tisknout s řešením (vše)', style: TextStyle(fontWeight: FontWeight.bold)),
                  subtitle: all == null ? const Text('nastaveno jednotlivě') : null,
                  value: all ?? false,
                  onChanged: _busy
                      ? null
                      : (v) {
                          setState(() {
                            for (final q in _queue) {
                              q.withSolution = v && widget.catalog.byId(q.testId)?.pdfKey != null;
                            }
                          });
                          _persist();
                        },
                ),
                const Divider(),
                Flexible(
                  child: ListView(shrinkWrap: true, children: [
                    for (final q in _queue) _row(q),
                  ]),
                ),
                const Divider(),
                Row(children: [
                  const Icon(Icons.print_outlined),
                  const SizedBox(width: 8),
                  Expanded(
                    child: DropdownButton<String?>(
                      isExpanded: true,
                      value: _printers.any((p) => p.id == _printerId) ? _printerId : null,
                      items: [
                        const DropdownMenuItem<String?>(value: null, child: Text('Systémový dialog tisku')),
                        for (final p in _printers)
                          DropdownMenuItem<String?>(value: p.id, child: Text('${p.name} · ${p.connection}')),
                      ],
                      onChanged: _busy ? null : (v) => setState(() => _printerId = v),
                    ),
                  ),
                  IconButton(
                    tooltip: 'Přidat tiskárnu',
                    icon: const Icon(Icons.add),
                    onPressed: () async {
                      await Navigator.push(context, MaterialPageRoute(builder: (_) => const PrintersScreen()));
                      setState(() => _printers = Store.I.printers);
                    },
                  ),
                ]),
                if (_status.isNotEmpty)
                  Padding(padding: const EdgeInsets.only(top: 8), child: Text(_status)),
                if (_busy) const LinearProgressIndicator(),
              ]),
      ),
      actions: [
        TextButton(onPressed: _busy ? null : () => Navigator.pop(context), child: const Text('Zavřít')),
        if (_queue.isNotEmpty)
          FilledButton.icon(
            onPressed: _busy ? null : _print,
            icon: const Icon(Icons.print),
            label: const Text('Tisknout'),
          ),
      ],
    );
  }

  Widget _row(QueueItem q) {
    final t = widget.catalog.byId(q.testId);
    final hasKey = t?.pdfKey != null;
    return ListTile(
      contentPadding: EdgeInsets.zero,
      title: Text(t == null ? q.testId : '${examLabel(t.exam)} · ${subjectLabel(t.subject)} ${t.yearLabel}'),
      subtitle: Text(t?.term ?? ''),
      trailing: Row(mainAxisSize: MainAxisSize.min, children: [
        Tooltip(
          message: hasKey ? 'Přiložit řešení (klíč)' : 'Řešení v PDF není k dispozici',
          child: Switch(
            value: q.withSolution,
            onChanged: !hasKey || _busy
                ? null
                : (v) {
                    setState(() => q.withSolution = v);
                    _persist();
                  },
          ),
        ),
        IconButton(
          tooltip: 'Odebrat z fronty',
          icon: const Icon(Icons.delete_outline),
          onPressed: _busy
              ? null
              : () {
                  setState(() => _queue.remove(q));
                  _persist();
                },
        ),
      ]),
    );
  }
}
