// „Jestlipak nám tu někdo nepodvádí“ – pro pokračování je nutné určit autora díla.
import 'package:flutter/material.dart';

import '../data/authors.dart';

class CheatQuizDialog extends StatefulWidget {
  const CheatQuizDialog({super.key});

  @override
  State<CheatQuizDialog> createState() => _CheatQuizDialogState();
}

class _CheatQuizDialogState extends State<CheatQuizDialog> {
  late AuthorQuestion _q = randomAuthorQuestion();
  String? _wrong;

  @override
  Widget build(BuildContext context) {
    return PopScope(
      canPop: false,
      child: AlertDialog(
        icon: const Icon(Icons.visibility, size: 40),
        title: const Text('Jestlipak nám tu někdo nepodvádí'),
        content: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          const Text('Byl(a) jsi mimo aplikaci déle než 30 sekund, časomíra je pozastavená. '
              'Pro pokračování urči autora díla:'),
          const SizedBox(height: 12),
          Text('„${_q.work}“', style: Theme.of(context).textTheme.titleLarge, textAlign: TextAlign.center),
          const SizedBox(height: 12),
          for (final o in _q.options)
            Padding(
              padding: const EdgeInsets.only(bottom: 6),
              child: OutlinedButton(
                onPressed: () {
                  if (o == _q.correct) {
                    Navigator.pop(context);
                  } else {
                    setState(() {
                      _wrong = 'Kdepak, „${_q.work}“ napsal(a) ${_q.correct}. Zkus další.';
                      _q = randomAuthorQuestion();
                    });
                  }
                },
                child: Text(o),
              ),
            ),
          if (_wrong != null)
            Text(_wrong!, style: TextStyle(color: Theme.of(context).colorScheme.error)),
        ]),
      ),
    );
  }
}
