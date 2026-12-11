// pubspec.yaml -> dependencies:
//   audioplayers: ^6.0.0
//   archive: ^3.6.1
//   flutter_tts: ^4.0.2        (optional: spoken fallback for words without audio)
//   http, path, path_provider  (you already have these)
import 'dart:io';

import 'package:archive/archive_io.dart';
import 'package:audioplayers/audioplayers.dart';
import 'package:flutter_tts/flutter_tts.dart';
import 'package:http/http.dart' as http;
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

/// One downloadable pack = one GitHub Release asset made by
/// `build_audio_pack.py --pack N --zip`.
class AudioPack {
  const AudioPack(this.number, this.label, this.url);
  final int number;
  final String label;
  final String url;
}

const kAudioPacks = <AudioPack>[
  AudioPack(1, 'Pronunciation, 10,000 most common words',
      'https://github.com/azadrifat/german-dictionary/releases/download/audio-v1/audio_pack_1.zip'),
  AudioPack(2, 'Pronunciation, next 10,000 words',
      'https://github.com/azadrifat/german-dictionary/releases/download/audio-v1/audio_pack_2.zip'),
];

class AudioStore {
  final AudioPlayer _player = AudioPlayer();
  FlutterTts? _tts;
  String? _dir;

  Future<String> _audioDir() async {
    _dir ??= p.join((await getApplicationSupportDirectory()).path, 'audio');
    await Directory(_dir!).create(recursive: true);
    return _dir!;
  }

  Future<File> _file(int entryId) async =>
      File(p.join(await _audioDir(), '$entryId.ogg'));

  Future<File> _marker(int pack) async =>
      File(p.join(await _audioDir(), '.pack_$pack'));

  Future<bool> hasPack(int pack) async => (await _marker(pack)).exists();

  /// Plays a word. Order: local file -> stream from Wikimedia -> device voice.
  /// Returns which source was used so the UI can show a hint if it wants.
  Future<String> play(int entryId, {String? onlineUrl, String? word}) async {
    await _player.stop();
    final f = await _file(entryId);
    if (await f.exists()) {
      await _player.play(DeviceFileSource(f.path));
      return 'offline';
    }
    if (onlineUrl != null && onlineUrl.isNotEmpty) {
      try {
        await _player.play(UrlSource(onlineUrl));
        return 'online';
      } catch (_) {/* fall through to TTS */}
    }
    if (word != null) {
      _tts ??= FlutterTts();
      await _tts!.setLanguage('de-DE');
      await _tts!.speak(word);
      return 'voice';
    }
    return 'none';
  }

  /// Downloads and unpacks one pack. [onProgress] gets a fraction (null =
  /// unknown) and a message, same as Store.download.
  Future<void> downloadPack(
    AudioPack pack,
    void Function(double? fraction, String message) onProgress,
  ) async {
    final dir = await _audioDir();
    final zipPath = p.join(dir, 'pack_${pack.number}.zip.part');
    final client = http.Client();
    try {
      final res = await client.send(http.Request('GET', Uri.parse(pack.url)));
      if (res.statusCode != 200) {
        throw Exception('Download failed (HTTP ${res.statusCode})');
      }
      final total = res.contentLength;
      var got = 0, lastTick = -1;
      final sink = File(zipPath).openWrite();
      await for (final chunk in res.stream) {
        sink.add(chunk);
        got += chunk.length;
        if (total != null && total > 0) {
          final tick = (got * 200 / total).floor();
          if (tick != lastTick) {
            lastTick = tick;
            onProgress(got / total,
                'Downloading ${(got / 1048576).toStringAsFixed(0)} of '
                '${(total / 1048576).toStringAsFixed(0)} MB');
          }
        }
      }
      await sink.close();

      onProgress(null, 'Unpacking, please wait...');
      // streams from disk, so thousands of files do not sit in memory
      await extractFileToDisk(zipPath, dir);
      await (await _marker(pack.number)).writeAsString('ok');
    } finally {
      client.close();
      final part = File(zipPath);
      if (await part.exists()) await part.delete();
    }
  }

  Future<void> removePack(AudioPack pack, List<int> entryIds) async {
    for (final id in entryIds) {
      final f = await _file(id);
      if (await f.exists()) await f.delete();
    }
    final m = await _marker(pack.number);
    if (await m.exists()) await m.delete();
  }

  void dispose() => _player.dispose();
}

final AudioStore audioStore = AudioStore();
