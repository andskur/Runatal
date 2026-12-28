# App Store Privacy Answers

Selected answer in App Store Connect: **Data Not Collected**.

## Verification against code and configuration

- **Network access**: The app makes zero network requests on its own. External links in More (`app.wurda.net`, source URLs, GitHub issues) and on inscription pages (photo sources, licences, archives, and record source links) open only on explicit user tap in the system browser.
- **macOS entitlements (`Platforms/macOS/RunatalMac.entitlements`)**: `com.apple.security.app-sandbox` only. No `com.apple.security.network.client` or `network.server`, and no user-selected file access entitlement.
- **Keyboard extension (`futhark keyboard/Info.plist`)**: `RequestsOpenAccess` is `false`. Zero Wurda, WurdaDesign, or pack dependencies. Zero network capability.
- **Privacy manifests (`Shared/Resources/PrivacyInfo.xcprivacy`)**: Bundled inside `Runatal.app` (iOS and macOS), `RunatalWatch.app`, and `FutharkKeyboard.appex`. Declares `NSPrivacyTracking = false`, empty `NSPrivacyCollectedDataTypes`, and `NSPrivacyAccessedAPICategoryUserDefaults` reason `CA92.1` (app-only local preferences).
- **Accounts, ads, analytics, third-party SDKs**: None. All rune lore and inscription packs are bundled and verified locally.
