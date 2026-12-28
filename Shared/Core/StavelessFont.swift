import CoreText
import Foundation

public struct FontCreditMetadata: Sendable {
    public let copyright: String
    public let version: String
    public let license: String
    public let licenseURL: URL?
}

public enum StavelessFont {
    public static let postScriptName = "BabelStoneRunicStaveless"
    public static let fileName = "BabelStoneRunicStaveless"
    public static let copyNotice = "Other apps show ordinary Younger runes."

    public static func isStavelessScript(_ scriptId: String) -> Bool {
        scriptId == "younger-futhark.staveless"
    }

    public static func isStavelessPairing(_ pairingId: String) -> Bool {
        pairingId == "non.younger-futhark.staveless"
    }

    /// Ensures text uses the two BabelStone Runic Staveless v3.002 code points:
    /// `m` is drawn at U+16D8 (ᛘ) and `R` is drawn at U+16E6 (ᛦ).
    public static func displayText(_ text: String) -> String {
        text
            .replacingOccurrences(of: "\u{16D9}", with: "\u{16D8}")
            .replacingOccurrences(of: "\u{16E7}", with: "\u{16E6}")
    }

    private static let registerOnce: Bool = {
        register(in: .main)
        return true
    }()

    public static func registerIfNeeded(bundle: Bundle = .main) {
        if bundle == .main {
            _ = registerOnce
        } else {
            register(in: bundle)
        }
    }

    private static func register(in bundle: Bundle) {
        guard let url = bundle.url(forResource: fileName, withExtension: "ttf") else {
            return
        }
        var err: Unmanaged<CFError>?
        _ = CTFontManagerRegisterFontsForURL(url as CFURL, .process, &err)
    }

    /// Reads the embedded copyright, version, and SIL OFL 1.1 license text directly
    /// from the bundled font file so credits match the shipped font byte-for-byte.
    public static func creditMetadata(bundle: Bundle = .main) -> FontCreditMetadata {
        guard let url = bundle.url(forResource: fileName, withExtension: "ttf"),
              let descs = CTFontManagerCreateFontDescriptorsFromURL(url as CFURL) as? [CTFontDescriptor],
              let descriptor = descs.first
        else {
            return FontCreditMetadata(
                copyright: "BabelStone Runic Staveless (www.babelstone.co.uk)",
                version: "Version 3.002",
                license: "SIL Open Font License 1.1",
                licenseURL: URL(string: "https://scripts.sil.org/OFL")
            )
        }
        let font = CTFontCreateWithFontDescriptor(descriptor, 16, nil)
        let copyright = (CTFontCopyName(font, kCTFontCopyrightNameKey) as String?) ?? "BabelStone Runic Staveless"
        let version = (CTFontCopyName(font, kCTFontVersionNameKey) as String?) ?? "Version 3.002"
        let license = (CTFontCopyName(font, kCTFontLicenseNameKey) as String?) ?? "SIL Open Font License 1.1"
        let urlString = CTFontCopyName(font, kCTFontLicenseURLNameKey) as String?
        let licenseURL = urlString.flatMap { URL(string: $0) } ?? URL(string: "https://scripts.sil.org/OFL")
        return FontCreditMetadata(
            copyright: copyright,
            version: version,
            license: license,
            licenseURL: licenseURL
        )
    }
}
