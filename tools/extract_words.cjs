// Extract unique word forms (lowercased, stripped of punctuation) from Matthew JSON.
// Output: words.txt sorted by frequency desc.
const fs = require('fs');
const [, , jsonPath, outPath] = process.argv;
const data = JSON.parse(fs.readFileSync(jsonPath, 'utf8'));
const counts = new Map();
for (const ch of data.chapters) {
  for (const v of ch.verses) {
    for (const tok of v.t.split(/\s+/)) {
      const w = tok.toLowerCase().replace(/[^a-z']+/g, '');
      if (!w) continue;
      if (w.length === 1 && !/[ai]/.test(w)) continue; // keep a, i
      counts.set(w, (counts.get(w) || 0) + 1);
    }
  }
}
const list = [...counts.entries()].sort((a, b) => b[1] - a[1]);
fs.writeFileSync(outPath, list.map(([w, c]) => `${c}\t${w}`).join('\n') + '\n');
console.error('Unique words:', list.length, 'Total tokens:', list.reduce((s, [, c]) => s + c, 0));
