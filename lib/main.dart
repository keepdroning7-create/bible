// Bible - Matthew. Tap or long-press any word for American IPA + Polish.
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart' show Clipboard, ClipboardData, HapticFeedback, rootBundle;
import 'package:shared_preferences/shared_preferences.dart';

const kCream = Color(0xFFF5EFE0);
const kInk = Color(0xFF1F1E1B);
const kAccent = Color(0xFF3A5A40);
const kGold = Color(0xFFB8860B);
const kMuted = Color(0xFF6B6A63);

void main() => runApp(const BibleApp());

// ─── Models ──────────────────────────────────────────────────────────────────
class Verse {
  final int number;
  final String text;
  const Verse(this.number, this.text);
}

class Chapter {
  final int number;
  final List<Verse> verses;
  const Chapter(this.number, this.verses);
}

class Book {
  final String name;
  final String translation;
  final List<Chapter> chapters;
  const Book({required this.name, required this.translation, required this.chapters});
}

class WordEntry {
  final String word;
  final String ipa;
  final String pl;
  const WordEntry(this.word, this.ipa, this.pl);
}

// ─── Services ────────────────────────────────────────────────────────────────
class BibleData {
  final Book book;
  final Map<String, WordEntry> dict;
  const BibleData(this.book, this.dict);
}

Future<BibleData> loadBibleData() async {
  final rawJson = await rootBundle.loadString('assets/matthew.json');
  final data = json.decode(rawJson) as Map<String, dynamic>;
  final chapters = <Chapter>[];
  for (final c in (data['chapters'] as List)) {
    final verses = <Verse>[];
    for (final v in (c['verses'] as List)) {
      verses.add(Verse((v['v'] as num).toInt(), v['t'] as String));
    }
    chapters.add(Chapter((c['chapter'] as num).toInt(), verses));
  }
  final book = Book(
    name: data['book'] as String? ?? 'Matthew',
    translation: data['translation'] as String? ?? 'Douay-Rheims',
    chapters: chapters,
  );

  final rawTsv = await rootBundle.loadString('assets/dictionary.tsv');
  final dict = <String, WordEntry>{};
  for (final line in const LineSplitter().convert(rawTsv)) {
    if (line.trim().isEmpty) continue;
    final parts = line.split('\t');
    if (parts.length < 3) continue;
    final w = parts[0].trim();
    dict[w] = WordEntry(w, parts[1].trim(), parts[2].trim());
  }
  return BibleData(book, dict);
}

class Glossary extends ChangeNotifier {
  static const _key = 'glossary_saved_words_v1';
  final Set<String> _saved = <String>{};
  SharedPreferences? _prefs;

  Set<String> get saved => _saved;
  bool contains(String w) => _saved.contains(w.toLowerCase());

  Future<void> load() async {
    _prefs = await SharedPreferences.getInstance();
    final list = _prefs!.getStringList(_key) ?? const [];
    _saved
      ..clear()
      ..addAll(list);
    notifyListeners();
  }

  Future<void> toggle(String w) async {
    final key = w.toLowerCase();
    if (_saved.contains(key)) {
      _saved.remove(key);
    } else {
      _saved.add(key);
    }
    await _prefs?.setStringList(_key, _saved.toList()..sort());
    notifyListeners();
  }
}

// ─── App ─────────────────────────────────────────────────────────────────────
class BibleApp extends StatefulWidget {
  const BibleApp({super.key});
  @override
  State<BibleApp> createState() => _BibleAppState();
}

class _BibleAppState extends State<BibleApp> {
  late Future<BibleData> _future;
  final Glossary _glossary = Glossary();

  @override
  void initState() {
    super.initState();
    _future = _init();
  }

  Future<BibleData> _init() async {
    await _glossary.load();
    return loadBibleData();
  }

  @override
  Widget build(BuildContext context) {
    final base = ThemeData(
      useMaterial3: true,
      colorScheme: ColorScheme.fromSeed(seedColor: kAccent, primary: kAccent, surface: kCream),
      scaffoldBackgroundColor: kCream,
    );
    return MaterialApp(
      title: 'Bible - Matthew',
      debugShowCheckedModeBanner: false,
      theme: base.copyWith(
        appBarTheme: const AppBarTheme(
          backgroundColor: kCream,
          foregroundColor: kInk,
          elevation: 0,
          centerTitle: true,
        ),
      ),
      home: FutureBuilder<BibleData>(
        future: _future,
        builder: (context, snap) {
          if (snap.connectionState != ConnectionState.done) {
            return const Scaffold(
              backgroundColor: kCream,
              body: Center(child: CircularProgressIndicator(color: kAccent)),
            );
          }
          if (snap.hasError || snap.data == null) {
            return Scaffold(
              backgroundColor: kCream,
              body: Center(child: Text('Load error: ${snap.error}', style: const TextStyle(color: kInk))),
            );
          }
          return HomeScreen(data: snap.data!, glossary: _glossary);
        },
      ),
    );
  }
}

// ─── Home ────────────────────────────────────────────────────────────────────
class HomeScreen extends StatelessWidget {
  final BibleData data;
  final Glossary glossary;
  const HomeScreen({super.key, required this.data, required this.glossary});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Bible · Matthew', style: TextStyle(fontWeight: FontWeight.w600)),
        actions: [
          IconButton(
            icon: const Icon(Icons.menu_book_rounded),
            tooltip: 'Glossary',
            onPressed: () {
              Navigator.of(context).push(MaterialPageRoute(
                builder: (_) => GlossaryScreen(data: data, glossary: glossary),
              ));
            },
          ),
        ],
      ),
      body: SafeArea(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 8, 20, 12),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    'The Holy Gospel According to\nSaint Matthew',
                    style: TextStyle(fontSize: 22, fontWeight: FontWeight.w600, color: kInk, height: 1.2),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    data.book.translation,
                    style: const TextStyle(fontSize: 12, color: kMuted, fontStyle: FontStyle.italic),
                  ),
                  const SizedBox(height: 10),
                  const Text(
                    'Tap a word: American IPA + Polish.\nLong-press to save it to your glossary.',
                    style: TextStyle(fontSize: 13, color: kMuted, height: 1.35),
                  ),
                ],
              ),
            ),
            Expanded(
              child: GridView.builder(
                padding: const EdgeInsets.fromLTRB(16, 4, 16, 24),
                gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                  crossAxisCount: 4,
                  mainAxisSpacing: 10,
                  crossAxisSpacing: 10,
                  childAspectRatio: 1,
                ),
                itemCount: data.book.chapters.length,
                itemBuilder: (context, i) {
                  final ch = data.book.chapters[i];
                  return _ChapterTile(
                    number: ch.number,
                    verseCount: ch.verses.length,
                    onTap: () {
                      Navigator.of(context).push(MaterialPageRoute(
                        builder: (_) => ChapterScreen(data: data, chapter: ch, glossary: glossary),
                      ));
                    },
                  );
                },
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _ChapterTile extends StatelessWidget {
  final int number;
  final int verseCount;
  final VoidCallback onTap;
  const _ChapterTile({required this.number, required this.verseCount, required this.onTap});

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.white,
      borderRadius: BorderRadius.circular(14),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(14),
        child: Container(
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: const Color(0xFFE0D9C2)),
          ),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Text('$number', style: const TextStyle(fontSize: 26, fontWeight: FontWeight.w700, color: kInk)),
              const SizedBox(height: 4),
              Text('$verseCount v.', style: const TextStyle(fontSize: 11, color: kMuted)),
            ],
          ),
        ),
      ),
    );
  }
}

// ─── Chapter view ────────────────────────────────────────────────────────────
class ChapterScreen extends StatelessWidget {
  final BibleData data;
  final Chapter chapter;
  final Glossary glossary;
  const ChapterScreen({super.key, required this.data, required this.chapter, required this.glossary});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: Text('Matthew · Chapter ${chapter.number}')),
      body: SafeArea(
        child: ListView.builder(
          padding: const EdgeInsets.fromLTRB(18, 8, 18, 28),
          itemCount: chapter.verses.length,
          itemBuilder: (context, i) {
            final v = chapter.verses[i];
            return Padding(
              padding: const EdgeInsets.only(bottom: 14),
              child: _VerseLine(
                chapterNumber: chapter.number,
                verse: v,
                dict: data.dict,
                glossary: glossary,
              ),
            );
          },
        ),
      ),
    );
  }
}

class _VerseLine extends StatelessWidget {
  final int chapterNumber;
  final Verse verse;
  final Map<String, WordEntry> dict;
  final Glossary glossary;
  const _VerseLine({
    required this.chapterNumber,
    required this.verse,
    required this.dict,
    required this.glossary,
  });

  @override
  Widget build(BuildContext context) {
    final tokens = _tokenize(verse.text);
    final spans = <InlineSpan>[];
    spans.add(TextSpan(
      text: '${verse.number}  ',
      style: const TextStyle(
        color: kGold,
        fontSize: 13,
        fontWeight: FontWeight.w700,
        fontFeatures: [FontFeature.tabularFigures()],
      ),
    ));

    for (final tok in tokens) {
      if (tok.isWord) {
        final key = tok.lowerStripped;
        final entry = dict[key];
        spans.add(WidgetSpan(
          alignment: PlaceholderAlignment.baseline,
          baseline: TextBaseline.alphabetic,
          child: AnimatedBuilder(
            animation: glossary,
            builder: (context, _) {
              final saved = entry != null && glossary.contains(entry.word);
              return GestureDetector(
                behavior: HitTestBehavior.opaque,
                onTap: () => _showWord(context, tok.original, entry, tok.trailingPunctuation),
                onLongPress: () async {
                  if (entry == null) {
                    _showWord(context, tok.original, null, tok.trailingPunctuation);
                    return;
                  }
                  await HapticFeedback.mediumImpact();
                  await glossary.toggle(entry.word);
                  if (context.mounted) {
                    ScaffoldMessenger.of(context).showSnackBar(SnackBar(
                      duration: const Duration(milliseconds: 1400),
                      content: Text(saved
                          ? 'Removed "${entry.word}" from glossary'
                          : 'Saved "${entry.word}" to glossary'),
                    ));
                  }
                },
                child: Container(
                  decoration: BoxDecoration(
                    border: Border(
                      bottom: BorderSide(
                        color: saved ? kGold : const Color(0xFFE0D9C2),
                        width: saved ? 1.5 : 1.0,
                      ),
                    ),
                  ),
                  child: Text(
                    tok.original,
                    style: TextStyle(
                      fontSize: 17,
                      height: 1.55,
                      color: kInk,
                      fontWeight: saved ? FontWeight.w600 : FontWeight.w400,
                    ),
                  ),
                ),
              );
            },
          ),
        ));
        if (tok.trailingPunctuation.isNotEmpty) {
          spans.add(TextSpan(
            text: tok.trailingPunctuation,
            style: const TextStyle(fontSize: 17, height: 1.55, color: kInk),
          ));
        }
        spans.add(const TextSpan(
          text: ' ',
          style: TextStyle(fontSize: 17, height: 1.55, color: kInk),
        ));
      } else {
        spans.add(TextSpan(
          text: tok.original,
          style: const TextStyle(fontSize: 17, height: 1.55, color: kInk),
        ));
      }
    }

    return Text.rich(TextSpan(children: spans));
  }

  void _showWord(BuildContext context, String original, WordEntry? entry, String trailing) {
    showModalBottomSheet<void>(
      context: context,
      backgroundColor: kCream,
      showDragHandle: true,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(20))),
      builder: (ctx) {
        return Padding(
          padding: EdgeInsets.fromLTRB(22, 4, 22, 22 + MediaQuery.of(ctx).viewInsets.bottom),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                original.replaceAll(RegExp(r'[^A-Za-z\-\u2019\u2018\x27]'), ''),
                style: const TextStyle(fontSize: 28, fontWeight: FontWeight.w700, color: kInk),
              ),
              if (entry != null) ...[
                const SizedBox(height: 6),
                _CopyRow(label: 'IPA', value: '/${entry.ipa}/', style: const TextStyle(fontFamily: 'monospace', fontSize: 18, color: kAccent)),
                const SizedBox(height: 8),
                _CopyRow(label: 'PL', value: entry.pl, style: const TextStyle(fontSize: 18, color: kInk)),
                const SizedBox(height: 14),
                Row(children: [
                  const Icon(Icons.menu_book_rounded, size: 14, color: kMuted),
                  const SizedBox(width: 4),
                  Text('Matthew ${chapterNumber}:${verse.number}', style: const TextStyle(fontSize: 12, color: kMuted)),
                ]),
                const SizedBox(height: 14),
                AnimatedBuilder(
                  animation: glossary,
                  builder: (context, _) {
                    final saved = glossary.contains(entry.word);
                    return Row(children: [
                      Expanded(
                        child: FilledButton.icon(
                          onPressed: () async {
                            await HapticFeedback.selectionClick();
                            await glossary.toggle(entry.word);
                          },
                          icon: Icon(saved ? Icons.bookmark_remove_rounded : Icons.bookmark_add_rounded),
                          label: Text(saved ? 'Remove from glossary' : 'Save to glossary'),
                          style: FilledButton.styleFrom(
                            backgroundColor: saved ? kMuted : kAccent,
                            foregroundColor: Colors.white,
                            minimumSize: const Size.fromHeight(44),
                          ),
                        ),
                      ),
                    ]);
                  },
                ),
              ] else ...[
                const SizedBox(height: 12),
                const Text(
                  'No dictionary entry for this token.',
                  style: TextStyle(color: kMuted),
                ),
                const SizedBox(height: 6),
                const Text(
                  'If this looks like a word (not punctuation), please report it.',
                  style: TextStyle(fontSize: 12, color: kMuted),
                ),
              ],
            ],
          ),
        );
      },
    );
  }
}

class _CopyRow extends StatelessWidget {
  final String label;
  final String value;
  final TextStyle style;
  const _CopyRow({required this.label, required this.value, required this.style});

  @override
  Widget build(BuildContext context) {
    return InkWell(
      borderRadius: BorderRadius.circular(8),
      onTap: () async {
        await Clipboard.setData(ClipboardData(text: value));
        if (context.mounted) {
          ScaffoldMessenger.of(context).showSnackBar(SnackBar(
            duration: const Duration(milliseconds: 900),
            content: Text('Copied $label'),
          ));
        }
      },
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 4),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            SizedBox(
              width: 36,
              child: Text(label, style: const TextStyle(fontSize: 11, color: kMuted, fontWeight: FontWeight.w700)),
            ),
            Expanded(child: Text(value, style: style)),
          ],
        ),
      ),
    );
  }
}

// ─── Glossary ────────────────────────────────────────────────────────────────
class GlossaryScreen extends StatelessWidget {
  final BibleData data;
  final Glossary glossary;
  const GlossaryScreen({super.key, required this.data, required this.glossary});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Glossary')),
      body: AnimatedBuilder(
        animation: glossary,
        builder: (context, _) {
          final words = glossary.saved.toList()..sort();
          if (words.isEmpty) {
            return const Center(
              child: Padding(
                padding: EdgeInsets.all(32),
                child: Text(
                  'Your glossary is empty.\n\nLong-press a word in Matthew to save it here.',
                  textAlign: TextAlign.center,
                  style: TextStyle(color: kMuted, height: 1.4),
                ),
              ),
            );
          }
          return ListView(
            padding: const EdgeInsets.fromLTRB(0, 8, 0, 24),
            children: [
              _BookHeader(name: data.book.name, count: words.length),
              ...words.map((w) {
                final e = data.dict[w];
                return ListTile(
                  dense: true,
                  title: Text(w, style: const TextStyle(fontWeight: FontWeight.w600, color: kInk)),
                  subtitle: e == null
                      ? null
                      : Text('/${e.ipa}/  ·  ${e.pl}',
                          style: const TextStyle(fontSize: 13, color: kMuted)),
                  trailing: IconButton(
                    icon: const Icon(Icons.close_rounded, color: kMuted),
                    tooltip: 'Remove',
                    onPressed: () => glossary.toggle(w),
                  ),
                );
              }),
            ],
          );
        },
      ),
    );
  }
}

class _BookHeader extends StatelessWidget {
  final String name;
  final int count;
  const _BookHeader({required this.name, required this.count});
  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 12, 20, 6),
      child: Row(
        children: [
          Text(name.toUpperCase(),
              style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w700, letterSpacing: 1.2, color: kAccent)),
          const SizedBox(width: 8),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
            decoration: BoxDecoration(
              color: const Color(0xFFE8DFC4),
              borderRadius: BorderRadius.circular(12),
            ),
            child: Text('$count',
                style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w700, color: kInk)),
          ),
        ],
      ),
    );
  }
}

// ─── Tokenizer ───────────────────────────────────────────────────────────────
class _Tok {
  final String original;
  final bool isWord;
  final String lowerStripped;
  final String trailingPunctuation;
  _Tok.word(this.original, this.lowerStripped, this.trailingPunctuation) : isWord = true;
  _Tok.raw(this.original)
      : isWord = false,
        lowerStripped = '',
        trailingPunctuation = '';
}

final _wordRe = RegExp(r"[A-Za-z\u2019\u2018']+(?:-[A-Za-z\u2019\u2018']+)*");

List<_Tok> _tokenize(String text) {
  final tokens = <_Tok>[];
  int i = 0;
  while (i < text.length) {
    final match = _wordRe.matchAsPrefix(text, i);
    if (match != null) {
      final raw = match.group(0)!;
      int j = match.end;
      final trailStart = j;
      while (j < text.length && _isWordTrailingPunct(text[j])) {
        j++;
      }
      final trail = text.substring(trailStart, j);
      tokens.add(_Tok.word(raw, _normalize(raw), trail));
      i = j;
    } else {
      int j = i;
      while (j < text.length && _wordRe.matchAsPrefix(text, j) == null) {
        j++;
      }
      if (j == i) j++;
      tokens.add(_Tok.raw(text.substring(i, j)));
      i = j;
    }
  }
  return tokens;
}

bool _isWordTrailingPunct(String c) {
  // keep punctuation attached visually to the word (no leading space before it)
  return ',.;:!?)]}'.contains(c) || c == '\u2019' || c == '\u2018';
}

String _normalize(String w) {
  // Match the key used in dictionary.tsv (lowercased, apostrophes stripped).
  final lowered = w.toLowerCase();
  final buf = StringBuffer();
  for (final r in lowered.runes) {
    final ch = String.fromCharCode(r);
    if (RegExp(r'[a-z]').hasMatch(ch)) buf.write(ch);
  }
  return buf.toString();
}
