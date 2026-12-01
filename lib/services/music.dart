// Hudba na pozadí během testu.
//
// YouTube nedovoluje přehrávat zvuk z videa mimo vlastní přehrávač, proto:
//  * YouTube volby se otevřou v YouTube aplikaci/prohlížeči PŘED startem
//    časomíry (kontrola opuštění aplikace se ještě nepočítá),
//  * plně vestavěné přehrávání ve smyčce funguje s vlastním audio souborem
//    (např. stažená hudba z YouTube Music / jiný soubor) – volba „Vlastní soubor“.
import 'package:audioplayers/audioplayers.dart';
import 'package:file_picker/file_picker.dart';

import '../config.dart';
import 'links.dart';
import 'storage.dart';

class MusicService {
  static final AudioPlayer _player = AudioPlayer();

  static String label(MusicSource m) => switch (m) {
        MusicSource.off => 'Bez hudby',
        MusicSource.youtube1 => 'YouTube – skladba 1',
        MusicSource.youtube2 => 'YouTube – skladba 2',
        MusicSource.localFile => 'Vlastní audio soubor (přehrává se přímo v aplikaci)',
      };

  static String? youtubeUrl(MusicSource m) => switch (m) {
        MusicSource.youtube1 => kMusicUrl1,
        MusicSource.youtube2 => kMusicUrl2,
        _ => null,
      };

  static Future<String?> pickFile() async {
    final files = await FilePicker.pickFiles(type: FileType.audio);
    final path = files.isEmpty ? null : files.first.path;
    if (path != null) await Store.I.setMusicFile(path);
    return path;
  }

  static bool _active = false;
  static Duration? _length;

  /// YouTube volba: otevře skladbu mimo aplikaci (před startem časomíry).
  /// Vrací true, pokud se něco otevřelo.
  static Future<bool> openYoutubeIfChosen() async {
    final url = youtubeUrl(Store.I.music);
    if (url == null) return false;
    await openExternal(url);
    return true;
  }

  /// Spustí vlastní audio soubor současně se startem časomíry (od začátku).
  /// Zvuk je svázaný s uplynulým časem testu: kratší skladba se opakuje,
  /// delší skončí s koncem testu (stop při vyhodnocení).
  static Future<bool> startWithTest() async {
    if (Store.I.music != MusicSource.localFile || Store.I.musicFile == null) return false;
    try {
      await _player.setReleaseMode(ReleaseMode.loop);
      await _player.setVolume(0.6);
      await _player.play(DeviceFileSource(Store.I.musicFile!));
      _active = true;
      _length = await _player.getDuration();
      return true;
    } catch (_) {
      _active = false;
      return false;
    }
  }

  /// Nastaví pozici zvuku podle uplynulého času testu. Přidání času na
  /// časomíru zmenší uplynulý čas → zvuk se přetočí o stejný úsek zpět.
  static Future<void> syncTo(Duration elapsed) async {
    if (!_active) return;
    try {
      _length ??= await _player.getDuration();
      final len = _length?.inMilliseconds ?? 0;
      if (len <= 0) return;
      // % v Dartu je vždy nezáporné → i „záporný“ čas se namapuje do skladby
      await _player.seek(Duration(milliseconds: elapsed.inMilliseconds % len));
    } catch (_) {}
  }

  static Future<void> pause() async {
    if (_active) await _player.pause();
  }

  static Future<void> resume() async {
    if (_active) await _player.resume();
  }

  static Future<void> stop() async {
    _active = false;
    _length = null;
    await _player.stop();
  }
}
