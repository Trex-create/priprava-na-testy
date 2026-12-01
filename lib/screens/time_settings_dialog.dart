// Časomíra: čas navíc (násobky 5 min, uloží se). Ruch třídy hraje vždy
// automaticky se startem testu (ztlumit jde ikonou reproduktoru v testu).
import 'package:flutter/material.dart';

import '../services/storage.dart';

class TimeSettingsDialog extends StatefulWidget {
  const TimeSettingsDialog({super.key});

  @override
  State<TimeSettingsDialog> createState() => _TimeSettingsDialogState();
}

class _TimeSettingsDialogState extends State<TimeSettingsDialog> {
  int _extra = Store.I.extraMinutes;

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('Čas navíc'),
      content: SizedBox(
        width: 420,
        child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
          const Text('Např. pro uchazeče s PUP. Volba se uloží a platí pro všechny testy.'),
          const SizedBox(height: 8),
          Row(children: [
            IconButton.filledTonal(
              tooltip: 'Ubrat 5 minut',
              onPressed: _extra >= 5 ? () => setState(() => _extra -= 5) : null,
              icon: const Icon(Icons.remove),
            ),
            Expanded(
              child: Text(_extra == 0 ? 'bez času navíc' : '+ $_extra min',
                  textAlign: TextAlign.center, style: Theme.of(context).textTheme.headlineSmall),
            ),
            IconButton.filledTonal(
              tooltip: 'Přidat 5 minut',
              onPressed: _extra < 240 ? () => setState(() => _extra += 5) : null,
              icon: const Icon(Icons.add),
            ),
          ]),
          const SizedBox(height: 8),
          Wrap(spacing: 6, runSpacing: 6, children: [
            for (final m in [0, 15, 20, 30, 35, 45, 60, 70])
              ChoiceChip(label: Text(m == 0 ? '0' : '+$m'), selected: _extra == m, onSelected: (_) => setState(() => _extra = m)),
          ]),
          const SizedBox(height: 4),
          Text('Orientačně: +25 % = 15 min (ČJ 60) / 20 min (M 70); +50 % = 30 / 35 min; +100 % = 60 / 70 min.',
              style: Theme.of(context).textTheme.bodySmall),
          const SizedBox(height: 12),
          Row(children: [
            const Icon(Icons.volume_up_outlined, size: 18),
            const SizedBox(width: 8),
            Expanded(
              child: Text('Během testu automaticky hraje ruch třídy. Ztlumit ho jde ikonou reproduktoru v testu.',
                  style: Theme.of(context).textTheme.bodySmall),
            ),
          ]),
        ]),
      ),
      actions: [
        TextButton(onPressed: () => Navigator.pop(context), child: const Text('Zrušit')),
        FilledButton(
          onPressed: () async {
            await Store.I.setExtraMinutes(_extra);
            if (context.mounted) Navigator.pop(context);
          },
          child: const Text('Uložit'),
        ),
      ],
    );
  }
}
