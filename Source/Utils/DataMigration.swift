//
//  File.swift
//  OldNorseDictionary
//
//  Created by Andrey Skurlatov on 6.8.23..
//


import CoreData
import SwiftUI

enum DataMigrationError: LocalizedError {
    case resourceNotFound(String)

    var errorDescription: String? {
        switch self {
        case .resourceNotFound(let resourceName):
            return "Required data file \"\(resourceName)\" was not found in the app bundle."
        }
    }
}

class DataMigration: ObservableObject {
    static let shared = DataMigration()

    @Published var migrationErrorMessage: String?

    static func migrateAll() {
        shared.migrateAll()
    }

    /// Runs the full Core Data migration from bundled JSON assets and records any error for UI display.
    func migrateAll(
        bundle: Bundle = .main,
        context: NSManagedObjectContext = CoreDataManager.shared.viewContext
    ) {
        migrationErrorMessage = nil

        do {
            let runesData = try Self.loadJSON([RuneJSON].self, fromResource: "ElderFuthark", bundle: bundle)
            let runePoemsData = try Self.loadJSON([RunePoemJSON].self, fromResource: "RunePoems", bundle: bundle)

            try Self.resetPersistentStore(in: context)
            try Self.saveRunes(runesData, in: context)
            try Self.saveRunePoems(runePoemsData, in: context)
        } catch {
            let message = "Failed to load app data: \(error.localizedDescription)"
            migrationErrorMessage = message
            print(message)
        }
    }

    /// Decodes a JSON file at the given URL into the requested Decodable type.
    static func loadJSON<T: Decodable>(_ type: T.Type, from url: URL) throws -> T {
        let data = try Data(contentsOf: url)
        let decoder = JSONDecoder()
        return try decoder.decode(T.self, from: data)
    }

    /// Loads and decodes a bundled JSON resource into the requested Decodable type.
    static func loadJSON<T: Decodable>(
        _ type: T.Type,
        fromResource resource: String,
        withExtension fileExtension: String = "json",
        bundle: Bundle = .main
    ) throws -> T {
        guard let url = bundle.url(forResource: resource, withExtension: fileExtension) else {
            throw DataMigrationError.resourceNotFound("\(resource).\(fileExtension)")
        }
        return try loadJSON(type, from: url)
    }

    static func resetPersistentStore(in context: NSManagedObjectContext = CoreDataManager.shared.viewContext) throws {
        let entityNames = ["Note", "Strophe", "RunePoem", "Rune"]

        for entityName in entityNames {
            let fetchRequest: NSFetchRequest<NSFetchRequestResult> = NSFetchRequest(entityName: entityName)
            let deleteRequest = NSBatchDeleteRequest(fetchRequest: fetchRequest)
            try context.execute(deleteRequest)
        }
    }

    static func migrateRunes(
        bundle: Bundle = .main,
        context: NSManagedObjectContext = CoreDataManager.shared.viewContext
    ) throws {
        let runesData = try loadJSON([RuneJSON].self, fromResource: "ElderFuthark", bundle: bundle)
        try saveRunes(runesData, in: context)
    }

    static func migrateRunePoems(
        bundle: Bundle = .main,
        context: NSManagedObjectContext = CoreDataManager.shared.viewContext
    ) throws {
        let runePoemsData = try loadJSON([RunePoemJSON].self, fromResource: "RunePoems", bundle: bundle)
        try saveRunePoems(runePoemsData, in: context)
    }

    private static func saveRunes(
        _ runesData: [RuneJSON],
        in context: NSManagedObjectContext,
        userDefaults: UserDefaults = .standard
    ) throws {
        let migrationKey = "hasMigratedRunes"
        var index: Int16 = 0

        for runeData in runesData {
            let rune = NSEntityDescription.insertNewObject(forEntityName: "Rune", into: context) as! Rune
            rune.symbol = runeData.Symbol
            rune.name = runeData.Name
            rune.sound = runeData.Sound
            rune.index = index

            let translation = MeaningTranslation(english: runeData.Meaning.English, russian: runeData.Meaning.Russian)
            rune.setValue(translation, forKey: "meaning")

            index += 1
        }

        try context.save()
        userDefaults.set(true, forKey: migrationKey)
    }

    private static func saveRunePoems(
        _ runePoemsData: [RunePoemJSON],
        in context: NSManagedObjectContext,
        userDefaults: UserDefaults = .standard
    ) throws {
        let migrationKey = "hasMigratedRunePoems"

        var runeDictionary: [String: Rune] = [:]
        let runesFetchRequest = NSFetchRequest<Rune>(entityName: "Rune")
        let runes = try context.fetch(runesFetchRequest)
        for rune in runes {
            runeDictionary[rune.symbol] = rune
        }

        for runePoemData in runePoemsData {
            let runePoem = NSEntityDescription.insertNewObject(forEntityName: "RunePoem", into: context) as! RunePoem
            runePoem.name = runePoemData.name
            runePoem.origin = runePoemData.origin

            for stropheData in runePoemData.strophes {
                let strophe = NSEntityDescription.insertNewObject(forEntityName: "Strophe", into: context) as! Strophe
                strophe.text = stropheData.text
                strophe.translation = Translation(english: stropheData.translation.english, russian: stropheData.translation.russian)
                strophe.index = stropheData.index
                strophe.runePoem = runePoem

                if let stropheRunes = stropheData.runes {
                    for runeSymbol in stropheRunes {
                        if let rune = runeDictionary[runeSymbol] {
                            strophe.addToRunes(rune)
                        }
                    }
                }

                if let stropheNotes = stropheData.notes {
                    for noteData in stropheNotes {
                        let note = NSEntityDescription.insertNewObject(forEntityName: "Note", into: context) as! Note
                        note.text = noteData.text
                        note.index = noteData.index
                        note.strophe = strophe
                        note.translation = Translation(english: noteData.translation.english, russian: noteData.translation.russian)
                    }
                }
            }
        }

        try context.save()
        userDefaults.set(true, forKey: migrationKey)
    }
}

extension View {
    /// Presents an alert when data migration fails.
    func migrationErrorAlert(_ dataMigration: DataMigration = .shared) -> some View {
        modifier(MigrationErrorAlertModifier(dataMigration: dataMigration))
    }
}

private struct MigrationErrorAlertModifier: ViewModifier {
    @ObservedObject var dataMigration: DataMigration

    func body(content: Content) -> some View {
        content.alert(
            "Data Load Error",
            isPresented: Binding(
                get: { dataMigration.migrationErrorMessage != nil },
                set: { isPresented in
                    if !isPresented {
                        dataMigration.migrationErrorMessage = nil
                    }
                }
            )
        ) {
            Button("OK", role: .cancel) {
                dataMigration.migrationErrorMessage = nil
            }
        } message: {
            Text(dataMigration.migrationErrorMessage ?? "An unknown error occurred while loading app data.")
        }
    }
}

struct RuneJSON: Decodable {
    let Symbol: String
    let Name: String
    let Meaning: MeaningJSON
    let Sound: String
}

struct MeaningJSON: Decodable {
    let English: [String]
    let Russian: [String]
}

struct RunePoemJSON: Decodable {
    let name: String
    let origin: String
    let strophes: [StropheJSON]
}

struct StropheJSON: Decodable {
    let text: String
    let translation: TranslationJSON
    let index: Int16
    let runes: [String]?
    let notes: [NoteJSON]?
}

struct TranslationJSON: Decodable {
    let english: String
    let russian: String
}

struct NoteJSON: Decodable {
    let text: String
    let translation: TranslationJSON
    let index: Int16
}

