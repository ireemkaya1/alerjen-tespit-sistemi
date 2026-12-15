import Foundation

@main
struct ReferenceReplay {
    static func main() throws {
        let source = try Data(contentsOf: URL(fileURLWithPath: "AlerjenTespitSistemi/Data/allergens.json"))
        let catalog = try JSONDecoder().decode(AllergenCatalog.self, from: source)
        try AllergenStore.validate(catalog)
        let detector = try AllergenDetector(catalog: catalog)
        let references = try JSONDecoder().decode([String: String].self, from: FileHandle.standardInput.readDataToEndOfFile())
        let results = references.mapValues { text in
            detector.detect(in: TextPrep.normalize(text)).flatMap { group in
                group.evidence.map { item -> [String: Any] in
                    return [
                        "groupID": group.groupID as Any? ?? NSNull(),
                        "memberID": item.memberID as Any? ?? NSNull(),
                        "classification": item.classification.rawValue,
                        "term": item.term, "matchedText": item.matchedText, "context": item.context
                    ]
                }
            }
        }
        let data = try JSONSerialization.data(withJSONObject: results, options: [.sortedKeys])
        FileHandle.standardOutput.write(data)
    }
}
