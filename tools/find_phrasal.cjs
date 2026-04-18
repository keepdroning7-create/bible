// Scan Matthew (matthew.json) for phrasal verb occurrences using a curated map.
// Output TSV: chapter\tverse\tphrase\tpolish
//
// Usage: node tools/find_phrasal.cjs <matthew.json> <out.tsv>

const fs = require('fs');

const [, , inPath, outPath] = process.argv;
if (!inPath || !outPath) {
  console.error('usage: node find_phrasal.cjs <matthew.json> <out.tsv>');
  process.exit(1);
}

// Curated list of phrasal verbs / multi-word verbal phrases that appear in
// Douay-Rheims Matthew, with contextual Polish translations.
// Verb infinitives are listed as bases; we inflect common forms at runtime.
// Form set per verb base:
//   - lemma (cast), -s (casts), -ed (casted → handled specially), -ing (casting)
// For irregulars, list all forms explicitly in "forms".
const PHRASAL_VERBS = [
  // cast
  { forms: ['cast', 'casts', 'casting'], particle: 'out', pl: 'wyrzucić, wypędzić' },
  { forms: ['cast', 'casts', 'casting'], particle: 'down', pl: 'zrzucić, strącić' },
  { forms: ['cast', 'casts', 'casting'], particle: 'forth', pl: 'wyrzucić, wyrzucać' },
  { forms: ['cast', 'casts', 'casting'], particle: 'away', pl: 'odrzucić, wyrzucić' },
  { forms: ['cast', 'casts', 'casting'], particle: 'in', pl: 'wrzucić' },
  // bring
  { forms: ['bring', 'brings', 'brought', 'bringing'], particle: 'forth', pl: 'wydać, urodzić, wyprowadzić' },
  { forms: ['bring', 'brings', 'brought', 'bringing'], particle: 'up', pl: 'wychować, wyprowadzić' },
  { forms: ['bring', 'brings', 'brought', 'bringing'], particle: 'in', pl: 'wprowadzić' },
  { forms: ['bring', 'brings', 'brought', 'bringing'], particle: 'back', pl: 'przywrócić, sprowadzić z powrotem' },
  // come
  { forms: ['come', 'comes', 'came', 'coming'], particle: 'down', pl: 'zstąpić, zejść' },
  { forms: ['come', 'comes', 'came', 'coming'], particle: 'forth', pl: 'wyjść, wynijść' },
  { forms: ['come', 'comes', 'came', 'coming'], particle: 'up', pl: 'przyjść, wstąpić' },
  { forms: ['come', 'comes', 'came', 'coming'], particle: 'out', pl: 'wyjść' },
  { forms: ['come', 'comes', 'came', 'coming'], particle: 'in', pl: 'wejść' },
  { forms: ['come', 'comes', 'came', 'coming'], particle: 'near', pl: 'zbliżyć się' },
  { forms: ['come', 'comes', 'came', 'coming'], particle: 'nigh', pl: 'zbliżyć się' },
  { forms: ['come', 'comes', 'came', 'coming'], particle: 'upon', pl: 'nadejść na, przyjść na' },
  { forms: ['come', 'comes', 'came', 'coming'], particle: 'unto', pl: 'przyjść do' },
  { forms: ['come', 'comes', 'came', 'coming'], particle: 'together', pl: 'zejść się, zgromadzić się' },
  { forms: ['come', 'comes', 'came', 'coming'], particle: 'after', pl: 'pójść za' },
  { forms: ['come', 'comes', 'came', 'coming'], particle: 'to pass', pl: 'stać się, wydarzyć się' },
  { forms: ['come', 'comes', 'came', 'coming'], particle: 'again', pl: 'powrócić, przyjść znów' },
  // go
  { forms: ['go', 'goes', 'went', 'going', 'gone'], particle: 'away', pl: 'odejść' },
  { forms: ['go', 'goes', 'went', 'going', 'gone'], particle: 'forth', pl: 'wyruszyć, wyjść' },
  { forms: ['go', 'goes', 'went', 'going', 'gone'], particle: 'up', pl: 'wstąpić, pójść w górę' },
  { forms: ['go', 'goes', 'went', 'going', 'gone'], particle: 'down', pl: 'zejść, pójść w dół' },
  { forms: ['go', 'goes', 'went', 'going', 'gone'], particle: 'out', pl: 'wyjść' },
  { forms: ['go', 'goes', 'went', 'going', 'gone'], particle: 'in', pl: 'wejść' },
  { forms: ['go', 'goes', 'went', 'going', 'gone'], particle: 'into', pl: 'wejść do' },
  { forms: ['go', 'goes', 'went', 'going', 'gone'], particle: 'after', pl: 'pójść za' },
  { forms: ['go', 'goes', 'went', 'going', 'gone'], particle: 'before', pl: 'poprzedzać, iść przed' },
  { forms: ['go', 'goes', 'went', 'going', 'gone'], particle: 'back', pl: 'wracać, zawrócić' },
  { forms: ['go', 'goes', 'went', 'going', 'gone'], particle: 'about', pl: 'obchodzić, krążyć' },
  { forms: ['go', 'goes', 'went', 'going', 'gone'], particle: 'away from', pl: 'odejść od' },
  // put
  { forms: ['put', 'puts', 'putting'], particle: 'on', pl: 'włożyć, przyoblec' },
  { forms: ['put', 'puts', 'putting'], particle: 'off', pl: 'zdjąć, odłożyć' },
  { forms: ['put', 'puts', 'putting'], particle: 'away', pl: 'odprawić, oddalić (żonę)' },
  { forms: ['put', 'puts', 'putting'], particle: 'forth', pl: 'wyciągnąć, wydać (liście), wypuścić' },
  { forms: ['put', 'puts', 'putting'], particle: 'to death', pl: 'zabić, skazać na śmierć' },
  { forms: ['put', 'puts', 'putting'], particle: 'up', pl: 'schować (miecz), włożyć' },
  { forms: ['put', 'puts', 'putting'], particle: 'down', pl: 'strącić, pozbawić' },
  { forms: ['put', 'puts', 'putting'], particle: 'out', pl: 'wyrzucić, zgasić' },
  // fall
  { forms: ['fall', 'falls', 'fell', 'falling', 'fallen'], particle: 'down', pl: 'upaść, paść na twarz' },
  { forms: ['fall', 'falls', 'fell', 'falling', 'fallen'], particle: 'away', pl: 'odpaść, odejść' },
  { forms: ['fall', 'falls', 'fell', 'falling', 'fallen'], particle: 'upon', pl: 'paść na, napaść na' },
  { forms: ['fall', 'falls', 'fell', 'falling', 'fallen'], particle: 'into', pl: 'wpaść w' },
  { forms: ['fall', 'falls', 'fell', 'falling', 'fallen'], particle: 'asleep', pl: 'zasnąć, umrzeć' },
  // take
  { forms: ['take', 'takes', 'took', 'taking', 'taken'], particle: 'up', pl: 'podnieść, zabrać' },
  { forms: ['take', 'takes', 'took', 'taking', 'taken'], particle: 'away', pl: 'zabrać, odebrać' },
  { forms: ['take', 'takes', 'took', 'taking', 'taken'], particle: 'heed', pl: 'uważać, mieć się na baczności' },
  { forms: ['take', 'takes', 'took', 'taking', 'taken'], particle: 'hold', pl: 'chwycić, pochwycić' },
  { forms: ['take', 'takes', 'took', 'taking', 'taken'], particle: 'counsel', pl: 'naradzać się' },
  { forms: ['take', 'takes', 'took', 'taking', 'taken'], particle: 'thought', pl: 'troszczyć się, martwić się' },
  // lay
  { forms: ['lay', 'lays', 'laid', 'laying'], particle: 'hold', pl: 'chwycić, ująć' },
  { forms: ['lay', 'lays', 'laid', 'laying'], particle: 'down', pl: 'złożyć, położyć' },
  { forms: ['lay', 'lays', 'laid', 'laying'], particle: 'up', pl: 'odłożyć, zgromadzić (skarby)' },
  { forms: ['lay', 'lays', 'laid', 'laying'], particle: 'hands on', pl: 'położyć ręce na, pojmać' },
  { forms: ['lay', 'lays', 'laid', 'laying'], particle: 'aside', pl: 'odłożyć, porzucić' },
  // draw
  { forms: ['draw', 'draws', 'drew', 'drawing', 'drawn'], particle: 'near', pl: 'zbliżyć się' },
  { forms: ['draw', 'draws', 'drew', 'drawing', 'drawn'], particle: 'nigh', pl: 'zbliżyć się' },
  { forms: ['draw', 'draws', 'drew', 'drawing', 'drawn'], particle: 'away', pl: 'odciągnąć' },
  // cry
  { forms: ['cry', 'cries', 'cried', 'crying'], particle: 'out', pl: 'zawołać, krzyknąć' },
  { forms: ['cry', 'cries', 'cried', 'crying'], particle: 'aloud', pl: 'wołać głośno' },
  // pass
  { forms: ['pass', 'passes', 'passed', 'passing'], particle: 'by', pl: 'przejść obok, minąć' },
  { forms: ['pass', 'passes', 'passed', 'passing'], particle: 'away', pl: 'przeminąć' },
  { forms: ['pass', 'passes', 'passed', 'passing'], particle: 'over', pl: 'pominąć, przejść przez' },
  { forms: ['pass', 'passes', 'passed', 'passing'], particle: 'through', pl: 'przejść przez' },
  // pour
  { forms: ['pour', 'pours', 'poured', 'pouring'], particle: 'out', pl: 'wylać, wylewać' },
  // send
  { forms: ['send', 'sends', 'sent', 'sending'], particle: 'forth', pl: 'posłać, wyprawić' },
  { forms: ['send', 'sends', 'sent', 'sending'], particle: 'away', pl: 'odesłać, odprawić' },
  { forms: ['send', 'sends', 'sent', 'sending'], particle: 'out', pl: 'wysłać' },
  { forms: ['send', 'sends', 'sent', 'sending'], particle: 'before', pl: 'wysłać przed sobą' },
  // shut
  { forms: ['shut', 'shuts', 'shutting'], particle: 'up', pl: 'zamknąć, uwięzić' },
  { forms: ['shut', 'shuts', 'shutting'], particle: 'out', pl: 'wykluczyć, zamknąć dostęp' },
  // make
  { forms: ['make', 'makes', 'made', 'making'], particle: 'ready', pl: 'przygotować' },
  { forms: ['make', 'makes', 'made', 'making'], particle: 'haste', pl: 'spieszyć się' },
  { forms: ['make', 'makes', 'made', 'making'], particle: 'clean', pl: 'oczyścić' },
  { forms: ['make', 'makes', 'made', 'making'], particle: 'whole', pl: 'uzdrowić' },
  { forms: ['make', 'makes', 'made', 'making'], particle: 'merchandise', pl: 'kupczyć, handlować' },
  // gather
  { forms: ['gather', 'gathers', 'gathered', 'gathering'], particle: 'together', pl: 'zgromadzić, zebrać' },
  { forms: ['gather', 'gathers', 'gathered', 'gathering'], particle: 'up', pl: 'pozbierać' },
  // lift
  { forms: ['lift', 'lifts', 'lifted', 'lifting'], particle: 'up', pl: 'podnieść, wznieść' },
  // break
  { forms: ['break', 'breaks', 'broke', 'breaking', 'broken'], particle: 'forth', pl: 'wybuchnąć, wyrwać się' },
  { forms: ['break', 'breaks', 'broke', 'breaking', 'broken'], particle: 'down', pl: 'zburzyć, rozwalić' },
  { forms: ['break', 'breaks', 'broke', 'breaking', 'broken'], particle: 'through', pl: 'przebić się, przedrzeć' },
  // stand
  { forms: ['stand', 'stands', 'stood', 'standing'], particle: 'up', pl: 'wstać, powstać' },
  { forms: ['stand', 'stands', 'stood', 'standing'], particle: 'still', pl: 'stanąć, zatrzymać się' },
  { forms: ['stand', 'stands', 'stood', 'standing'], particle: 'by', pl: 'stać obok' },
  { forms: ['stand', 'stands', 'stood', 'standing'], particle: 'fast', pl: 'trwać, wytrwać' },
  // sit
  { forms: ['sit', 'sits', 'sat', 'sitting'], particle: 'down', pl: 'usiąść' },
  { forms: ['sit', 'sits', 'sat', 'sitting'], particle: 'at meat', pl: 'zasiąść do stołu' },
  // rise
  { forms: ['rise', 'rises', 'rose', 'rising', 'risen'], particle: 'up', pl: 'powstać, wstać' },
  { forms: ['rise', 'rises', 'rose', 'rising', 'risen'], particle: 'again', pl: 'powstać z martwych' },
  // hold
  { forms: ['hold', 'holds', 'held', 'holding'], particle: 'fast', pl: 'trzymać mocno, zachować' },
  { forms: ['hold', 'holds', 'held', 'holding'], particle: 'forth', pl: 'wyciągnąć, podać' },
  { forms: ['hold', 'holds', 'held', 'holding'], particle: 'peace', pl: 'milczeć, zamilknąć' },
  { forms: ['hold', 'holds', 'held', 'holding'], particle: 'his peace', pl: 'zamilczeć, milczeć' },
  { forms: ['hold', 'holds', 'held', 'holding'], particle: 'their peace', pl: 'milczeć, zamilczeć' },
  // turn
  { forms: ['turn', 'turns', 'turned', 'turning'], particle: 'away', pl: 'odwrócić się, odejść' },
  { forms: ['turn', 'turns', 'turned', 'turning'], particle: 'back', pl: 'zawrócić' },
  { forms: ['turn', 'turns', 'turned', 'turning'], particle: 'aside', pl: 'zboczyć, odejść na bok' },
  // look
  { forms: ['look', 'looks', 'looked', 'looking'], particle: 'up', pl: 'spojrzeć w górę, podnieść oczy' },
  { forms: ['look', 'looks', 'looked', 'looking'], particle: 'upon', pl: 'spojrzeć na' },
  { forms: ['look', 'looks', 'looked', 'looking'], particle: 'back', pl: 'obejrzeć się' },
  // beware
  { forms: ['beware', 'bewares', 'bewared', 'bewaring'], particle: 'of', pl: 'strzec się, wystrzegać się' },
  // depart
  { forms: ['depart', 'departs', 'departed', 'departing'], particle: 'from', pl: 'odejść od, odstąpić od' },
  // give
  { forms: ['give', 'gives', 'gave', 'giving', 'given'], particle: 'up', pl: 'wydać, oddać (ducha)' },
  { forms: ['give', 'gives', 'gave', 'giving', 'given'], particle: 'over', pl: 'wydać, oddać' },
  { forms: ['give', 'gives', 'gave', 'giving', 'given'], particle: 'thanks', pl: 'dziękować' },
  { forms: ['give', 'gives', 'gave', 'giving', 'given'], particle: 'heed', pl: 'baczyć, uważać' },
  { forms: ['give', 'gives', 'gave', 'giving', 'given'], particle: 'back', pl: 'zwrócić, oddać' },
  // set
  { forms: ['set', 'sets', 'setting'], particle: 'forth', pl: 'wystawić, przedstawić' },
  { forms: ['set', 'sets', 'setting'], particle: 'down', pl: 'posadzić, usadowić' },
  { forms: ['set', 'sets', 'setting'], particle: 'up', pl: 'postawić, wznieść' },
  { forms: ['set', 'sets', 'setting'], particle: 'at nought', pl: 'lekceważyć, wzgardzić' },
  { forms: ['set', 'sets', 'setting'], particle: 'on fire', pl: 'podpalić, zapalić' },
  // fill
  { forms: ['fill', 'fills', 'filled', 'filling'], particle: 'up', pl: 'napełnić, wypełnić' },
  // enter
  { forms: ['enter', 'enters', 'entered', 'entering'], particle: 'in', pl: 'wejść' },
  { forms: ['enter', 'enters', 'entered', 'entering'], particle: 'into', pl: 'wejść do' },
  // run
  { forms: ['run', 'runs', 'ran', 'running'], particle: 'after', pl: 'biec za, gonić' },
  { forms: ['run', 'runs', 'ran', 'running'], particle: 'away', pl: 'uciec' },
  // deliver
  { forms: ['deliver', 'delivers', 'delivered', 'delivering'], particle: 'up', pl: 'wydać, przekazać' },
  { forms: ['deliver', 'delivers', 'delivered', 'delivering'], particle: 'over', pl: 'wydać, przekazać' },
  // eat
  { forms: ['eat', 'eats', 'ate', 'eating', 'eaten'], particle: 'up', pl: 'pożreć, zjeść' },
  // flee
  { forms: ['flee', 'flees', 'fled', 'fleeing'], particle: 'away', pl: 'uciec, umknąć' },
  { forms: ['flee', 'flees', 'fled', 'fleeing'], particle: 'into', pl: 'uciec do' },
  // bow
  { forms: ['bow', 'bows', 'bowed', 'bowing'], particle: 'down', pl: 'pokłonić się, skłonić się' },
  // open
  { forms: ['open', 'opens', 'opened', 'opening'], particle: 'up', pl: 'otworzyć' },
  // seek
  { forms: ['seek', 'seeks', 'sought', 'seeking'], particle: 'after', pl: 'poszukiwać, dążyć do' },
  // walk
  { forms: ['walk', 'walks', 'walked', 'walking'], particle: 'by', pl: 'iść obok, przechodzić' },
  { forms: ['walk', 'walks', 'walked', 'walking'], particle: 'away', pl: 'odejść' },
  // follow
  { forms: ['follow', 'follows', 'followed', 'following'], particle: 'after', pl: 'podążać za, iść za' },
  // reach
  { forms: ['reach', 'reaches', 'reached', 'reaching'], particle: 'forth', pl: 'wyciągnąć (rękę)' },
  // gird
  { forms: ['gird', 'girds', 'girded', 'girding'], particle: 'up', pl: 'przepasać (biodra)' },
  // hide
  { forms: ['hide', 'hides', 'hid', 'hiding', 'hidden'], particle: 'away', pl: 'ukryć, schować' },
  // wipe
  { forms: ['wipe', 'wipes', 'wiped', 'wiping'], particle: 'away', pl: 'otrzeć, ścierać' },
  // shake
  { forms: ['shake', 'shakes', 'shook', 'shaking', 'shaken'], particle: 'off', pl: 'strząsnąć' },
  // answer
  { forms: ['answer', 'answers', 'answered', 'answering'], particle: 'again', pl: 'odpowiedzieć (z powrotem)' },
  // cleave
  { forms: ['cleave', 'cleaves', 'cleaved', 'cleaving', 'clave'], particle: 'unto', pl: 'przylgnąć do, trzymać się' },
  // receive
  { forms: ['receive', 'receives', 'received', 'receiving'], particle: 'up', pl: 'przyjąć (do siebie)' },
  // behold (interjection, but "look"-like)
  // watch
  { forms: ['watch', 'watches', 'watched', 'watching'], particle: 'over', pl: 'czuwać nad, strzec' },
];

const raw = fs.readFileSync(inPath, 'utf8');
const matthew = JSON.parse(raw);

const out = [];

// Build a tokenizer that preserves original case and indexes word positions.
const wordRe = /[A-Za-z\u2019\u2018']+(?:-[A-Za-z\u2019\u2018']+)*/g;

function tokenize(text) {
  const tokens = [];
  let m;
  wordRe.lastIndex = 0;
  while ((m = wordRe.exec(text)) !== null) {
    tokens.push({ start: m.index, end: m.index + m[0].length, word: m[0] });
  }
  return tokens;
}

// For each verse, find all phrasal verb matches.
// A match is: a verb form token followed by the particle (which itself may be
// multiple tokens like "to pass" or "hands on").
// Allow up to 3 intervening tokens between verb and particle, BUT those
// intermediate tokens must be function words (pronouns, articles, possessives).
// This catches "cast him out", "put them on", "take the child up" without
// accepting "Go and diligently inquire after" or "coming he dwelt in".
const INTERVENING_LIMIT = 3;
const ALLOWED_INTERMEDIATES = new Set([
  // pronouns (object + archaic 2nd person)
  'me', 'thee', 'him', 'her', 'it', 'us', 'you', 'ye', 'them',
  // possessives
  'my', 'thy', 'his', 'its', 'our', 'your', 'their', 'mine', 'thine', 'hers', 'theirs',
  // articles / determiners
  'a', 'an', 'the',
  // demonstratives / quantifiers often used before object of phrasal
  'this', 'that', 'these', 'those', 'all', 'both',
  // reflexive pronouns
  'myself', 'thyself', 'himself', 'herself', 'itself', 'ourselves', 'yourselves', 'themselves',
]);

for (const ch of matthew.chapters) {
  const chapter = ch.chapter;
  for (const v of ch.verses) {
    const verseNum = v.v;
    const text = v.t;
    const tokens = tokenize(text);
    const lower = tokens.map(t => t.word.toLowerCase());

    // Track which token index ranges have been consumed to avoid triple-counting.
    const consumed = new Set();

    for (const pv of PHRASAL_VERBS) {
      const particleTokens = pv.particle.split(/\s+/).map(p => p.toLowerCase());
      for (let i = 0; i < tokens.length; i++) {
        if (!pv.forms.includes(lower[i])) continue;
        // Search forward up to INTERVENING_LIMIT+particleTokens.length tokens
        const maxStart = i + 1 + INTERVENING_LIMIT;
        for (let j = i + 1; j <= Math.min(maxStart, tokens.length - particleTokens.length); j++) {
          // all intermediate tokens between verb (i) and particle start (j) must be function words
          let interOk = true;
          for (let m = i + 1; m < j; m++) {
            if (!ALLOWED_INTERMEDIATES.has(lower[m])) { interOk = false; break; }
          }
          if (!interOk) continue;
          let ok = true;
          for (let k = 0; k < particleTokens.length; k++) {
            if (lower[j + k] !== particleTokens[k]) { ok = false; break; }
          }
          if (!ok) continue;
          // Build phrase from original text (verb token i through particle tail j+particleTokens.length-1)
          const startChar = tokens[i].start;
          const endChar = tokens[j + particleTokens.length - 1].end;
          const phrase = text.substring(startChar, endChar);
          const key = `${i}-${j + particleTokens.length - 1}-${pv.particle}`;
          if (consumed.has(key)) continue;
          consumed.add(key);
          out.push({ chapter, verse: verseNum, phrase, pl: pv.pl });
          break; // only closest particle for this verb token + this pv
        }
      }
    }
  }
}

// Write TSV
const lines = out.map(r => `${r.chapter}\t${r.verse}\t${r.phrase}\t${r.pl}`);
fs.writeFileSync(outPath, lines.join('\n') + '\n', 'utf8');

// Summary
const byChapter = new Map();
for (const r of out) byChapter.set(r.chapter, (byChapter.get(r.chapter) || 0) + 1);
console.error(`Total phrasal occurrences: ${out.length}`);
console.error(`By chapter:`);
const chs = [...byChapter.keys()].sort((a, b) => a - b);
for (const c of chs) console.error(`  ch ${c}: ${byChapter.get(c)}`);
