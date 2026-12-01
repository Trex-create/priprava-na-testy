// OCR záznamového archu (Android – Google ML Kit, běží offline v zařízení).
//
// Spolehlivě rozpozná tištěná/čitelně psaná čísla úloh a krátké odpovědi
// („3  36“, „5.1 ANO“, „6.2 C“). Zakřížkovaná políčka a rukopis bývají
// nespolehlivé – proto se výsledek vždy zobrazí v editovatelném formuláři
// (záložní režim) a uživatel ho před vyhodnocením potvrdí/opraví.
import 'package:google_mlkit_text_recognition/google_mlkit_text_recognition.dart';

import '../models.dart';

class OcrResult {
  final Map<String, String> answers;
  final int recognizedLines;
  OcrResult(this.answers, this.recognizedLines);
}

class OcrService {
  static Future<OcrResult> readSheet(String imagePath, TestContent content) async {
    final recognizer = TextRecognizer(script: TextRecognitionScript.latin);
    try {
      final res = await recognizer.processImage(InputImage.fromFilePath(imagePath));
      final lines = <String>[];
      for (final b in res.blocks) {
        for (final l in b.lines) {
          lines.add(l.text);
        }
      }
      return OcrResult(parseLines(lines, content), lines.length);
    } finally {
      await recognizer.close();
    }
  }

  /// Převede řádky textu na odpovědi podle očekávaných úloh testu.
  static Map<String, String> parseLines(List<String> lines, TestContent content) {
    final raw = <String, String>{};
    final rx = RegExp(r'^\s*(\d{1,2}(?:\.\d{1,2})?)\s*[\)\.:\-]?\s+(.+?)\s*$');
    for (final line in lines) {
      final m = rx.firstMatch(line);
      if (m != null) raw.putIfAbsent(m.group(1)!, () => m.group(2)!);
    }
    final out = <String, String>{};
    String? letter(String v, List<String> allowed) {
      final m = RegExp(r'\b([A-Fa-f])\b').firstMatch(v) ?? RegExp(r'^([A-Fa-f])').firstMatch(v.trim());
      final l = m?.group(1)?.toUpperCase();
      return l != null && (allowed.isEmpty || allowed.contains(l)) ? l : null;
    }

    for (final t in content.tasks) {
      switch (t.type) {
        case TaskType.number:
        case TaskType.text:
        case TaskType.words:
          final v = raw[t.id];
          if (v != null) out[t.id] = v;
        case TaskType.choice:
          final v = raw[t.id];
          final l = v == null ? null : letter(v, t.optionLetters);
          if (l != null) out[t.id] = l;
        case TaskType.yesno:
          for (final it in t.items) {
            final v = raw[it.id]?.toUpperCase();
            if (v == null) continue;
            if (v.startsWith('ANO') || v == 'A') out[it.id] = 'ANO';
            if (v.startsWith('NE') || v == 'N') out[it.id] = 'NE';
          }
        case TaskType.match:
          for (final it in t.items) {
            final v = raw[it.id];
            final l = v == null ? null : letter(v, t.optionLetters);
            if (l != null) out[it.id] = l;
          }
        case TaskType.numbers:
          for (final it in t.items) {
            final v = raw[it.id];
            if (v != null) out[it.id] = v;
          }
        case TaskType.manual:
          break;
      }
    }
    return out;
  }
}
