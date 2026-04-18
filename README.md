# Bible · Douay-Rheims

Android app for reading the complete Catholic Bible (Douay-Rheims, Challoner 1752).

- **All 73 books** readable (Old + New Testament, including deuterocanonicals).
- **Matthew** is fully annotated: every word is tappable for
  - **American IPA** pronunciation
  - **Polish** translation (chosen for the Biblical context)
- **Phrasal verbs in Matthew** are highlighted in the text and auto-populated into the glossary, grouped by chapter.
- Long-press any word in Matthew to save it to your personal glossary.

## Install on your phone

Grab the latest APK from [Releases](../../releases/latest):

- `app-release.apk` - universal (works on any Android phone)
- `app-arm64-v8a-release.apk` - smaller, for most modern phones (2017+)

Open the file on your phone; Android will prompt to install. You may need to allow installs from your browser/file manager in Settings.

## Build locally

```bash
flutter pub get
flutter build apk --release
```

Output: `build/app/outputs/flutter-apk/app-release.apk`.

## Scripture text

Douay-Rheims Bible (Challoner revision, 1752), sourced from [Project Gutenberg #1581](https://www.gutenberg.org/ebooks/1581). Public domain, Catholic-approved.

## Assets

- `assets/bible.json` - all 73 books, 35 780 verses.
- `assets/matthew.json` - Matthew only, used for the word-by-word lookup.
- `assets/dictionary.tsv` - 2090 unique word forms from Matthew; format `word<TAB>IPA<TAB>Polish`.
- `assets/phrasal_matthew.tsv` - phrasal-verb occurrences in Matthew; format `chapter<TAB>verse<TAB>phrase<TAB>Polish`.
