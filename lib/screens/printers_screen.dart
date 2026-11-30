// Párování a správa tiskáren: Wi-Fi / LAN / Bluetooth / systémové.
import 'dart:async';
import 'dart:io';

import 'package:flutter/material.dart';

import '../services/links.dart';
import '../services/printers.dart';
import '../services/storage.dart';

class PrintersScreen extends StatefulWidget {
  const PrintersScreen({super.key});

  @override
  State<PrintersScreen> createState() => _PrintersScreenState();
}

class _PrintersScreenState extends State<PrintersScreen> {
  List<SavedPrinter> _saved = Store.I.printers;
  String? _default = Store.I.defaultPrinterId;

  final List<FoundDevice> _net = [];
  final List<FoundDevice> _bt = [];
  List<FoundDevice> _sys = [];
  bool _scanNet = false, _scanBt = false;
  StreamSubscription? _sub;

  @override
  void initState() {
    super.initState();
    PrinterService.systemPrinters().then((l) {
      if (mounted) setState(() => _sys = l);
    });
  }

  @override
  void dispose() {
    _sub?.cancel();
    super.dispose();
  }

  Future<void> _add(FoundDevice d) async {
    await Store.I.addPrinter(d.toSaved());
    if (_default == null) {
      await Store.I.setDefaultPrinter(d.id);
      _default = d.id;
    }
    setState(() => _saved = Store.I.printers);
    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Tiskárna „${d.name}“ uložena.')));
    }
  }

  void _scanNetwork() {
    _sub?.cancel();
    setState(() {
      _net.clear();
      _scanNet = true;
    });
    _sub = PrinterService.scanNetwork().listen(
      (d) => setState(() => _net.add(d)),
      onDone: () {
        if (mounted) setState(() => _scanNet = false);
      },
      onError: (_) {
        if (mounted) setState(() => _scanNet = false);
      },
    );
  }

  void _scanBluetooth() {
    _sub?.cancel();
    setState(() {
      _bt.clear();
      _scanBt = true;
    });
    _sub = PrinterService.scanBluetooth().listen(
      (d) => setState(() => _bt.add(d)),
      onDone: () {
        if (mounted) setState(() => _scanBt = false);
      },
      onError: (_) {
        if (mounted) setState(() => _scanBt = false);
      },
    );
  }

  Future<void> _manualAdd() async {
    final ip = TextEditingController();
    var kind = PrinterKind.ipp;
    var conn = 'Wi-Fi';
    final ok = await showDialog<bool>(
      context: context,
      builder: (c) => StatefulBuilder(
        builder: (c, set) => AlertDialog(
          title: const Text('Přidat síťovou tiskárnu'),
          content: Column(mainAxisSize: MainAxisSize.min, children: [
            TextField(
              controller: ip,
              decoration: const InputDecoration(labelText: 'IP adresa nebo název (např. 192.168.1.50)', border: OutlineInputBorder()),
            ),
            const SizedBox(height: 8),
            SegmentedButton<PrinterKind>(
              segments: const [
                ButtonSegment(value: PrinterKind.ipp, label: Text('IPP (631)')),
                ButtonSegment(value: PrinterKind.raw9100, label: Text('RAW (9100)')),
              ],
              selected: {kind},
              onSelectionChanged: (s) => set(() => kind = s.first),
            ),
            const SizedBox(height: 8),
            SegmentedButton<String>(
              segments: const [ButtonSegment(value: 'Wi-Fi', label: Text('Wi-Fi')), ButtonSegment(value: 'LAN', label: Text('LAN'))],
              selected: {conn},
              onSelectionChanged: (s) => set(() => conn = s.first),
            ),
          ]),
          actions: [
            TextButton(onPressed: () => Navigator.pop(c, false), child: const Text('Zrušit')),
            FilledButton(onPressed: () => Navigator.pop(c, true), child: const Text('Uložit')),
          ],
        ),
      ),
    );
    final host = ip.text.trim();
    if (ok == true && host.isNotEmpty) {
      await _add(FoundDevice(kind == PrinterKind.ipp ? '$host:631/ipp/print' : '$host:9100',
          'Tiskárna $host', kind, conn));
    }
  }

  @override
  Widget build(BuildContext context) {
    return DefaultTabController(
      length: 3,
      child: Scaffold(
        appBar: AppBar(
          title: const Text('Tiskárny'),
          bottom: const TabBar(tabs: [
            Tab(icon: Icon(Icons.wifi), text: 'Wi-Fi / LAN'),
            Tab(icon: Icon(Icons.bluetooth), text: 'Bluetooth'),
            Tab(icon: Icon(Icons.computer), text: 'Systémové'),
          ]),
        ),
        body: Column(children: [
          _savedSection(),
          const Divider(height: 1),
          Expanded(child: TabBarView(children: [_netTab(), _btTab(), _sysTab()])),
        ]),
      ),
    );
  }

  Widget _savedSection() {
    if (_saved.isEmpty) {
      return const ListTile(
        leading: Icon(Icons.info_outline),
        title: Text('Zatím žádná uložená tiskárna'),
        subtitle: Text('Bez tiskárny se použije systémový dialog tisku.'),
      );
    }
    return Column(children: [
      for (final p in _saved)
        RadioListTile<String>(
          value: p.id,
          groupValue: _default,
          title: Text(p.name),
          subtitle: Text('${p.connection} · ${p.kind.name.toUpperCase()} · ${p.id}'),
          secondary: IconButton(
            tooltip: 'Odebrat',
            icon: const Icon(Icons.delete_outline),
            onPressed: () async {
              await Store.I.savePrinters(_saved.where((e) => e.id != p.id).toList());
              if (_default == p.id) {
                await Store.I.setDefaultPrinter(null);
                _default = null;
              }
              setState(() => _saved = Store.I.printers);
            },
          ),
          onChanged: (v) async {
            await Store.I.setDefaultPrinter(v);
            setState(() => _default = v);
          },
        ),
    ]);
  }

  Widget _netTab() => ListView(padding: const EdgeInsets.all(12), children: [
        const Text('Tiskárny v Wi-Fi nebo kabelové síti (IPP / AirPrint / Mopria, JetDirect 9100). '
            'Zařízení musí být ve stejné síti.'),
        const SizedBox(height: 8),
        Wrap(spacing: 8, children: [
          FilledButton.icon(
            onPressed: _scanNet ? null : _scanNetwork,
            icon: const Icon(Icons.search),
            label: Text(_scanNet ? 'Hledám…' : 'Vyhledat v síti'),
          ),
          OutlinedButton.icon(onPressed: _manualAdd, icon: const Icon(Icons.add), label: const Text('Zadat IP ručně')),
        ]),
        if (_scanNet) const Padding(padding: EdgeInsets.only(top: 8), child: LinearProgressIndicator()),
        for (final d in _net) _foundTile(d, Icons.print),
        if (!_scanNet && _net.isEmpty) const Padding(
          padding: EdgeInsets.only(top: 12),
          child: Text('Nic nenalezeno? Zkontroluj, že je tiskárna zapnutá a ve stejné síti, nebo zadej IP ručně.'),
        ),
      ]);

  Widget _btTab() {
    if (!Platform.isAndroid) {
      return ListView(padding: const EdgeInsets.all(12), children: [
        const Text('Ve Windows se Bluetooth tiskárna spáruje v Nastavení → Bluetooth a zařízení. '
            'Po spárování se objeví v záložce „Systémové“, odkud ji uložíš.'),
        const SizedBox(height: 8),
        FilledButton.icon(
          onPressed: () => openExternal('ms-settings:bluetooth'),
          icon: const Icon(Icons.bluetooth_searching),
          label: const Text('Otevřít nastavení Bluetooth'),
        ),
        for (final d in _sys.where((d) => d.connection == 'Bluetooth')) _foundTile(d, Icons.bluetooth),
      ]);
    }
    return ListView(padding: const EdgeInsets.all(12), children: [
      const Text('Vyhledá Bluetooth zařízení v okolí. Tisk na Bluetooth tiskárnu jde přes tiskovou službu Androidu '
          '(aplikace výrobce tiskárny / Mopria) – v dialogu tisku ji pak vybereš.'),
      const SizedBox(height: 8),
      FilledButton.icon(
        onPressed: _scanBt ? null : _scanBluetooth,
        icon: const Icon(Icons.bluetooth_searching),
        label: Text(_scanBt ? 'Hledám…' : 'Vyhledat Bluetooth zařízení'),
      ),
      if (_scanBt) const Padding(padding: EdgeInsets.only(top: 8), child: LinearProgressIndicator()),
      for (final d in _bt) _foundTile(d, Icons.bluetooth),
    ]);
  }

  Widget _sysTab() => ListView(padding: const EdgeInsets.all(12), children: [
        Text(Platform.isAndroid
            ? 'Na Androidu se systémové tiskárny vybírají přímo v dialogu tisku (tiskové služby).'
            : 'Tiskárny nainstalované ve Windows (USB, síťové i Bluetooth).'),
        for (final d in _sys) _foundTile(d, d.connection == 'Bluetooth' ? Icons.bluetooth : Icons.print_outlined),
      ]);

  Widget _foundTile(FoundDevice d, IconData icon) {
    final saved = _saved.any((s) => s.id == d.id);
    return ListTile(
      leading: Icon(icon),
      title: Text(d.name),
      subtitle: Text('${d.connection} · ${d.id}'),
      trailing: saved
          ? const Icon(Icons.check, color: Colors.green)
          : FilledButton.tonal(onPressed: () => _add(d), child: const Text('Spárovat')),
    );
  }
}
