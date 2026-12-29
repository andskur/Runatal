# App Store Review Notes

## Overview

Runatal 2.0.0 is an offline scholarly reference app and keyboard for historical runes, medieval rune poems, and runic inscriptions. It contains no divination, fortune-telling, or modern esoteric claims.

## Accounts, network, and privacy

- No account or login is required.
- No ads, analytics, tracking, or third-party telemetry SDKs are included.
- The app works completely offline. All rune lore packs, inscription packs, and 2,723 resized inscription photos (AVIF, max 800 px, with 2,666 160 px list thumbnails) are bundled inside the iOS, iPadOS, and macOS apps. There are also 6 Wikimedia-only link entries.
- Optional external links (source editions, museum archives, Wikimedia Commons, licences, `app.wurda.net`, and GitHub issues) open only when tapped, in the system browser.
- The macOS app runs inside the App Sandbox with no network entitlements.
- The Watch app contains only the rune alphabets and rune details, with no inscriptions list and no photos.

## Rune keyboard extension

- `FutharkKeyboard.appex` is a standalone UIKit keyboard extension with `RequestsOpenAccess` set to `false` and no network access.
- It does not bundle any data packs, photos, or engine library, and does not record or transmit anything typed.
- To test on iOS/iPadOS: open Settings > General > Keyboard > Keyboards > Add New Keyboard > Runatal, then switch to it with the globe key in any text field (such as Notes).
- It supports Elder Futhark (24 runes), Younger Futhark (16 runes, long-branch or short-twig), Medieval runes (29 runes), and Anglo-Saxon runes (31 runes). Staveless runes are intentionally app-only because Unicode has no separate code points for them.
- Holding a key marked with a dot shows alternate forms; sliding selects one and releasing inserts it.

## Upgrade from 1.1.7

- Version 2.0.0 replaces the local SwiftData/SQLite database from 1.1.7 with signed Wurda packs. On first launch after updating, Runatal removes the legacy `RunatalModel.sqlite` files automatically.
- Bundle identifiers for the app and keyboard extension are unchanged, so users who enabled the keyboard in 1.1.7 keep it enabled.

## Data and photo licences

- Rune lore and poem editions are attributed on the More > Sources and licences screen.
- Inscription records come from Samnordisk runtextdatabas (Rundata 3.1, Uppsala University, ODbL 1.0 and DbCL 1.0) and RuneS-Datenbank (Göttingen Academy of Sciences and Humanities, CC BY-SA 4.0).
- Bundled photos and drawings come from the Swedish National Heritage Board (Riksantikvarieämbetet), National Museum of Denmark (Nationalmuseet), Swedish History Museum (Historiska museet), Museum of Cultural History (University of Oslo), and Wikimedia Commons. Licences: CC0 1.0, Public Domain Mark 1.0, Public domain, CC BY 2.0, CC BY 2.5, CC BY 3.0, CC BY 4.0, CC BY-SA 2.0, CC BY-SA 2.5, CC BY-SA 3.0, and CC BY-SA 4.0. Each photo page displays the creator, institution, licence, changes ("resized"), and source link.
