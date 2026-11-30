// Časomíra: čas navíc (násobky 5 min, uloží se) a volba hudby.
import 'package:flutter/material.dart';

import '../services/music.dart';
import '../services/storage.dart';

class TimeSettingsDialog extends StatefulWidget {
  const TimeSettingsDialog({super.key});

  @override
  State<TimeSettingsDialog> createState() => _TimeSettingsDialogState();
}

class _TimeSettingsDialogState extends State<TimeSettingsDialog> {
  int _extra = Store.I.extraMinutes;
  MusicSource _music = Store.I.music;
  String? _file = Store.I.musicFile;

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('Časomíra'),
      content: SizedBox(
        width: 420,
        child: SingleChildScrollView(
          child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text('Čas navíc', style: Theme.of(context).textTheme.titleMedium),
            const SizedBox(height: 4),
            const Text('Např. pro uchazeče s PUP. Volba se uloží a platí pro všechny testy.'),
            const SizedBox(height: 8),
            Row(children: [
              IconButton.filledTonal(
                onPressed: _extra >= 5 ? () => setState(() => _extra -= 5) : null,
                icon: const Icon(Icons.remove),
              ),
              Expanded(
                child: Text(_extra == 0 ? 'bez času navíc' : '+ $_extra min',
                    textAlign: TextAlign.center, style: Theme.of(context).textTheme.headlineSmall),
              ),
              IconButton.filledTonal(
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
            const Divider(height: 28),
            Text('Hudba během testu', style: Theme.of(context).textTheme.titleMedium),
            for (final m in MusicSource.values)
              RadioListTile<MusicSource>(
                dense: true,
                contentPadding: EdgeInsets.zero,
                value: m,
                groupValue: _music,
                title: Text(MusicService.label(m)),
                subtitle: m == MusicSource.localFile && _file != null ? Text(_file!, maxLines: 1, overflow: TextOverflow.ellipsis) : null,
                onChanged: (v) async {
                  if (v == MusicSource.localFile && _file == null) {
                    final f = await MusicService.pickFile();
                    if (f == null) return;
                    setState(() => _file = f);
                  }
                  setState(() => _music = v!);
                },
              ),
            if (_music == MusicSource.localFile)
              TextButton.icon(
                icon: const Icon(Icons.folder_open),
                label: const Text('Vybrat jiný soubor'),
                onPressed: () async {
                  final f = await MusicService.pickFile();
                  if (f != null) setState(() => _file = f);
                },
              ),
          ]),
        ),
      ),
      actions: [
        TextButton(onPressed: () => Navigator.pop(context), child: const Text('Zrušit')),
        FilledButton(
          onPressed: () async {
            await Store.I.setExtraMinutes(_extra);
            await Store.I.setMusic(_music);
            if (context.mounted) Navigator.pop(context);
          },
          child: const Text('Uložit'),
        ),
      ],
    );
  }
}
