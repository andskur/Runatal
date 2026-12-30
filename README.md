# Runatal

Offline runic reference app and keyboard for iOS, iPadOS, macOS, and watchOS, built on [Wurda](https://github.com/andskur/wurda) and [WurdaDesign](https://github.com/andskur/wurda-design).

## Features

- **Runes**: Elder Futhark (24), Younger Futhark (16, long-branch, short-twig, and staveless), Medieval runes (29), and Anglo-Saxon runes (31), with names, meanings, scholarly explanations, rune poem stanzas, kennings, cross-alphabet links, and related inscriptions.
- **Poems**: Old English, Norwegian, Icelandic, Swedish, and Abecedarium Nordmannicum rune poems with original text, approved English translations, manuscript notes, and third-party attribution.
- **Write**: Convert between letters and runes for Proto-Germanic, Old Norse (long-branch, short-twig, staveless, and medieval), and Old English.
- **Inscriptions**: Browse all 6,690 inscriptions from six signed packs (Rundata/ODbL and RuneS-Datenbank/CC BY-SA 4.0, via `wurda-swift 0.14.0`) with search, rune, age, region, and With photo filters, default drawings for finds without a photo, viewer gestures adapted from `wurda-dictionary-ui 2.0.0` and `2.1.1`, and 2,723 offline resized photos (`photos-2026.12.28-2`, 2,666 inscriptions with photos, plus 6 Wikimedia-only links, with 160 px list thumbnails) bundled inside the iOS, iPadOS, and macOS apps. Keeps the rune lessons on Bø church (`N A104`), Kylver stone (`G 88`), and Vadstena bracteate (`Ög 178`).
- **Rune keyboard**: Standalone UIKit keyboard extension generated from `wurda-alphabet`, with no engine dependency, no bundled data packs, no photos, and no Open Access requirement.
- **Apple Watch**: Companion app for browsing all four rune alphabets (with the staveless font) and reading rune details offline, with no inscriptions list and no photos.

## Going back and screen state

Going back returns to the exact same place, and a screen does not load again just because it comes back. `InscriptionDetailView` guards loading with `ScreenLoadGate` so returning keeps the loaded inscription and chosen photo, `InscriptionsView` skips filtering again when nothing changed, and `RuneDetailView` resets expanded poems only when the rune changes.

## Privacy

Everything works offline with no account and no tracking. See [PrivacyPolicy.md](PrivacyPolicy.md).

## License

Licensed under the [MIT License](LICENSE).
