// Vstup odpovědi podle typu úlohy (otevřená, výběr A–E, ANO/NE, přiřazení).
import 'package:flutter/material.dart';

import '../models.dart';

class AnswerInput extends StatefulWidget {
  const AnswerInput({super.key, required this.task, required this.answers, required this.onChanged});
  final TaskDef task;
  final Map<String, String> answers;
  final VoidCallback onChanged;

  @override
  State<AnswerInput> createState() => _AnswerInputState();
}

class _AnswerInputState extends State<AnswerInput> {
  late final TextEditingController _ctl;

  @override
  void initState() {
    super.initState();
    _ctl = TextEditingController(text: widget.answers[widget.task.id] ?? '');
  }

  @override
  void didUpdateWidget(covariant AnswerInput old) {
    super.didUpdateWidget(old);
    final v = widget.answers[widget.task.id] ?? '';
    if (old.task.id != widget.task.id || _ctl.text != v) _ctl.text = v;
  }

  @override
  void dispose() {
    _ctl.dispose();
    super.dispose();
  }

  void _set(String id, String v) {
    setState(() => widget.answers[id] = v);
    widget.onChanged();
  }

  @override
  Widget build(BuildContext context) {
    final t = widget.task;
    switch (t.type) {
      case TaskType.number:
      case TaskType.text:
      case TaskType.words:
        return TextField(
          controller: _ctl,
          keyboardType: t.type == TaskType.number
              ? const TextInputType.numberWithOptions(decimal: true, signed: true)
              : TextInputType.text,
          decoration: InputDecoration(
            labelText: t.type == TaskType.words ? 'Slova oddělená čárkou' : 'Odpověď',
            helperText: t.type == TaskType.words ? 'Každé chybějící nebo navíc zapsané slovo = 1 chyba' : null,
            border: const OutlineInputBorder(),
          ),
          onChanged: (v) {
            widget.answers[t.id] = v;
            widget.onChanged();
          },
        );
      case TaskType.choice:
        final letters = t.optionLetters.isEmpty ? ['A', 'B', 'C', 'D', 'E'] : t.optionLetters;
        return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          for (var i = 0; i < letters.length; i++)
            RadioListTile<String>(
              dense: true,
              value: letters[i],
              groupValue: widget.answers[t.id],
              title: Text(i < t.options.length ? t.options[i] : letters[i]),
              onChanged: (v) => _set(t.id, v ?? ''),
            ),
        ]);
      case TaskType.yesno:
        return Column(children: [
          for (final it in t.items)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 4),
              child: Row(children: [
                SizedBox(width: 44, child: Text(it.id, style: const TextStyle(fontWeight: FontWeight.bold))),
                Expanded(child: Text(it.text)),
                SegmentedButton<String>(
                  emptySelectionAllowed: true,
                  showSelectedIcon: false,
                  segments: const [
                    ButtonSegment(value: 'ANO', label: Text('ANO')),
                    ButtonSegment(value: 'NE', label: Text('NE')),
                  ],
                  selected: {if ((widget.answers[it.id] ?? '').isNotEmpty) widget.answers[it.id]!},
                  onSelectionChanged: (s) => _set(it.id, s.isEmpty ? '' : s.first),
                ),
              ]),
            ),
        ]);
      case TaskType.match:
        final letters = t.optionLetters;
        return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          if (t.options.isNotEmpty)
            Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: Text(t.options.join('    '), style: Theme.of(context).textTheme.bodySmall),
            ),
          for (final it in t.items)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 4),
              child: Row(children: [
                SizedBox(width: 44, child: Text(it.id, style: const TextStyle(fontWeight: FontWeight.bold))),
                Expanded(child: Text(it.text)),
                DropdownButton<String>(
                  hint: const Text('–'),
                  value: letters.contains(widget.answers[it.id]) ? widget.answers[it.id] : null,
                  items: [for (final l in letters) DropdownMenuItem(value: l, child: Text(l))],
                  onChanged: (v) => _set(it.id, v ?? ''),
                ),
              ]),
            ),
        ]);
      case TaskType.numbers:
        return Column(children: [
          for (final it in t.items)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 4),
              child: TextFormField(
                key: ValueKey('num-${it.id}'),
                initialValue: widget.answers[it.id] ?? '',
                decoration: InputDecoration(
                  labelText: it.text.isEmpty ? 'Úloha ${it.id}' : '${it.id} ${it.text}',
                  border: const OutlineInputBorder(),
                ),
                onChanged: (v) {
                  widget.answers[it.id] = v;
                  widget.onChanged();
                },
              ),
            ),
        ]);
      case TaskType.manual:
        return const ListTile(
          leading: Icon(Icons.draw_outlined),
          title: Text('Konstrukční / slohová úloha – řeš na papír.'),
          subtitle: Text('Body si přidělíš při vyhodnocení podle klíče.'),
        );
    }
  }
}
