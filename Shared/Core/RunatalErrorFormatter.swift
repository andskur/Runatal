import Foundation
import OSLog
import Wurda

/// Turns every engine or loading error into a short, plain English message and
/// logs technical details off-screen. No `localizedDescription` of an engine
/// error is shown in the UI.
public enum RunatalErrorFormatter {
    private static let logger = Logger(subsystem: "Andskur.Runatal", category: "Errors")

    public static let loadFailedMessage = "The rune data could not be opened. Try again."
    public static let inscriptionsLoadFailedMessage = "The inscriptions could not be opened. Try again."
    public static let inscriptionDetailFailedMessage = "This inscription could not be opened. Try again."
    public static let readFallbackMessage = "This text could not be read."
    public static let writeFallbackMessage = "This text could not be written in runes."
    public static let inputTooLongMessage = "This text is too long. Shorten it and try again."

    public static func log(_ error: Error, context: String) {
        if let we = error as? WurdaError {
            logger.error("[\(context, privacy: .public)] WurdaError code=\(we.code.rawValue, privacy: .public) detail=\(we.details.detail ?? we.message, privacy: .public)")
        } else {
            logger.error("[\(context, privacy: .public)] \(String(describing: error), privacy: .public)")
        }
    }

    public static func loadMessage(for error: Error) -> String {
        log(error, context: "load")
        return loadFailedMessage
    }

    public static func inscriptionsListMessage(for error: Error) -> String {
        log(error, context: "inscriptions.list")
        return inscriptionsLoadFailedMessage
    }

    public static func inscriptionDetailMessage(for error: Error) -> String {
        log(error, context: "inscriptions.detail")
        return inscriptionDetailFailedMessage
    }

    public static func readMessage(for error: Error) -> String {
        log(error, context: "read")
        if let we = error as? WurdaError {
            return message(for: we.code, details: we.details, isWrite: false)
        }
        if error is RunatalLoadError {
            return loadFailedMessage
        }
        return readFallbackMessage
    }

    public static func writeMessage(for error: Error) -> String {
        log(error, context: "write")
        if let we = error as? WurdaError {
            return message(for: we.code, details: we.details, isWrite: true)
        }
        if error is RunatalLoadError {
            return loadFailedMessage
        }
        return writeFallbackMessage
    }

    public static func message(
        for code: ErrorCode,
        details: ErrorDetails? = nil,
        isWrite: Bool
    ) -> String {
        switch code {
        case .invalidInput:
            return isWrite ? "Enter a word to turn into runes." : "Enter runes to read."
        case .inputTooLong:
            return inputTooLongMessage
        case .unmappedInput, .unknownCharacter:
            if let ch = details?.character, !ch.isEmpty {
                return isWrite ? "\(ch) has no rune here." : "\(ch) is not recognized here."
            }
            return isWrite
                ? "Some letters have no rune here."
                : readFallbackMessage
        case .unmappedSound:
            if let sound = details?.sound, !sound.isEmpty {
                return isWrite ? "\(sound) has no rune here." : "\(sound) could not be read here."
            }
            return isWrite ? "Some sounds have no rune here." : readFallbackMessage
        case .notFound, .retired:
            return isWrite ? writeFallbackMessage : readFallbackMessage
        case .unknownLanguage, .unknownPairing, .unknownScript, .notAvailable:
            return "This alphabet is not available right now."
        case .lemmaClassMismatch, .missingStems:
            return isWrite ? writeFallbackMessage : readFallbackMessage
        case .pack, .rulePack, .tablePack, .duplicateLanguage, .signature, .manifest, .incompatible, .packHash:
            return loadFailedMessage
        case .buildFailed, .validationFailed, .unknown:
            return isWrite ? writeFallbackMessage : readFallbackMessage
        }
    }
}
