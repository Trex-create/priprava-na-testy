// Fotoaparát (jen Android): vyfocení záznamového archu → OCR → kontrola
// rozpoznaných odpovědí → vyhodnocení s body a červeně označenými chybami.
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:permission_handler/permission_handler.dart';

import '../models.dart';
import '../services/links.dart';
import '../services/ocr.dart';
import '../widgets/answer_input.dart';
import 'result_screen.dart';

class CameraScreen extends StatefulWidget {
  const CameraScreen({super.key});

  @override
  State<CameraScreen> createState() => _CameraScreenState();
}

class _CameraScreenState extends State<CameraScreen> {
  List<TestEntry> _tests = [];
  TestEntry? _test;
  TestContent? _content;
  String? _photo;
  bool _busy = false;
  String _info = '';
  final Map<String, String> _answers = {};

  @override
  void initState() {
    super.initState();
    Catalog.load().then((c) {
      if (mounted) setState(() => _tests = c.tests);
    });
  }

  Future<void> _selectTest(TestEntry? t) async {
    setState(() {
      _test = t;
      _content = null;
      _answers.clear();
      _photo = null;
      _info = '';
    });
    if (t == null) return;
    final c = await Catalog.loadContent(t);
    if (mounted) setState(() => _content = c);
  }

  Future<void> _shoot() async {
    if (!await Permission.camera.request().isGranted) {
      setState(() => _info = 'Bez přístupu k fotoaparátu to nepůjde – povol ho v nastavení.');
      return;
    }
    final x = await ImagePicker().pickImage(source: ImageSource.camera, imageQuality: 92, maxWidth: 2400);
    if (x == null || _content == null) return;
    setState(() {
      _photo = x.path;
      _busy = true;
      _info = 'Rozpoznávám odpovědi…';
    });
    try {
      final r = await OcrService.readSheet(x.path, _content!);
      final expected = _content!.tasks.fold<int>(0, (a, t) =>
          a + (t.type == TaskType.manual ? 0 : (t.items.isEmpty ? 1 : t.items.length)));
      setState(() {
        _answers
          ..clear()
          ..addAll(r.answers);
        _info = 'Rozpoznáno ${r.answers.length} z $expected odpovědí. '
            'Zkontroluj je níže a doplň, co OCR nepřečetlo (zakřížkovaná políčka a rukopis bývají nespolehlivé).';
      });
    } catch (e) {
      setState(() => _info = 'OCR se nepodařilo ($e). Vyplň odpovědi z archu ručně níže.');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = _content;
    return Scaffold(
      appBar: AppBar(title: const Text('Záznamový arch')),
      body: ListView(padding: const EdgeInsets.all(12), children: [
        DropdownButtonFormField<TestEntry>(
          isExpanded: true,
          value: _test,
          decoration: const InputDecoration(labelText: 'Který test jsi vyplňoval(a)?', border: OutlineInputBorder()),
          items: [
            for (final t in _tests)
              DropdownMenuItem(value: t, child: Text(t.title, overflow: TextOverflow.ellipsis)),
          ],
          onChanged: _selectTest,
        ),
        const SizedBox(height: 12),
        if (_test != null && c == null)
          Card(
            child: Padding(
              padding: const EdgeInsets.all(12),
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                const Text('K tomuto testu zatím není klíč v datech aplikace, automatické hodnocení z fotky proto nejde. '
                    'Otevři oficiální řešení a porovnej ho se svým archem:'),
                const SizedBox(height: 8),
                Wrap(spacing: 8, children: [
                  if (_test!.pdfKey != null)
                    FilledButton.icon(onPressed: () => openExternal(_test!.pdfKey!), icon: const Icon(Icons.key), label: const Text('Klíč (PDF)')),
                  if (_test!.solutionPage != null)
                    OutlinedButton.icon(onPressed: () => openExternal(_test!.solutionPage!), icon: const Icon(Icons.public), label: const Text('Řešení na webu')),
                ]),
              ]),
            ),
          ),
        if (c != null) ...[
          FilledButton.icon(
            onPressed: _busy ? null : _shoot,
            icon: const Icon(Icons.photo_camera),
            label: Text(_photo == null ? 'Vyfotit záznamový arch' : 'Vyfotit znovu'),
          ),
          const SizedBox(height: 4),
          const Text('Tip: arch polož na rovnou plochu, foť kolmo a při dobrém světle.', style: TextStyle(fontSize: 12)),
          if (_busy) const Padding(padding: EdgeInsets.only(top: 8), child: LinearProgressIndicator()),
          if (_info.isNotEmpty) Padding(padding: const EdgeInsets.only(top: 8), child: Text(_info)),
          if (_photo != null)
            Padding(
              padding: const EdgeInsets.only(top: 8),
              child: ClipRRect(
                borderRadius: BorderRadius.circular(8),
                child: Image.file(File(_photo!), height: 220, fit: BoxFit.cover),
              ),
            ),
          const SizedBox(height: 12),
          Text('Odpovědi z archu', style: Theme.of(context).textTheme.titleMedium),
          for (final t in c.tasks)
            Card(
              child: Padding(
                padding: const EdgeInsets.all(8),
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text('Úloha ${t.id}', style: const TextStyle(fontWeight: FontWeight.bold)),
                  AnswerInput(key: ValueKey('cam-${t.id}'), task: t, answers: _answers, onChanged: () {}),
                ]),
              ),
            ),
          const SizedBox(height: 12),
          FilledButton.icon(
            icon: const Icon(Icons.fact_check),
            label: const Text('Zobrazit správné řešení a body'),
            onPressed: () => Navigator.push(
              context,
              MaterialPageRoute(
                builder: (_) => ResultScreen(test: _test!, content: c, answers: Map.of(_answers), fromPhoto: true),
              ),
            ),
          ),
        ],
      ]),
    );
  }
}
