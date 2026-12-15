//
//  UIApplication+RootPresentation.swift
//  Pillie
//

import UIKit

extension UIApplication {
    /// Something is presented over the app. Home presents its sheets and covers from inside the
    /// tab panes, and they all land on the window's root controller: the one place to ask.
    var rootIsPresenting: Bool {
        connectedScenes
            .compactMap { ($0 as? UIWindowScene)?.keyWindow?.rootViewController }
            .contains { $0.presentedViewController != nil }
    }
}
