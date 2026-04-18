// Parse the full Douay-Rheims Bible (pg1581.txt) into bible.json.
// Output: { translation, books: [ { index, name, section, chapters: [...] } ] }
//
// Usage: node tools/extract_bible.cjs <pg1581.txt> <out.json>

const fs = require('fs');

const [, , txtPath, outPath] = process.argv;
if (!txtPath || !outPath) {
  console.error('usage: node extract_bible.cjs <pg1581.txt> <out.json>');
  process.exit(1);
}

const BIBLE_START_LINE = 160; // 1-based. Line 160 is "THE BOOK OF GENESIS".
const BIBLE_END_LINE = 140362; // before "THE PRAYER OF MANASSES..."

// Expected book names (in order) as they appear in "<Name> Chapter N" markers.
// Mapped with a section tag and a display label.
// Important: the detection uses the exact prefix before " Chapter N", so keep these identical.
const BOOKS = [
  // Old Testament
  { key: 'Genesis', display: 'Genesis', section: 'OT', group: 'Pentateuch' },
  { key: 'Exodus', display: 'Exodus', section: 'OT', group: 'Pentateuch' },
  { key: 'Leviticus', display: 'Leviticus', section: 'OT', group: 'Pentateuch' },
  { key: 'Numbers', display: 'Numbers', section: 'OT', group: 'Pentateuch' },
  { key: 'Deuteronomy', display: 'Deuteronomy', section: 'OT', group: 'Pentateuch' },
  { key: 'Josue', display: 'Josue (Joshua)', section: 'OT', group: 'Historical' },
  { key: 'Judges', display: 'Judges', section: 'OT', group: 'Historical' },
  { key: 'Ruth', display: 'Ruth', section: 'OT', group: 'Historical' },
  { key: '1 Kings', display: '1 Kings (1 Samuel)', section: 'OT', group: 'Historical' },
  { key: '2 Kings', display: '2 Kings (2 Samuel)', section: 'OT', group: 'Historical' },
  { key: '3 Kings', display: '3 Kings (1 Kings KJV)', section: 'OT', group: 'Historical' },
  { key: '4 Kings', display: '4 Kings (2 Kings KJV)', section: 'OT', group: 'Historical' },
  { key: '1 Paralipomenon', display: '1 Paralipomenon (1 Chronicles)', section: 'OT', group: 'Historical' },
  { key: '2 Paralipomenon', display: '2 Paralipomenon (2 Chronicles)', section: 'OT', group: 'Historical' },
  { key: '1 Esdras', display: '1 Esdras (Ezra)', section: 'OT', group: 'Historical' },
  { key: '2 Esdras', display: '2 Esdras (Nehemiah)', section: 'OT', group: 'Historical' },
  { key: 'Tobias', display: 'Tobias (Tobit)', section: 'OT', group: 'Historical' },
  { key: 'Judith', display: 'Judith', section: 'OT', group: 'Historical' },
  { key: 'Esther', display: 'Esther', section: 'OT', group: 'Historical' },
  { key: 'Job', display: 'Job', section: 'OT', group: 'Wisdom' },
  { key: 'Psalms', display: 'Psalms', section: 'OT', group: 'Wisdom' },
  { key: 'Proverbs', display: 'Proverbs', section: 'OT', group: 'Wisdom' },
  { key: 'Ecclesiastes', display: 'Ecclesiastes', section: 'OT', group: 'Wisdom' },
  { key: 'Canticle of Canticles', display: 'Canticle of Canticles', section: 'OT', group: 'Wisdom' },
  { key: 'Wisdom', display: 'Wisdom', section: 'OT', group: 'Wisdom' },
  { key: 'Ecclesiasticus', display: 'Ecclesiasticus (Sirach)', section: 'OT', group: 'Wisdom' },
  { key: 'Isaias', display: 'Isaias (Isaiah)', section: 'OT', group: 'Prophets' },
  { key: 'Jeremias', display: 'Jeremias (Jeremiah)', section: 'OT', group: 'Prophets' },
  { key: 'Lamentations', display: 'Lamentations', section: 'OT', group: 'Prophets' },
  { key: 'Baruch', display: 'Baruch', section: 'OT', group: 'Prophets' },
  { key: 'Ezechiel', display: 'Ezechiel (Ezekiel)', section: 'OT', group: 'Prophets' },
  { key: 'Daniel', display: 'Daniel', section: 'OT', group: 'Prophets' },
  { key: 'Osee', display: 'Osee (Hosea)', section: 'OT', group: 'Prophets' },
  { key: 'Joel', display: 'Joel', section: 'OT', group: 'Prophets' },
  { key: 'Amos', display: 'Amos', section: 'OT', group: 'Prophets' },
  { key: 'Abdias', display: 'Abdias (Obadiah)', section: 'OT', group: 'Prophets' },
  { key: 'Jonas', display: 'Jonas (Jonah)', section: 'OT', group: 'Prophets' },
  { key: 'Micheas', display: 'Micheas (Micah)', section: 'OT', group: 'Prophets' },
  { key: 'Nahum', display: 'Nahum', section: 'OT', group: 'Prophets' },
  { key: 'Habacuc', display: 'Habacuc (Habakkuk)', section: 'OT', group: 'Prophets' },
  { key: 'Sophonias', display: 'Sophonias (Zephaniah)', section: 'OT', group: 'Prophets' },
  { key: 'Aggeus', display: 'Aggeus (Haggai)', section: 'OT', group: 'Prophets' },
  { key: 'Zacharias', display: 'Zacharias (Zechariah)', section: 'OT', group: 'Prophets' },
  { key: 'Malachias', display: 'Malachias (Malachi)', section: 'OT', group: 'Prophets' },
  { key: '1 Machabees', display: '1 Machabees (1 Maccabees)', section: 'OT', group: 'Historical' },
  { key: '2 Machabees', display: '2 Machabees (2 Maccabees)', section: 'OT', group: 'Historical' },
  // New Testament
  { key: 'Matthew', display: 'Matthew', section: 'NT', group: 'Gospels' },
  { key: 'Mark', display: 'Mark', section: 'NT', group: 'Gospels' },
  { key: 'Luke', display: 'Luke', section: 'NT', group: 'Gospels' },
  { key: 'John', display: 'John', section: 'NT', group: 'Gospels' },
  { key: 'Acts', display: 'Acts', section: 'NT', group: 'Acts' },
  { key: 'Romans', display: 'Romans', section: 'NT', group: 'Epistles' },
  { key: '1 Corinthians', display: '1 Corinthians', section: 'NT', group: 'Epistles' },
  { key: '2 Corinthians', display: '2 Corinthians', section: 'NT', group: 'Epistles' },
  { key: 'Galatians', display: 'Galatians', section: 'NT', group: 'Epistles' },
  { key: 'Ephesians', display: 'Ephesians', section: 'NT', group: 'Epistles' },
  { key: 'Philippians', display: 'Philippians', section: 'NT', group: 'Epistles' },
  { key: 'Colossians', display: 'Colossians', section: 'NT', group: 'Epistles' },
  { key: '1 Thessalonians', display: '1 Thessalonians', section: 'NT', group: 'Epistles' },
  { key: '2 Thessalonians', display: '2 Thessalonians', section: 'NT', group: 'Epistles' },
  { key: '1 Timothy', display: '1 Timothy', section: 'NT', group: 'Epistles' },
  { key: '2 Timothy', display: '2 Timothy', section: 'NT', group: 'Epistles' },
  { key: 'Titus', display: 'Titus', section: 'NT', group: 'Epistles' },
  { key: 'Philemon', display: 'Philemon', section: 'NT', group: 'Epistles' },
  { key: 'Hebrews', display: 'Hebrews', section: 'NT', group: 'Epistles' },
  { key: 'James', display: 'James', section: 'NT', group: 'Epistles' },
  { key: '1 Peter', display: '1 Peter', section: 'NT', group: 'Epistles' },
  { key: '2 Peter', display: '2 Peter', section: 'NT', group: 'Epistles' },
  { key: '1 John', display: '1 John', section: 'NT', group: 'Epistles' },
  { key: '2 John', display: '2 John', section: 'NT', group: 'Epistles' },
  { key: '3 John', display: '3 John', section: 'NT', group: 'Epistles' },
  { key: 'Jude', display: 'Jude', section: 'NT', group: 'Epistles' },
  { key: 'Apocalypse', display: 'Apocalypse (Revelation)', section: 'NT', group: 'Apocalypse' },
];

const bookByKey = new Map(BOOKS.map((b, i) => [b.key, { ...b, index: i }]));

const raw = fs.readFileSync(txtPath, 'utf8').split(/\r?\n/);
const lines = raw.slice(BIBLE_START_LINE - 1, BIBLE_END_LINE);

const chapterRe = /^(.+?) Chapter (\d+)\s*$/;
const verseRe = /^(\d+):(\d+)\.\s+(.*)$/;

const books = BOOKS.map(b => ({ key: b.key, display: b.display, section: b.section, group: b.group, chapters: [] }));
const byKey = new Map(books.map(b => [b.key, b]));

let curBook = null;
let curChapter = null;
let curVerse = null;
let gathering = false;

function commit() {
  if (curVerse && curChapter) curChapter.verses.push(curVerse);
  curVerse = null; gathering = false;
}

for (const rawLine of lines) {
  const line = rawLine.replace(/\s+$/, '');
  const chMatch = chapterRe.exec(line);
  if (chMatch) {
    const name = chMatch[1].trim();
    const n = parseInt(chMatch[2], 10);
    if (bookByKey.has(name)) {
      commit();
      curBook = byKey.get(name);
      curChapter = { chapter: n, verses: [] };
      curBook.chapters.push(curChapter);
      continue;
    }
    // else it's a chapter line but unknown book name; ignore
  }
  const vMatch = verseRe.exec(line);
  if (vMatch) {
    commit();
    if (!curChapter) continue;
    curVerse = { v: parseInt(vMatch[2], 10), t: vMatch[3].trim() };
    gathering = true;
    continue;
  }
  if (gathering) {
    if (line.trim() === '') { gathering = false; continue; }
    curVerse.t += ' ' + line.trim();
    continue;
  }
}
commit();

// validate every book has at least one chapter
const missing = books.filter(b => b.chapters.length === 0);
if (missing.length) {
  console.error('Missing books:', missing.map(m => m.key).join(', '));
  process.exit(2);
}

const result = {
  translation: 'Douay-Rheims (Challoner 1752) - public domain',
  source: 'Project Gutenberg #1581',
  books: books.map((b, i) => ({
    index: i,
    key: b.key,
    name: b.display,
    section: b.section,
    group: b.group,
    chapters: b.chapters,
  })),
};

fs.writeFileSync(outPath, JSON.stringify(result));
const summary = result.books.map(b => `${b.key}:${b.chapters.length}`).join(' ');
console.error(`Extracted ${result.books.length} books:\n${summary}`);
const totalVerses = result.books.reduce((s, b) => s + b.chapters.reduce((s2, c) => s2 + c.verses.length, 0), 0);
console.error(`Total verses: ${totalVerses}`);
console.error(`File size: ${(fs.statSync(outPath).size / 1024).toFixed(0)} KB`);
