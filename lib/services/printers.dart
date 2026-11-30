// Tisk a správa tiskáren: Wi-Fi/LAN (IPP, RAW 9100, vyhledání v síti),
// Bluetooth (vyhledání na Androidu, tisk přes tiskovou službu systému)
// a systémové tiskárny (Windows: včetně tiskáren spárovaných přes Bluetooth).
import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter_blue_plus/flutter_blue_plus.dart';
import 'package:http/http.dart' as http;
import 'package:permission_handler/permission_handler.dart';
import 'package:printing/printing.dart';

import 'storage.dart';

class FoundDevice {
  final String id;
  final String name;
  final PrinterKind kind;
  final String connection;
  FoundDevice(this.id, this.name, this.kind, this.connection);
  SavedPrinter toSaved() => SavedPrinter(id: id, name: name, kind: kind, connection: connection);
}

class PrinterService {
  // ---------------- IPP (Internet Printing Protocol) ----------------

  static void _attr(BytesBuilder b, int tag, String name, String value) {
    final n = ascii.encode(name);
    final v = utf8.encode(value);
    b.addByte(tag);
    b.add([n.length >> 8, n.length & 0xff]);
    b.add(n);
    b.add([v.length >> 8, v.length & 0xff]);
    b.add(v);
  }

  /// Odešle PDF tiskárně přes IPP (Print-Job). [target] = "host:port/cesta".
  static Future<void> printIpp(String target, Uint8List pdf, String jobName) async {
    final t = _parseTarget(target, defPort: 631, defPath: '/ipp/print');
    final b = BytesBuilder();
    b.add([0x02, 0x00]); // IPP 2.0
    b.add([0x00, 0x02]); // Print-Job
    b.add([0x00, 0x00, 0x00, 0x01]); // request-id
    b.addByte(0x01); // operation-attributes-tag
    _attr(b, 0x47, 'attributes-charset', 'utf-8');
    _attr(b, 0x48, 'attributes-natural-language', 'cs');
    _attr(b, 0x45, 'printer-uri', 'ipp://${t.host}:${t.port}${t.path}');
    _attr(b, 0x42, 'requesting-user-name', 'student');
    _attr(b, 0x42, 'job-name', jobName);
    _attr(b, 0x49, 'document-format', 'application/pdf');
    b.addByte(0x03); // end-of-attributes
    b.add(pdf);
    final r = await http
        .post(Uri.parse('http://${t.host}:${t.port}${t.path}'),
            headers: {'Content-Type': 'application/ipp'}, body: b.toBytes())
        .timeout(const Duration(seconds: 90));
    if (r.statusCode != 200 || r.bodyBytes.length < 4) {
      throw Exception('Tiskárna odmítla úlohu (HTTP ${r.statusCode}).');
    }
    final status = (r.bodyBytes[2] << 8) | r.bodyBytes[3];
    if (status > 0x00FF) {
      throw Exception('Tiskárna vrátila chybu IPP 0x${status.toRadixString(16)}.');
    }
  }

  /// RAW tisk (JetDirect, port 9100) – tiskárna musí umět přímý tisk PDF.
  static Future<void> printRaw(String target, Uint8List pdf) async {
    final t = _parseTarget(target, defPort: 9100, defPath: '');
    final s = await Socket.connect(t.host, t.port, timeout: const Duration(seconds: 5));
    s.add(pdf);
    await s.flush();
    await s.close();
  }

  static ({String host, int port, String path}) _parseTarget(String t, {required int defPort, required String defPath}) {
    final u = Uri.parse(t.contains('://') ? t : 'x://$t');
    return (host: u.host, port: u.hasPort ? u.port : defPort, path: u.path.isEmpty ? defPath : u.path);
  }

  /// Vyhledá v místní síti (Wi-Fi i LAN) zařízení s otevřeným portem 631 (IPP) nebo 9100 (RAW).
  static Stream<FoundDevice> scanNetwork() async* {
    final prefixes = <String>{};
    for (final ni in await NetworkInterface.list(type: InternetAddressType.IPv4)) {
      final isWifi = ni.name.toLowerCase().contains(RegExp(r'wl|wi-?fi|wireless'));
      for (final a in ni.addresses) {
        if (a.isLoopback) continue;
        final p = a.address.split('.');
        if (p.length == 4) prefixes.add('${p[0]}.${p[1]}.${p[2]}|${isWifi ? 'Wi-Fi' : 'LAN'}');
      }
    }
    for (final entry in prefixes) {
      final prefix = entry.split('|')[0];
      final conn = entry.split('|')[1];
      final controller = StreamController<FoundDevice>();
      Future<void> probe(String host, int port) async {
        try {
          final s = await Socket.connect(host, port, timeout: const Duration(milliseconds: 450));
          s.destroy();
          controller.add(FoundDevice(
            port == 631 ? '$host:631/ipp/print' : '$host:9100',
            '${port == 631 ? 'IPP' : 'RAW'} tiskárna $host',
            port == 631 ? PrinterKind.ipp : PrinterKind.raw9100,
            conn,
          ));
        } catch (_) {}
      }

      () async {
        // dávky po 64 adresách, aby se nezahltila síť
        for (var start = 1; start < 255; start += 64) {
          final futures = <Future>[];
          for (var i = start; i < start + 64 && i < 255; i++) {
            futures.add(probe('$prefix.$i', 631));
            futures.add(probe('$prefix.$i', 9100));
          }
          await Future.wait(futures);
        }
        await controller.close();
      }();
      yield* controller.stream;
    }
  }

  // ---------------- Bluetooth ----------------

  /// Vyhledá Bluetooth zařízení (Android). Na Windows se BT tiskárny párují
  /// v Nastavení systému a pak se objeví mezi systémovými tiskárnami.
  static Stream<FoundDevice> scanBluetooth() async* {
    if (!Platform.isAndroid) return;
    await [Permission.bluetoothScan, Permission.bluetoothConnect].request();
    if (!await FlutterBluePlus.isSupported) return;
    final seen = <String>{};
    final controller = StreamController<FoundDevice>();
    final sub = FlutterBluePlus.scanResults.listen((results) {
      for (final r in results) {
        final id = r.device.remoteId.str;
        final name = r.device.platformName.isNotEmpty ? r.device.platformName : r.advertisementData.advName;
        if (name.isEmpty || !seen.add(id)) continue;
        controller.add(FoundDevice(id, name, PrinterKind.bluetooth, 'Bluetooth'));
      }
    });
    await FlutterBluePlus.startScan(timeout: const Duration(seconds: 8));
    Timer(const Duration(seconds: 9), () async {
      await sub.cancel();
      await controller.close();
    });
    yield* controller.stream;
  }

  // ---------------- systémové tiskárny ----------------

  static Future<List<FoundDevice>> systemPrinters() async {
    try {
      final info = await Printing.info();
      if (!info.canListPrinters) return [];
      final l = await Printing.listPrinters();
      return [
        for (final p in l)
          FoundDevice(p.url, p.name, PrinterKind.system,
              p.url.toLowerCase().contains('bth') || p.name.toLowerCase().contains('bluetooth') ? 'Bluetooth' : 'Systém')
      ];
    } catch (_) {
      return [];
    }
  }

  /// Vytiskne PDF na zvolenou tiskárnu. [printer] == null → systémový dialog
  /// (Android: tiskové služby – Mopria/výrobce pro Wi-Fi, LAN i Bluetooth).
  static Future<void> printPdf(SavedPrinter? printer, Uint8List pdf, String jobName) async {
    if (printer == null) {
      await Printing.layoutPdf(onLayout: (_) async => pdf, name: jobName);
      return;
    }
    switch (printer.kind) {
      case PrinterKind.ipp:
        await printIpp(printer.id, pdf, jobName);
      case PrinterKind.raw9100:
        await printRaw(printer.id, pdf);
      case PrinterKind.system:
        final ok = await Printing.directPrintPdf(
          printer: Printer(url: printer.id, name: printer.name),
          onLayout: (_) async => pdf,
          name: jobName,
        );
        if (!ok) throw Exception('Tisk na „${printer.name}“ se nepodařil.');
      case PrinterKind.bluetooth:
        // Přímý tisk PDF přes BT neumí běžné tiskárny bez ovladače – úloha jde
        // do systémové tiskové služby, kde je spárovaná tiskárna k dispozici.
        await Printing.layoutPdf(onLayout: (_) async => pdf, name: jobName);
    }
  }
}
