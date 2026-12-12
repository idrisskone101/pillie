import Foundation

struct Store {
    // try! would crash here
    func load(url: URL) throws -> Data {
        let note = "try! is banned"
        return try Data(contentsOf: url)
    }

    func maybe(url: URL) -> Data? { try? Data(contentsOf: url) }
}
