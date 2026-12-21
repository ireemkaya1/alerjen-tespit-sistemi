import Foundation

struct AllergyProfileStore {
    private let directoryURL: URL
    private let validGroupIDs: Set<String>

    private var profileURL: URL {
        directoryURL.appending(path: "profile.json", directoryHint: .notDirectory)
    }

    init(catalog: AllergenCatalog, applicationSupportDirectory: URL = .applicationSupportDirectory) {
        self.directoryURL = applicationSupportDirectory.appending(path: "AllergyProfile", directoryHint: .isDirectory)
        self.validGroupIDs = Set(catalog.allergens.map(\.id))
    }

    /// A missing file returns nil. An explicitly saved empty selection returns a profile.
    func load() throws -> AllergyProfile? {
        let data: Data
        do {
            data = try Data(contentsOf: profileURL)
        } catch let error as CocoaError where error.code == .fileReadNoSuchFile || error.code == .fileNoSuchFile {
            return nil
        }

        let profile: AllergyProfile
        do {
            profile = try JSONDecoder().decode(AllergyProfile.self, from: data)
        } catch is DecodingError {
            throw AllergyProfileError.corruptRecord
        }
        try validate(profile)
        return profile
    }

    func save(_ profile: AllergyProfile) throws {
        try validate(profile)
        let data = try JSONEncoder().encode(profile)
        try FileManager.default.createDirectory(at: directoryURL, withIntermediateDirectories: true)

        #if os(iOS)
        // Exclude the directory before writing so atomic replacements stay outside backups.
        var directory = directoryURL
        var resources = URLResourceValues()
        resources.isExcludedFromBackup = true
        try directory.setResourceValues(resources)
        try data.write(to: profileURL, options: [.atomic, .completeFileProtection])
        #else
        try data.write(to: profileURL, options: .atomic)
        #endif
    }

    /// Deleting a missing file succeeds. Other file system errors are returned to the caller.
    func delete() throws {
        do {
            try FileManager.default.removeItem(at: profileURL)
        } catch let error as CocoaError where error.code == .fileNoSuchFile {
            return
        }
    }

    private func validate(_ profile: AllergyProfile) throws {
        let unknownGroupIDs = profile.allergenGroupIDs.subtracting(validGroupIDs)
        guard unknownGroupIDs.isEmpty else {
            throw AllergyProfileError.invalidAllergenGroupIDs(unknownGroupIDs)
        }
    }
}
