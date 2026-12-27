import Foundation

/// Removes the legacy Runatal 1.x Core Data SQLite store on first launch.
/// The old app only copied its bundled texts into the database and saved no user data.
public enum LegacyDatabaseCleaner {
    private static let cleanedKey = "legacy_core_data_cleaned_v2"
    private static let storeFiles = [
        "RunatalModel.sqlite",
        "RunatalModel.sqlite-shm",
        "RunatalModel.sqlite-wal",
    ]

    public static func cleanIfNeeded(
        userDefaults: UserDefaults = .standard,
        fileManager: FileManager = .default,
        applicationSupportURL: URL? = nil
    ) {
        if userDefaults.bool(forKey: cleanedKey) {
            return
        }
        let baseURL = applicationSupportURL ?? (try? fileManager.url(
            for: .applicationSupportDirectory,
            in: .userDomainMask,
            appropriateFor: nil,
            create: false
        ))
        if let baseURL {
            removeStoreFiles(in: baseURL, fileManager: fileManager)
        }
        userDefaults.set(true, forKey: cleanedKey)
    }

    @discardableResult
    public static func removeStoreFiles(in directory: URL, fileManager: FileManager = .default) -> Int {
        var removed = 0
        for name in storeFiles {
            let url = directory.appendingPathComponent(name)
            if fileManager.fileExists(atPath: url.path) {
                if (try? fileManager.removeItem(at: url)) != nil {
                    removed += 1
                }
            }
        }
        return removed
    }
}
