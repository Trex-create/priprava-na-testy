// Ruch třídy během testu – spouští se automaticky se startem časomíry.
//
// Zvuk je svázaný s uplynulým časem testu: kratší nahrávka se opakuje, delší
// skončí s koncem testu. Přidání času na časomíru zvuk přetočí o stejný úsek
// zpět. Během testu jde jen ztlumit / zapnout (ikona reproduktoru).
import 'package:audioplayers/audioplayers.dart';

class MusicService {
  static final AudioPlayer _player = AudioPlayer();
  static const _asset = 'audio/ruch_tridy.mp3';
  static const _volume = 0.6;

  static bool _active = false;
  static bool muted = false;
  static Duration? _length;

  /// Spustí ruch třídy od začátku současně s časomírou.
  static Future<bool> startWithTest() async {
    muted = false;
    try {
      await _player.setReleaseMode(ReleaseMode.loop);
      await _player.setVolume(_volume);
      await _player.play(AssetSource(_asset));
      _active = true;
      _length = await _player.getDuration();
      return true;
    } catch (_) {
      _active = false;
      return false;
    }
  }

  /// Ztlumí / zapne zvuk. Vrací nový stav (true = ztlumeno).
  static Future<bool> toggleMute() async {
    muted = !muted;
    try {
      await _player.setVolume(muted ? 0 : _volume);
    } catch (_) {}
    return muted;
  }

  /// Nastaví pozici zvuku podle uplynulého času testu.
  static Future<void> syncTo(Duration elapsed) async {
    if (!_active) return;
    try {
      _length ??= await _player.getDuration();
      final len = _length?.inMilliseconds ?? 0;
      if (len <= 0) return;
      // % v Dartu je vždy nezáporné → i „záporný“ čas se namapuje do nahrávky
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
