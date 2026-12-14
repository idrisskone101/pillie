import Foundation

struct HomeModel {
    let tone: HomeTone
}

enum HomeTone {
    case calm
}

extension HomeModel {
    var isCalm: Bool { tone == .calm }
}
