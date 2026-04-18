// Bible - Douay-Rheims. 73 books readable; Matthew has tappable words
// (IPA + Polish) and phrasal-verb highlights auto-saved to the glossary.
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart' show Clipboard, ClipboardData, HapticFeedback, rootBundle;
import 'package:shared_preferences/shared_preferences.dart';

const kCream = Color(0xFFF5EFE0);
const kInk = Color(0xFF1F1E1B);
const kAccent = Color(0xFF3A5A40);
const kGold = Color(0xFFB8860B);
const kMuted = Color(0xFF6B6A63);
const kPhrasal = Color(0xFF7B3F00);

const kMatthewKey = 'Matthew';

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
  final int index;
  final String key;
  final String name;
  final String section; // 'OT' | 'NT'
  final String group;
  final List<Chapter> chapters;
  const Book({
    required this.index,
    required this.key,
    required this.name,
    required this.section,
    required this.group,
    required this.chapters,
  });
}

class WordEntry {
  final String word;
  final String ipa;
  final String pl;
  const WordEntry(this.word, this.ipa, this.pl);
}

class PhrasalEntry {
  final int chapter;
  final int verse;
  final String phrase;
  final String pl;
  const PhrasalEntry(this.chapter, this.verse, this.phrase, this.pl);

  String get key => '$chapter:$verse:${phrase.toLowerCase()}';
}

class BibleData {
  final List<Book> books;
  final String translation;
  final Map<String, WordEntry> dict; // for Matthew
  final List<PhrasalEntry> phrasals; // for Matthew, in order
  const BibleData({
    required this.books,
    required this.translation,
    required this.dict,
    required this.phrasals,
  });

  Book get matthew => books.firstWhere((b) => b.key == kMatthewKey);
}

Future<BibleData> loadBibleData() async {
  final rawJson = await rootBundle.loadString('assets/bible.json');
  final data = json.decode(rawJson) as Map<String, dynamic>;
  final books = <Book>[];
  for (final b in (data['books'] as List)) {
    final chapters = <Chapter>[];
    for (final c in (b['chapters'] as List)) {
      final verses = <Verse>[];
      for (final v in (c['verses'] as List)) {
        verses.add(Verse((v['v'] as num).toInt(), v['t'] as String));
      }
      chapters.add(Chapter((c['chapter'] as num).toInt(), verses));
    }
    books.add(Book(
      index: (b['index'] as num).toInt(),
      key: b['key'] as String,
      name: b['name'] as String,
      section: b['section'] as String,
      group: b['group'] as String,
      chapters: chapters,
    ));
  }

  final rawTsv = await rootBundle.loadString('assets/dictionary.tsv');
  final dict = <String, WordEntry>{};
  for (final line in const LineSplitter().convert(rawTsv)) {
    if (line.trim().isEmpty) continue;
    final parts = line.split('\t');
    if (parts.length < 3) continue;
    final w = parts[0].trim();
    dict[w] = WordEntry(w, parts[1].trim(), parts[2].trim());
  }

  final rawPhr = await rootBundle.loadString('assets/phrasal_matthew.tsv');
  final phrasals = <PhrasalEntry>[];
  for (final line in const LineSplitter().convert(rawPhr)) {
    if (line.trim().isEmpty) continue;
    final parts = line.split('\t');
    if (parts.length < 4) continue;
    phrasals.add(PhrasalEntry(
      int.parse(parts[0].trim()),
      int.parse(parts[1].trim()),
      parts[2],
      parts[3].trim(),
    ));
  }

  return BibleData(
    books: books,
    translation: data['translation'] as String? ?? 'Douay-Rheims',
    dict: dict,
    phrasals: phrasals,
  );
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
      title: 'Bible · Douay-Rheims',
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

// ─── Home: book picker ───────────────────────────────────────────────────────
class HomeScreen extends StatelessWidget {
  final BibleData data;
  final Glossary glossary;
  const HomeScreen({super.key, required this.data, required this.glossary});

  @override
  Widget build(BuildContext context) {
    final ot = data.books.where((b) => b.section == 'OT').toList();
    final nt = data.books.where((b) => b.section == 'NT').toList();

    return Scaffold(
      appBar: AppBar(
        title: const Text('Bible', style: TextStyle(fontWeight: FontWeight.w600)),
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
        child: ListView(
          padding: const EdgeInsets.fromLTRB(20, 8, 20, 28),
          children: [
            const Text(
              'Douay-Rheims Bible',
              style: TextStyle(fontSize: 22, fontWeight: FontWeight.w600, color: kInk, height: 1.2),
            ),
            const SizedBox(height: 4),
            Text(
              data.translation,
              style: const TextStyle(fontSize: 12, color: kMuted, fontStyle: FontStyle.italic),
            ),
            const SizedBox(height: 10),
            const Text(
              'All 73 books readable. Matthew: tap words for IPA + Polish; phrasal verbs auto-save to the glossary.',
              style: TextStyle(fontSize: 13, color: kMuted, height: 1.35),
            ),
            const SizedBox(height: 18),
            _SectionHeader(title: 'Old Testament', count: ot.length),
            ..._groupedBooks(context, ot),
            const SizedBox(height: 10),
            _SectionHeader(title: 'New Testament', count: nt.length),
            ..._groupedBooks(context, nt),
          ],
        ),
      ),
    );
  }

  List<Widget> _groupedBooks(BuildContext context, List<Book> books) {
    final groups = <String, List<Book>>{};
    for (final b in books) {
      groups.putIfAbsent(b.group, () => []).add(b);
    }
    final out = <Widget>[];
    groups.forEach((group, list) {
      out.add(Padding(
        padding: const EdgeInsets.fromLTRB(4, 12, 4, 6),
        child: Text(
          group.toUpperCase(),
          style: const TextStyle(fontSize: 11, color: kMuted, letterSpacing: 1.2, fontWeight: FontWeight.w700),
        ),
      ));
      for (final b in list) {
        out.add(_BookTile(book: b, data: data, glossary: glossary));
      }
    });
    return out;
  }
}

class _SectionHeader extends StatelessWidget {
  final String title;
  final int count;
  const _SectionHeader({required this.title, required this.count});
  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(0, 8, 0, 0),
      child: Row(
        children: [
          Text(title.toUpperCase(),
              style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w800, letterSpacing: 1.3, color: kAccent)),
          const SizedBox(width: 10),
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

class _BookTile extends StatelessWidget {
  final Book book;
  final BibleData data;
  final Glossary glossary;
  const _BookTile({required this.book, required this.data, required this.glossary});

  @override
  Widget build(BuildContext context) {
    final isMatthew = book.key == kMatthewKey;
    return Padding(
      padding: const EdgeInsets.only(bottom: 6),
      child: Material(
        color: Colors.white,
        borderRadius: BorderRadius.circular(10),
        child: InkWell(
          borderRadius: BorderRadius.circular(10),
          onTap: () {
            Navigator.of(context).push(MaterialPageRoute(
              builder: (_) => BookScreen(book: book, data: data, glossary: glossary),
            ));
          },
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(10),
              border: Border.all(color: const Color(0xFFE0D9C2)),
            ),
            child: Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        book.name,
                        style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w600, color: kInk),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        '${book.chapters.length} chapter${book.chapters.length == 1 ? '' : 's'}',
                        style: const TextStyle(fontSize: 11, color: kMuted),
                      ),
                    ],
                  ),
                ),
                if (isMatthew) ...[
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                    decoration: BoxDecoration(
                      color: kAccent.withValues(alpha: 0.12),
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: const Text(
                      'IPA + PL',
                      style: TextStyle(fontSize: 10, color: kAccent, fontWeight: FontWeight.w700, letterSpacing: 0.5),
                    ),
                  ),
                  const SizedBox(width: 6),
                ],
                const Icon(Icons.chevron_right_rounded, color: kMuted),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

// ─── Book: chapter grid ──────────────────────────────────────────────────────
class BookScreen extends StatelessWidget {
  final Book book;
  final BibleData data;
  final Glossary glossary;
  const BookScreen({super.key, required this.book, required this.data, required this.glossary});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: Text(book.name, maxLines: 1, overflow: TextOverflow.ellipsis)),
      body: SafeArea(
        child: GridView.builder(
          padding: const EdgeInsets.fromLTRB(16, 10, 16, 24),
          gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
            crossAxisCount: 4,
            mainAxisSpacing: 10,
            crossAxisSpacing: 10,
            childAspectRatio: 1,
          ),
          itemCount: book.chapters.length,
          itemBuilder: (context, i) {
            final ch = book.chapters[i];
            return _ChapterTile(
              number: ch.number,
              verseCount: ch.verses.length,
              onTap: () {
                Navigator.of(context).push(MaterialPageRoute(
                  builder: (_) => ChapterScreen(
                    book: book,
                    data: data,
                    chapter: ch,
                    glossary: glossary,
                  ),
                ));
              },
            );
          },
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
  final Book book;
  final BibleData data;
  final Chapter chapter;
  final Glossary glossary;
  const ChapterScreen({
    super.key,
    required this.book,
    required this.data,
    required this.chapter,
    required this.glossary,
  });

  @override
  Widget build(BuildContext context) {
    final isMatthew = book.key == kMatthewKey;
    // Phrasals that occur in this chapter (sorted by verse)
    final phrasals = isMatthew
        ? data.phrasals.where((p) => p.chapter == chapter.number).toList()
        : const <PhrasalEntry>[];

    return Scaffold(
      appBar: AppBar(title: Text('${book.name} · ${chapter.number}')),
      body: SafeArea(
        child: ListView.builder(
          padding: const EdgeInsets.fromLTRB(18, 8, 18, 28),
          itemCount: chapter.verses.length,
          itemBuilder: (context, i) {
            final v = chapter.verses[i];
            final versePhrasals =
                phrasals.where((p) => p.verse == v.number).toList();
            return Padding(
              padding: const EdgeInsets.only(bottom: 14),
              child: _VerseLine(
                bookName: book.name,
                chapterNumber: chapter.number,
                verse: v,
                dict: isMatthew ? data.dict : const {},
                phrasals: versePhrasals,
                glossary: glossary,
                tappable: isMatthew,
              ),
            );
          },
        ),
      ),
    );
  }
}

class _VerseLine extends StatelessWidget {
  final String bookName;
  final int chapterNumber;
  final Verse verse;
  final Map<String, WordEntry> dict;
  final List<PhrasalEntry> phrasals;
  final Glossary glossary;
  final bool tappable;

  const _VerseLine({
    required this.bookName,
    required this.chapterNumber,
    required this.verse,
    required this.dict,
    required this.phrasals,
    required this.glossary,
    required this.tappable,
  });

  @override
  Widget build(BuildContext context) {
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

    if (!tappable) {
      spans.add(TextSpan(
        text: verse.text,
        style: const TextStyle(fontSize: 17, height: 1.55, color: kInk),
      ));
      return Text.rich(TextSpan(children: spans));
    }

    // Pre-compute phrasal match ranges (char offsets in verse.text) by scanning
    // for the exact phrase strings. Phrases stored case-preserved; we match
    // case-insensitively but keep original char offsets.
    final lowerText = verse.text.toLowerCase();
    // ranges: list of (startChar, endChar, phrasal)
    final ranges = <_PhrasalRange>[];
    for (final p in phrasals) {
      final needle = p.phrase.toLowerCase();
      int from = 0;
      while (true) {
        final idx = lowerText.indexOf(needle, from);
        if (idx < 0) break;
        ranges.add(_PhrasalRange(idx, idx + needle.length, p));
        from = idx + needle.length;
      }
    }
    ranges.sort((a, b) => a.start.compareTo(b.start));
    // Remove overlaps (keep earliest).
    final filtered = <_PhrasalRange>[];
    int lastEnd = -1;
    for (final r in ranges) {
      if (r.start < lastEnd) continue;
      filtered.add(r);
      lastEnd = r.end;
    }

    final tokens = _tokenize(verse.text);

    for (final tok in tokens) {
      if (!tok.isWord) {
        spans.add(TextSpan(
          text: tok.original,
          style: const TextStyle(fontSize: 17, height: 1.55, color: kInk),
        ));
        continue;
      }
      final inPhrasal = filtered.any((r) => tok.start >= r.start && tok.end <= r.end);
      final phrasalHere =
          filtered.firstWhere((r) => tok.start >= r.start && tok.end <= r.end,
              orElse: () => _PhrasalRange(-1, -1, const PhrasalEntry(0, 0, '', '')));

      final key = tok.lowerStripped;
      final entry = dict[key];
      spans.add(WidgetSpan(
        alignment: PlaceholderAlignment.baseline,
        baseline: TextBaseline.alphabetic,
        child: AnimatedBuilder(
          animation: glossary,
          builder: (context, _) {
            final saved = entry != null && glossary.contains(entry.word);
            final underlineColor = inPhrasal
                ? kPhrasal
                : (saved ? kGold : const Color(0xFFE0D9C2));
            final underlineWidth = inPhrasal ? 1.8 : (saved ? 1.5 : 1.0);
            return GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTap: () {
                if (inPhrasal && phrasalHere.phrasal.phrase.isNotEmpty) {
                  _showPhrasal(context, phrasalHere.phrasal);
                } else {
                  _showWord(context, tok.original, entry);
                }
              },
              onLongPress: () async {
                if (entry == null) {
                  _showWord(context, tok.original, null);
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
                      color: underlineColor,
                      width: underlineWidth,
                    ),
                  ),
                ),
                child: Text(
                  tok.original,
                  style: TextStyle(
                    fontSize: 17,
                    height: 1.55,
                    color: inPhrasal ? kPhrasal : kInk,
                    fontWeight: (saved || inPhrasal) ? FontWeight.w600 : FontWeight.w400,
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
    }

    return Text.rich(TextSpan(children: spans));
  }

  void _showPhrasal(BuildContext context, PhrasalEntry p) {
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
              Row(
                children: [
                  const Icon(Icons.link_rounded, size: 18, color: kPhrasal),
                  const SizedBox(width: 6),
                  const Text('PHRASAL VERB',
                      style: TextStyle(fontSize: 11, color: kPhrasal, letterSpacing: 1.3, fontWeight: FontWeight.w800)),
                ],
              ),
              const SizedBox(height: 8),
              Text(p.phrase,
                  style: const TextStyle(fontSize: 26, fontWeight: FontWeight.w700, color: kInk)),
              const SizedBox(height: 8),
              _CopyRow(label: 'PL', value: p.pl, style: const TextStyle(fontSize: 18, color: kInk)),
              const SizedBox(height: 12),
              Row(children: [
                const Icon(Icons.menu_book_rounded, size: 14, color: kMuted),
                const SizedBox(width: 4),
                Text('$bookName $chapterNumber:${p.verse}', style: const TextStyle(fontSize: 12, color: kMuted)),
              ]),
              const SizedBox(height: 14),
              const Text(
                'Auto-saved to glossary by chapter.',
                style: TextStyle(fontSize: 12, color: kMuted, fontStyle: FontStyle.italic),
              ),
            ],
          ),
        );
      },
    );
  }

  void _showWord(BuildContext context, String original, WordEntry? entry) {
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
                  Text('$bookName $chapterNumber:${verse.number}', style: const TextStyle(fontSize: 12, color: kMuted)),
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
              ],
            ],
          ),
        );
      },
    );
  }
}

class _PhrasalRange {
  final int start;
  final int end;
  final PhrasalEntry phrasal;
  const _PhrasalRange(this.start, this.end, this.phrasal);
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
    // Phrasal verbs grouped by chapter (Matthew only, auto-populated)
    final phrasalByChapter = <int, List<PhrasalEntry>>{};
    for (final p in data.phrasals) {
      phrasalByChapter.putIfAbsent(p.chapter, () => []).add(p);
    }
    final phrasalChapters = phrasalByChapter.keys.toList()..sort();

    return Scaffold(
      appBar: AppBar(title: const Text('Glossary')),
      body: AnimatedBuilder(
        animation: glossary,
        builder: (context, _) {
          final words = glossary.saved.toList()..sort();
          return ListView(
            padding: const EdgeInsets.fromLTRB(0, 4, 0, 24),
            children: [
              _GlossarySection(title: 'Saved Words · Matthew', count: words.length),
              if (words.isEmpty)
                const Padding(
                  padding: EdgeInsets.fromLTRB(20, 8, 20, 16),
                  child: Text(
                    'Long-press a word in Matthew to save it here.',
                    style: TextStyle(color: kMuted, height: 1.4, fontSize: 13),
                  ),
                )
              else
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
              const SizedBox(height: 8),
              _GlossarySection(
                title: 'Phrasal Verbs · Matthew',
                count: data.phrasals.length,
                subtitle: 'Auto, grouped by chapter',
              ),
              ...phrasalChapters.map((ch) {
                final entries = phrasalByChapter[ch]!;
                return ExpansionTile(
                  tilePadding: const EdgeInsets.symmetric(horizontal: 20),
                  title: Text('Chapter $ch',
                      style: const TextStyle(fontWeight: FontWeight.w700, color: kInk)),
                  subtitle: Text('${entries.length} phrase${entries.length == 1 ? '' : 's'}',
                      style: const TextStyle(fontSize: 12, color: kMuted)),
                  childrenPadding: const EdgeInsets.only(bottom: 8),
                  children: entries.map((p) {
                    return ListTile(
                      dense: true,
                      contentPadding: const EdgeInsets.symmetric(horizontal: 28, vertical: 0),
                      leading: SizedBox(
                        width: 28,
                        child: Text('${p.verse}',
                            style: const TextStyle(fontSize: 12, color: kGold, fontWeight: FontWeight.w700)),
                      ),
                      title: Text(p.phrase,
                          style: const TextStyle(fontWeight: FontWeight.w600, color: kPhrasal)),
                      subtitle: Text(p.pl, style: const TextStyle(fontSize: 13, color: kMuted)),
                    );
                  }).toList(),
                );
              }),
            ],
          );
        },
      ),
    );
  }
}

class _GlossarySection extends StatelessWidget {
  final String title;
  final int count;
  final String? subtitle;
  const _GlossarySection({required this.title, required this.count, this.subtitle});
  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 14, 20, 6),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Text(title.toUpperCase(),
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
          if (subtitle != null) ...[
            const SizedBox(height: 2),
            Text(subtitle!,
                style: const TextStyle(fontSize: 11, color: kMuted, fontStyle: FontStyle.italic)),
          ],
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
  final int start;
  final int end;
  _Tok.word(this.original, this.lowerStripped, this.trailingPunctuation, this.start, this.end) : isWord = true;
  _Tok.raw(this.original, this.start, this.end)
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
      final wordEnd = match.end;
      int j = wordEnd;
      while (j < text.length && _isWordTrailingPunct(text[j])) {
        j++;
      }
      final trail = text.substring(wordEnd, j);
      tokens.add(_Tok.word(raw, _normalize(raw), trail, i, wordEnd));
      i = j;
    } else {
      int j = i;
      while (j < text.length && _wordRe.matchAsPrefix(text, j) == null) {
        j++;
      }
      if (j == i) j++;
      tokens.add(_Tok.raw(text.substring(i, j), i, j));
      i = j;
    }
  }
  return tokens;
}

bool _isWordTrailingPunct(String c) {
  return ',.;:!?)]}'.contains(c) || c == '\u2019' || c == '\u2018';
}

String _normalize(String w) {
  final lowered = w.toLowerCase();
  final buf = StringBuffer();
  for (final r in lowered.runes) {
    final ch = String.fromCharCode(r);
    if (RegExp(r'[a-z]').hasMatch(ch)) buf.write(ch);
  }
  return buf.toString();
}
