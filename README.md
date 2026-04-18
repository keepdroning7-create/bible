# Bible - Matthew (English)

Android app for reading the Gospel of Matthew in English, with every word tappable for:

- **American IPA** pronunciation
- **Polish** translation (chosen for the Biblical context)

Long-press any word to save it to your personal glossary.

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

## Dictionary

`assets/dictionary.tsv` contains one line per word:

```
word<TAB>IPA<TAB>Polish translation
```

2090 unique word forms from the Gospel of Matthew. Next books will extend this file.
