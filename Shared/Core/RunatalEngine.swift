import Foundation
import Wurda

public enum RuneScriptTab: String, CaseIterable, Identifiable, Sendable {
    case elder
    case younger
    case medieval
    case angloSaxon

    public var id: String { rawValue }

    public var title: String {
        switch self {
        case .elder: return "Elder"
        case .younger: return "Younger"
        case .medieval: return "Medieval"
        case .angloSaxon: return "Anglo-Saxon"
        }
    }

    public var fullName: String {
        switch self {
        case .elder: return "Elder Futhark"
        case .younger: return "Younger Futhark"
        case .medieval: return "Medieval runes"
        case .angloSaxon: return "Anglo-Saxon runes"
        }
    }

    public var defaultScriptId: String {
        switch self {
        case .elder: return "elder-futhark"
        case .younger: return "younger-futhark.long-branch"
        case .medieval: return "medieval-runes"
        case .angloSaxon: return "anglo-frisian-futhorc"
        }
    }

    public var caption: String {
        switch self {
        case .elder:
            return "24 runes, about 150 to 700. All the names are reconstructed."
        case .younger:
            return "16 runes, about 700 to 1100."
        case .medieval:
            return "29 runes, with dotted runes for new sounds."
        case .angloSaxon:
            return "31 runes. Later alphabets added signs for new Old English sounds."
        }
    }
}

public enum YoungerForm: String, CaseIterable, Identifiable, Sendable {
    case longBranch
    case shortTwig
    case staveless

    public var id: String { rawValue }

    public var title: String {
        switch self {
        case .longBranch: return "Long-branch"
        case .shortTwig: return "Short-twig"
        case .staveless: return "Staveless"
        }
    }

    public var scriptId: String {
        switch self {
        case .longBranch: return "younger-futhark.long-branch"
        case .shortTwig: return "younger-futhark.short-twig"
        case .staveless: return "younger-futhark.staveless"
        }
    }
}

public enum OldNorseWriteScript: String, CaseIterable, Identifiable, Sendable {
    case longBranch
    case shortTwig
    case staveless
    case medieval

    public var id: String { rawValue }

    public var title: String {
        switch self {
        case .longBranch: return "Long-branch"
        case .shortTwig: return "Short-twig"
        case .staveless: return "Staveless"
        case .medieval: return "Medieval"
        }
    }

    public var pairingId: String {
        switch self {
        case .longBranch: return "non.younger-futhark.long-branch"
        case .shortTwig: return "non.younger-futhark.short-twig"
        case .staveless: return "non.younger-futhark.staveless"
        case .medieval: return "non.medieval-runes"
        }
    }

    public var scriptId: String {
        switch self {
        case .longBranch: return "younger-futhark.long-branch"
        case .shortTwig: return "younger-futhark.short-twig"
        case .staveless: return "younger-futhark.staveless"
        case .medieval: return "medieval-runes"
        }
    }

    public var displayLabel: String {
        switch self {
        case .longBranch: return "Long-branch runes"
        case .shortTwig: return "Short-twig runes"
        case .staveless: return "Staveless runes"
        case .medieval: return "Medieval runes"
        }
    }
}

public enum WriteLanguage: String, CaseIterable, Identifiable, Sendable {
    case protoGermanic = "gem-pro"
    case oldNorse = "non"
    case oldEnglish = "ang"

    public var id: String { rawValue }

    public var title: String {
        switch self {
        case .protoGermanic: return "Proto-Germanic"
        case .oldNorse: return "Old Norse"
        case .oldEnglish: return "Old English"
        }
    }

    public var inputLabel: String {
        switch self {
        case .protoGermanic: return "Proto-Germanic word or name"
        case .oldNorse: return "Old Norse word or name"
        case .oldEnglish: return "Old English word or name"
        }
    }

    public var primaryPairing: String {
        primaryPairing(oldNorseScript: .longBranch)
    }

    public func primaryPairing(oldNorseScript: OldNorseWriteScript) -> String {
        switch self {
        case .protoGermanic: return "gem-pro.elder-futhark"
        case .oldNorse: return oldNorseScript.pairingId
        case .oldEnglish: return "ang.futhorc"
        }
    }

    public func primaryScriptId(oldNorseScript: OldNorseWriteScript) -> String {
        switch self {
        case .protoGermanic: return "elder-futhark"
        case .oldNorse: return oldNorseScript.scriptId
        case .oldEnglish: return "anglo-frisian-futhorc"
        }
    }

    public var primaryPairingLabel: String {
        primaryPairingLabel(oldNorseScript: .longBranch)
    }

    public func primaryPairingLabel(oldNorseScript: OldNorseWriteScript) -> String {
        switch self {
        case .protoGermanic: return "Elder Futhark"
        case .oldNorse: return oldNorseScript.displayLabel
        case .oldEnglish: return "Anglo-Saxon runes"
        }
    }

    public var variantPairings: [(label: String, pairingId: String, scriptId: String)] {
        variantPairings(oldNorseScript: .longBranch)
    }

    public func variantPairings(oldNorseScript: OldNorseWriteScript) -> [(label: String, pairingId: String, scriptId: String)] {
        switch self {
        case .protoGermanic, .oldEnglish:
            return []
        case .oldNorse:
            return OldNorseWriteScript.allCases
                .filter { $0 != oldNorseScript }
                .map { ($0.title, $0.pairingId, $0.scriptId) }
        }
    }

    public var sampleWord: String {
        switch self {
        case .protoGermanic: return "wulfaz"
        case .oldNorse: return "konungr"
        case .oldEnglish: return "beorn"
        }
    }
}

/// Discovers and opens bundled rune-lore and signed inscription packs off the main thread.
public final class RunatalEngine: Sendable {
    public let wurda: Wurda
    public let runeLoreURL: URL?
    public let inscriptionURLs: [URL]
    public let isSignedRuneLore: Bool

    public init(wurda: Wurda, runeLoreURL: URL?, inscriptionURLs: [URL], isSignedRuneLore: Bool) {
        self.wurda = wurda
        self.runeLoreURL = runeLoreURL
        self.inscriptionURLs = inscriptionURLs
        self.isSignedRuneLore = isSignedRuneLore
    }

    public static func discoverPacks(in bundle: Bundle = .main) -> (runeLore: URL?, inscriptions: [URL]) {
        let searchDirs: [URL] = [
            bundle.url(forResource: "Packs", withExtension: nil),
            bundle.resourceURL,
        ].compactMap { $0 }

        var runeLore: URL?
        var inscriptions: [URL] = []
        var seenNames = Set<String>()
        let fm = FileManager.default

        for dir in searchDirs {
            guard let items = try? fm.contentsOfDirectory(at: dir, includingPropertiesForKeys: nil) else {
                continue
            }
            for url in items.sorted(by: { $0.lastPathComponent < $1.lastPathComponent }) {
                guard url.pathExtension == "wpk", seenNames.insert(url.lastPathComponent).inserted else {
                    continue
                }
                let name = url.lastPathComponent
                if name.hasPrefix("wurda-rune-lore-") {
                    runeLore = url
                } else if name.hasPrefix("wurda-inscriptions-") {
                    inscriptions.append(url)
                }
            }
        }
        return (runeLore, inscriptions)
    }

    /// Opens bundled packs with signature verification.
    /// Both inscription packs and rune-lore require a valid `.minisig` signature by default.
    /// Unsigned rune-lore is permitted only when a caller explicitly passes
    /// `requireSignedRuneLore: false` (tests or DEBUG staging builds).
    public static func open(
        runeLoreURL: URL?,
        inscriptionURLs: [URL],
        requireSignedRuneLore: Bool = true
    ) throws -> RunatalEngine {
        guard let runeLoreURL else {
            throw RunatalLoadError.missingRuneLorePack
        }
        guard !inscriptionURLs.isEmpty else {
            throw RunatalLoadError.missingInscriptionPacks
        }

        let insData = try inscriptionURLs.map { url -> Data in
            let data = try Data(contentsOf: url)
            let sigURL = URL(fileURLWithPath: url.path + ".minisig")
            guard FileManager.default.fileExists(atPath: sigURL.path) else {
                throw RunatalLoadError.missingSignature(url.lastPathComponent)
            }
            let sig = try String(contentsOf: sigURL, encoding: .utf8)
            _ = try Wurda.verifyPack(data, signature: sig)
            return data
        }

        let rlData = try Data(contentsOf: runeLoreURL)
        let rlSigURL = URL(fileURLWithPath: runeLoreURL.path + ".minisig")
        let hasRLSig = FileManager.default.fileExists(atPath: rlSigURL.path)
        if requireSignedRuneLore || hasRLSig {
            guard hasRLSig else {
                throw RunatalLoadError.missingSignature(runeLoreURL.lastPathComponent)
            }
            let rlSig = try String(contentsOf: rlSigURL, encoding: .utf8)
            _ = try Wurda.verifyPack(rlData, signature: rlSig)
        }

        let wurda = try Wurda(packs: [], inscriptions: insData, runeLore: rlData)
        return RunatalEngine(
            wurda: wurda,
            runeLoreURL: runeLoreURL,
            inscriptionURLs: inscriptionURLs,
            isSignedRuneLore: hasRLSig
        )
    }

    public static func loadBundled(
        bundle: Bundle = .main,
        requireSignedRuneLore: Bool = RunatalEngine.defaultRequireSignedRuneLore
    ) async throws -> RunatalEngine {
        let found = discoverPacks(in: bundle)
        return try await Task.detached(priority: .userInitiated) {
            try RunatalEngine.open(
                runeLoreURL: found.runeLore,
                inscriptionURLs: found.inscriptions,
                requireSignedRuneLore: requireSignedRuneLore
            )
        }.value
    }

    public static let defaultRequireSignedRuneLore = true
}

public enum RunatalLoadError: LocalizedError, Sendable {
    case missingRuneLorePack
    case missingInscriptionPacks
    case missingSignature(String)

    public var errorDescription: String? {
        switch self {
        case .missingRuneLorePack:
            return "The rune lore pack is missing from this app bundle."
        case .missingInscriptionPacks:
            return "The inscription packs are missing from this app bundle."
        case .missingSignature(let file):
            return "The signature file for \(file) is missing."
        }
    }
}
