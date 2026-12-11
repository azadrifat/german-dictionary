import 'package:flutter/material.dart';

import 'audio_store.dart';
import 'data.dart';
import 'screens.dart';

/// Levels shown in the Learn screen. Add 'B2' here once the data has it.
const List<String> kLevels = ['A1', 'A2', 'B1'];

// ---------------------------------------------------------------- learn
class LearnPage extends StatefulWidget {
  const LearnPage({super.key});

  @override
  State<LearnPage> createState() => _LearnPageState();
}

class _LearnPageState extends State<LearnPage> {
  late Future<bool> _check = store.hasLevels();
  int _gen = 0; // bump to rebuild the lists after a dictionary update

  void _refresh() => setState(() {
        _check = store.hasLevels();
        _gen++;
      });

  @override
  Widget build(BuildContext context) {
    return DefaultTabController(
      length: kLevels.length,
      child: Scaffold(
        appBar: AppBar(
          title: const Text('Learn'),
          bottom: TabBar(tabs: [for (final l in kLevels) Tab(text: l)]),
        ),
        body: FutureBuilder<bool>(
          future: _check,
          builder: (context, snap) {
            if (!snap.hasData) return const SizedBox.shrink();
            if (snap.data == false) {
              return Center(
                child: Padding(
                  padding: const EdgeInsets.all(32),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const Text(
                        'This dictionary file has no levels yet. Update the '
                        'dictionary data to get the A1, A2 and B1 lists.',
                        textAlign: TextAlign.center,
                      ),
                      const SizedBox(height: 20),
                      DictionaryUpdateButton(onDone: _refresh),
                    ],
                  ),
                ),
              );
            }
            return TabBarView(
              key: ValueKey(_gen),
              children: [for (final l in kLevels) _LevelList(level: l)],
            );
          },
        ),
      ),
    );
  }
}

/// Button that downloads the newest dictionary file, with progress.
class DictionaryUpdateButton extends StatefulWidget {
  const DictionaryUpdateButton({super.key, this.onDone});
  final VoidCallback? onDone;

  @override
  State<DictionaryUpdateButton> createState() => _DictionaryUpdateButtonState();
}

class _DictionaryUpdateButtonState extends State<DictionaryUpdateButton> {
  bool _busy = false;
  double? _progress;
  String _message = '';
  String? _error;

  Future<void> _run() async {
    setState(() {
      _busy = true;
      _error = null;
      _progress = null;
      _message = 'Starting...';
    });
    try {
      await store.updateDb((fraction, message) {
        if (mounted) {
          setState(() {
            _progress = fraction;
            _message = message;
          });
        }
      });
      widget.onDone?.call();
    } catch (e) {
      if (mounted) setState(() => _error = '$e');
    }
    if (mounted) setState(() => _busy = false);
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (_busy) ...[
          SizedBox(width: 240, child: LinearProgressIndicator(value: _progress)),
          const SizedBox(height: 6),
          Text(_message),
        ] else
          FilledButton.tonal(
            onPressed: _run,
            child: const Text('Update dictionary data'),
          ),
        if (_error != null)
          Padding(
            padding: const EdgeInsets.only(top: 8),
            child: Text(_error!,
                style: TextStyle(color: Theme.of(context).colorScheme.error)),
          ),
      ],
    );
  }
}

class _LevelList extends StatefulWidget {
  const _LevelList({required this.level});
  final String level;

  @override
  State<_LevelList> createState() => _LevelListState();
}

class _LevelListState extends State<_LevelList>
    with AutomaticKeepAliveClientMixin {
  late final Future<List<Map<String, Object?>>> _rows =
      store.levelRows(widget.level);
  bool _hideKnown = false;

  @override
  bool get wantKeepAlive => true;

  Widget _header(ThemeData theme, int done, int total) {
    final scheme = theme.colorScheme;
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 16, 20, 4),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            '$done of $total known',
            style: theme.textTheme.titleMedium
                ?.copyWith(fontWeight: FontWeight.w600),
          ),
          const SizedBox(height: 10),
          ClipRRect(
            borderRadius: BorderRadius.circular(8),
            child: LinearProgressIndicator(
              value: total == 0 ? 0 : done / total,
              minHeight: 8,
            ),
          ),
          const SizedBox(height: 6),
          SwitchListTile(
            contentPadding: EdgeInsets.zero,
            title: const Text('Hide words I know'),
            value: _hideKnown,
            onChanged: (v) => setState(() => _hideKnown = v),
          ),
          Text(
            'Approximate levels, ordered by how common the word is.',
            style: theme.textTheme.bodySmall?.copyWith(color: scheme.outline),
          ),
          const SizedBox(height: 8),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    super.build(context);
    final theme = Theme.of(context);
    return FutureBuilder<List<Map<String, Object?>>>(
      future: _rows,
      builder: (context, snap) {
        final rows = snap.data;
        if (rows == null) {
          return const Center(child: CircularProgressIndicator());
        }
        return ListenableBuilder(
          listenable: store,
          builder: (context, _) {
            final known = store.known;
            bool isKnown(Map<String, Object?> r) =>
                known.contains('${r['word']}|${r['pos']}');
            final done = rows.where(isKnown).length;
            final shown =
                _hideKnown ? rows.where((r) => !isKnown(r)).toList() : rows;
            return ListView.builder(
              padding: const EdgeInsets.only(bottom: 32),
              itemCount: shown.length + 1,
              itemBuilder: (context, i) {
                if (i == 0) return _header(theme, done, rows.length);
                final row = shown[i - 1];
                return _LearnTile(row: row, known: isKnown(row));
              },
            );
          },
        );
      },
    );
  }
}

class _LearnTile extends StatelessWidget {
  const _LearnTile({required this.row, required this.known});
  final Map<String, Object?> row;
  final bool known;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final id = row['id'] as int;
    final word = row['word'] as String;
    final pos = (row['pos'] as String?) ?? '';
    final glosses = ((decodeJson(row['glosses']) as List?) ?? const <dynamic>[])
        .map((e) => e.toString())
        .take(2)
        .join(' · ');
    return InkWell(
      onTap: () => openWord(context, id),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(20, 6, 8, 6),
        child: Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  GermanTitle(
                    article: row['article'] as String?,
                    word: word,
                    gender: row['gender'] as String?,
                  ),
                  const SizedBox(height: 2),
                  Text(
                    glosses,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: theme.textTheme.bodyMedium
                        ?.copyWith(color: theme.colorScheme.onSurfaceVariant),
                  ),
                ],
              ),
            ),
            IconButton(
              tooltip: 'Listen',
              icon: const Icon(Icons.volume_up_outlined),
              onPressed: () => audioStore.play(
                id,
                onlineUrl: row['audio_ogg'] as String?,
                word: word,
              ),
            ),
            IconButton(
              tooltip: known ? 'Mark as not known' : 'I know this',
              icon: Icon(
                known ? Icons.check_circle : Icons.check_circle_outline,
                color: known ? theme.colorScheme.primary : null,
              ),
              onPressed: () => store.toggleKnown(word, pos),
            ),
          ],
        ),
      ),
    );
  }
}

// ------------------------------------------------- audio packs (settings)
class AudioPacksSection extends StatefulWidget {
  const AudioPacksSection({super.key});

  @override
  State<AudioPacksSection> createState() => _AudioPacksSectionState();
}

class _AudioPacksSectionState extends State<AudioPacksSection> {
  final Map<int, bool> _has = <int, bool>{};
  int? _busy;
  double? _progress;
  String _message = '';

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    for (final p in kAudioPacks) {
      _has[p.number] = await audioStore.hasPack(p.number);
    }
    if (mounted) setState(() {});
  }

  Future<void> _download(AudioPack pack) async {
    setState(() {
      _busy = pack.number;
      _progress = null;
      _message = 'Starting...';
    });
    try {
      await audioStore.downloadPack(pack, (fraction, message) {
        if (mounted) {
          setState(() {
            _progress = fraction;
            _message = message;
          });
        }
      });
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text('Audio download failed: $e')));
      }
    }
    _has[pack.number] = await audioStore.hasPack(pack.number);
    if (mounted) setState(() => _busy = null);
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Padding(
          padding: EdgeInsets.fromLTRB(16, 8, 16, 0),
          child: SectionLabel('Offline pronunciation', top: 8),
        ),
        for (final pack in kAudioPacks)
          ListTile(
            leading: Icon(
              _has[pack.number] == true
                  ? Icons.check_circle
                  : Icons.download_for_offline_outlined,
            ),
            title: Text(pack.label),
            subtitle: _busy == pack.number
                ? Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const SizedBox(height: 6),
                      LinearProgressIndicator(value: _progress),
                      const SizedBox(height: 4),
                      Text(_message),
                    ],
                  )
                : Text(
                    _has[pack.number] == true
                        ? 'Downloaded'
                        : 'Not downloaded. Wi-Fi recommended.',
                  ),
            onTap: (_has[pack.number] == true || _busy != null)
                ? null
                : () => _download(pack),
          ),
      ],
    );
  }
}
