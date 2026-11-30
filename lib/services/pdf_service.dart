// Stažení a cache PDF (zadání, klíč, arch), rasterizace pro zobrazení
// a skládání více PDF do jednoho tiskového dokumentu.
import 'dart:io';
import 'dart:typed_data';

import 'package:http/http.dart' as http;
import 'package:path_provider/path_provider.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:printing/printing.dart';

class PdfService {
  static Future<Directory> _cacheDir() async {
    final base = await getApplicationSupportDirectory();
    final d = Directory('${base.path}${Platform.pathSeparator}pdf_cache');
    if (!await d.exists()) await d.create(recursive: true);
    return d;
  }

  static String _fileName(String url) {
    final name = Uri.parse(url).pathSegments.isEmpty ? 'file.pdf' : Uri.parse(url).pathSegments.last;
    return name.replaceAll(RegExp(r'[^A-Za-z0-9._-]'), '_');
  }

  /// Vrátí PDF (z cache, jinak stáhne). Po stažení funguje i offline.
  static Future<Uint8List> fetch(String url) async {
    final f = File('${(await _cacheDir()).path}${Platform.pathSeparator}${_fileName(url)}');
    if (await f.exists() && await f.length() > 0) return f.readAsBytes();
    final r = await http.get(Uri.parse(url)).timeout(const Duration(seconds: 60));
    if (r.statusCode != 200) {
      throw HttpException('Stažení selhalo (${r.statusCode})', uri: Uri.parse(url));
    }
    await f.writeAsBytes(r.bodyBytes, flush: true);
    return r.bodyBytes;
  }

  /// Rasterizuje stránky PDF na PNG (pro prohlížení zadání v aplikaci).
  static Stream<Uint8List> pages(Uint8List pdf, {double dpi = 110}) async* {
    await for (final page in Printing.raster(pdf, dpi: dpi)) {
      yield await page.toPng();
    }
  }

  /// Spojí několik PDF do jednoho (stránky převedené na obrázky 150 dpi),
  /// aby šly poslat jedním tiskovým úkolem na libovolnou tiskárnu.
  static Future<Uint8List> merge(List<Uint8List> pdfs) async {
    if (pdfs.length == 1) return pdfs.first;
    final doc = pw.Document();
    for (final src in pdfs) {
      await for (final page in Printing.raster(src, dpi: 150)) {
        final png = await page.toPng();
        doc.addPage(pw.Page(
          pageFormat: PdfPageFormat.a4,
          margin: pw.EdgeInsets.zero,
          build: (_) => pw.Center(child: pw.Image(pw.MemoryImage(png), fit: pw.BoxFit.contain)),
        ));
      }
    }
    return doc.save();
  }

  /// Písmo s českou diakritikou pro generovaná PDF (stáhne se a uloží do cache
  /// balíčkem printing; bez internetu se použije výchozí písmo).
  static Future<pw.ThemeData> theme() async {
    try {
      return pw.ThemeData.withFont(
        base: await PdfGoogleFonts.robotoRegular(),
        bold: await PdfGoogleFonts.robotoBold(),
      );
    } catch (_) {
      return pw.ThemeData();
    }
  }
}
