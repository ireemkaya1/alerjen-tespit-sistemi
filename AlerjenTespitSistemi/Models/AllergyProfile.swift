import Foundation

struct AllergyProfile: Codable, Equatable, Sendable {
    static let currentSchemaVersion = 1

    let schemaVersion: Int
    private(set) var allergenGroupIDs: Set<String>

    init(allergenGroupIDs: Set<String> = []) {
        self.schemaVersion = Self.currentSchemaVersion
        self.allergenGroupIDs = allergenGroupIDs
    }

    mutating func select(_ groupID: String) {
        allergenGroupIDs.insert(groupID)
    }

    mutating func deselect(_ groupID: String) {
        allergenGroupIDs.remove(groupID)
    }

    private enum CodingKeys: String, CodingKey {
        case schemaVersion
        case allergenGroupIDs
    }

    init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        let version = try container.decode(Int.self, forKey: .schemaVersion)
        guard version == Self.currentSchemaVersion else {
            throw AllergyProfileError.unsupportedSchemaVersion(version)
        }
        self.schemaVersion = version
        self.allergenGroupIDs = try container.decode(Set<String>.self, forKey: .allergenGroupIDs)
    }

    func encode(to encoder: Encoder) throws {
        var container = encoder.container(keyedBy: CodingKeys.self)
        try container.encode(schemaVersion, forKey: .schemaVersion)
        try container.encode(allergenGroupIDs.sorted(), forKey: .allergenGroupIDs)
    }
}

enum AllergyProfileError: LocalizedError, Equatable {
    case invalidAllergenGroupIDs(Set<String>)
    case corruptRecord
    case unsupportedSchemaVersion(Int)

    var errorDescription: String? {
        switch self {
        case .invalidAllergenGroupIDs:
            "Profil, alerjen kataloğunda bulunmayan grup kimlikleri içeriyor."
        case .corruptRecord:
            "Kayıtlı alerji profili okunabilir biçimde değil."
        case .unsupportedSchemaVersion(let version):
            "Alerji profili şema sürümü \(version) desteklenmiyor."
        }
    }
}
