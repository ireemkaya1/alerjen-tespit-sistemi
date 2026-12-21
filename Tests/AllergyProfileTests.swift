import Foundation

@main
struct AllergyProfileTests {
    static func main() throws {
        let catalogURL = URL(fileURLWithPath: "AlerjenTespitSistemi/Data/allergens.json")
        let catalog = try JSONDecoder().decode(AllergenCatalog.self, from: Data(contentsOf: catalogURL))
        try AllergenStore.validate(catalog)
        let scratch = FileManager.default.temporaryDirectory
            .appending(path: "allergy-profile-tests-\(UUID().uuidString)", directoryHint: .isDirectory)
        try FileManager.default.createDirectory(at: scratch, withIntermediateDirectories: false)
        defer { try? FileManager.default.removeItem(at: scratch) }

        let store = AllergyProfileStore(catalog: catalog, applicationSupportDirectory: scratch)
        let directory = scratch.appending(path: "AllergyProfile", directoryHint: .isDirectory)
        let file = directory.appending(path: "profile.json", directoryHint: .notDirectory)
        expect(try store.load() == nil, "missing profile")
        try store.delete()

        var profile = AllergyProfile()
        profile.select("milk")
        profile.select("peanuts")
        profile.select("milk")
        expect(profile.allergenGroupIDs == ["milk", "peanuts"], "select multiple unique groups")
        profile.deselect("peanuts")
        profile.deselect("peanuts")
        expect(profile.allergenGroupIDs == ["milk"], "remove a selection")
        profile.select("eggs")

        try store.save(profile)
        let reopened = AllergyProfileStore(catalog: catalog, applicationSupportDirectory: scratch)
        expect(try reopened.load() == profile, "load across store instances")
        expect(try reopened.load()?.schemaVersion == AllergyProfile.currentSchemaVersion, "persist schema version")
        var draft = try reopened.load() ?? AllergyProfile()
        draft.deselect("milk")
        draft.select("sesame")
        expect(draft.allergenGroupIDs == ["eggs", "sesame"], "draft edits are independent")
        expect(try store.load() == profile, "discarded draft leaves the stored profile unchanged")

        let invalid = AllergyProfile(allergenGroupIDs: ["milk", "lactose", "unknown"])
        try expectError(.invalidAllergenGroupIDs(["lactose", "unknown"])) {
            try store.save(invalid)
        }
        expect(try reopened.load() == profile, "rejected save preserves prior profile")

        try store.save(AllergyProfile())
        expect(try reopened.load() == AllergyProfile(), "saved empty profile remains distinct from missing")

        #if os(iOS)
        let resourceValues = try directory.resourceValues(forKeys: [.isExcludedFromBackupKey])
        expect(resourceValues.isExcludedFromBackup == true, "profile directory excluded from backup")
        let attributes = try FileManager.default.attributesOfItem(atPath: file.path)
        expect(attributes[.protectionKey] as? FileProtectionType == .complete, "replacement file protection")
        #endif

        let invalidRecords: [(String, AllergyProfileError)] = [
            ("{broken", .corruptRecord),
            (#"{"schemaVersion":1}"#, .corruptRecord),
            (#"{"allergenGroupIDs":[]}"#, .corruptRecord),
            (#"{"schemaVersion":1,"allergenGroupIDs":["unknown"]}"#, .invalidAllergenGroupIDs(["unknown"])),
            (#"{"schemaVersion":2,"futureField":true}"#, .unsupportedSchemaVersion(2)),
        ]
        for (record, error) in invalidRecords {
            let data = Data(record.utf8)
            try data.write(to: file)
            try expectError(error) { _ = try reopened.load() }
            expect(try Data(contentsOf: file) == data, "rejected load preserves the original record")
        }

        try reopened.delete()
        expect(try store.load() == nil, "delete restores missing state")
        try store.delete()
        print("PASS: allergy profile selections, persistence, catalog validation, empty state, deletion and schema handling")
    }

    private static func expect(_ condition: Bool, _ message: String) {
        precondition(condition, message)
    }

    private static func expectError(_ expected: AllergyProfileError, _ action: () throws -> Void) throws {
        do {
            try action()
            preconditionFailure("Expected allergy profile error")
        } catch let error as AllergyProfileError {
            expect(error == expected, "unexpected allergy profile error: \(error)")
        }
    }
}
