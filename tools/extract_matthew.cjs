// Node script: parse Douay-Rheims (pg1581.txt) and emit Matthew chapters 1-28
// as JSON { "chapters": [ { "chapter": 1, "verses": [ { "v": 1, "t": "..." }, ... ] }, ... ] }
//
// Usage: node tools/extract_matthew.js <path-to-pg1581.txt> <out.json>

const fs = require('fs');

const [, , txtPath, outPath] = process.argv;
if (!txtPath || !outPath) {
  console.error('usage: node extract_matthew.js <pg1581.txt> <out.json>');
  process.exit(1);
}

const all = fs.readFileSync(txtPath, 'utf8').split(/\r?\n/);

// Locate Matthew body: starts at "THE HOLY GOSPEL OF JESUS CHRIST ACCORDING TO SAINT MATTHEW"
// ends at "THE HOLY GOSPEL OF JESUS CHRIST ACCORDING TO ST. MARK"
let startIdx = -1, endIdx = -1;
for (let i = 0; i < all.length; i++) {
  const l = all[i];
  if (startIdx === -1 && /^THE HOLY GOSPEL OF JESUS CHRIST ACCORDING TO SAINT MATTHEW\s*$/.test(l)) startIdx = i;
  else if (startIdx !== -1 && /^THE HOLY GOSPEL OF JESUS CHRIST ACCORDING TO ST\. MARK\s*$/.test(l)) { endIdx = i; break; }
}
if (startIdx < 0 || endIdx < 0) throw new Error('Matthew bounds not found');

const lines = all.slice(startIdx, endIdx);

const chapters = []; // { chapter, verses: [{v,t}] }
let curChapter = null;
let curVerse = null;
let gatheringVerse = false;
const chapterRe = /^Matthew Chapter (\d+)\s*$/;
const verseStartRe = /^(\d+):(\d+)\.\s+(.*)$/;

function commitVerse() {
  if (curVerse && curChapter) {
    curChapter.verses.push(curVerse);
  }
  curVerse = null;
  gatheringVerse = false;
}

for (const raw of lines) {
  const line = raw.replace(/\s+$/, '');
  const mCh = chapterRe.exec(line);
  if (mCh) {
    commitVerse();
    curChapter = { chapter: parseInt(mCh[1], 10), verses: [] };
    chapters.push(curChapter);
    continue;
  }
  const mV = verseStartRe.exec(line);
  if (mV) {
    commitVerse();
    if (!curChapter) continue;
    curVerse = { v: parseInt(mV[2], 10), t: mV[3].trim() };
    gatheringVerse = true;
    continue;
  }
  if (gatheringVerse) {
    if (line.trim() === '') {
      // blank line ends verse gathering (commentary may follow)
      gatheringVerse = false;
      continue;
    }
    // continuation line of the current verse
    curVerse.t += ' ' + line.trim();
    continue;
  }
  // Otherwise: commentary / heading / etc. Ignore.
}
commitVerse();

// sanity
const summary = chapters.map(c => `${c.chapter}:${c.verses.length}`).join(' ');
console.error('Extracted', chapters.length, 'chapters:', summary);

fs.writeFileSync(outPath, JSON.stringify({ book: 'Matthew', translation: 'Douay-Rheims (Challoner 1752) - public domain', chapters }, null, 2));
console.error('Wrote', outPath);
