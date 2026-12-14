import Foundation

struct Store {
    func load(url: URL) -> Data {
        try! Data(contentsOf: url)
    }
}
