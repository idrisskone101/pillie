//
//  SettingsSubScreen.swift
//  Pillie
//

import SwiftUI

/// A Settings sub-screen (Paper, A2 · Settings sub-screens): a clear glass
/// back or close button and the title, pinned at the top while the page
/// scrolls and fades out under them (README "Liquid glass").
struct SettingsSubScreen<Content: View>: View {
    let title: String
    var dismissKind: SettingsGlassButton.Kind = .back
    @ViewBuilder let content: Content

    @Environment(\.dismiss) private var dismiss

    var body: some View {
        ScrollView(.vertical, showsIndicators: false) {
            VStack(alignment: .leading, spacing: 20) {
                content
            }
            .padding(.horizontal, PillieTheme.screenHorizontalPadding)
            .padding(.top, 20)
            // Clears the floating tab capsule (95 pt) with the board's 28 pt margin.
            .padding(.bottom, 123)
        }
        .modifier(PinnedHeader { header })
        .background(PillieTheme.bg.ignoresSafeArea())
        .toolbar(.hidden, for: .navigationBar)
        .background(SwipeBackKeeper().frame(width: 0, height: 0))
    }

    private var header: some View {
        HStack(spacing: 12) {
            SettingsGlassButton(kind: dismissKind) { dismiss() }
            Text(title)
                .font(.pillieExtraBold(24))
                .pillieTracking(-0.24)
                .foregroundStyle(PillieTheme.textPrimary)
                .lineLimit(2)
                .minimumScaleFactor(0.8)
                .accessibilityAddTraits(.isHeader)
            Spacer(minLength: 0)
        }
        .padding(.horizontal, PillieTheme.screenHorizontalPadding)
        .padding(.top, 8)
    }
}

/// UIKit turns the swipe back off when the navigation bar is hidden. This
/// hands both pop gestures (the edge one, and iOS 26's swipe from anywhere in
/// the content) a delegate that allows them whenever there is a screen to go
/// back to and no push or pop is running, and refuses on the root.
private struct SwipeBackKeeper: UIViewControllerRepresentable {
    func makeUIViewController(context: Context) -> Controller { Controller() }
    func updateUIViewController(_ controller: Controller, context: Context) {}

    final class Controller: UIViewController {
        override func viewDidAppear(_ animated: Bool) {
            super.viewDidAppear(animated)
            guard let navigation = navigationController,
                  let pop = navigation.interactivePopGestureRecognizer,
                  !(pop.delegate is PopDelegate) else { return }
            let delegate = PopDelegate(navigation: navigation)
            objc_setAssociatedObject(navigation, &PopDelegate.key, delegate, .OBJC_ASSOCIATION_RETAIN_NONATOMIC)
            pop.delegate = delegate
            if #available(iOS 26.0, *) {
                navigation.interactiveContentPopGestureRecognizer?.delegate = delegate
            }
        }
    }

    final class PopDelegate: NSObject, UIGestureRecognizerDelegate {
        nonisolated(unsafe) static var key: UInt8 = 0
        weak var navigation: UINavigationController?

        init(navigation: UINavigationController) {
            self.navigation = navigation
        }

        /// Not mid-push or mid-pop, the check UIKit's own delegate makes.
        func gestureRecognizerShouldBegin(_ gestureRecognizer: UIGestureRecognizer) -> Bool {
            guard let navigation, navigation.transitionCoordinator == nil else { return false }
            return navigation.viewControllers.count > 1
        }
    }
}

/// Pins the header over the scrolling page. iOS 26 gives the page the
/// system's soft scroll edge under it; earlier systems fade the page into the
/// background with a fixed gradient, which costs nothing while scrolling.
private struct PinnedHeader<Header: View>: ViewModifier {
    @ViewBuilder let header: Header

    func body(content: Content) -> some View {
        if #available(iOS 26.0, *) {
            content
                .safeAreaBar(edge: .top, spacing: 0) { header }
                .scrollEdgeEffectStyle(.soft, for: .top)
        } else {
            content
                .safeAreaInset(edge: .top, spacing: 0) {
                    header.background(alignment: .top) {
                        LinearGradient(
                            stops: [
                                .init(color: PillieTheme.bg, location: 0.7),
                                .init(color: PillieTheme.bg.opacity(0), location: 1),
                            ],
                            startPoint: .top,
                            endPoint: .bottom
                        )
                        .padding(.bottom, -24)
                        .ignoresSafeArea(edges: .top)
                    }
                }
        }
    }
}

/// The 40 pt clear glass back and close button (Paper, A2 · Tab capsule ·
/// liquid glass, "Clear glass · back and close buttons"). Reduce Transparency
/// and systems before Liquid Glass get the flat fill it had before.
struct SettingsGlassButton: View {
    /// The raw value ends the accessibility identifier: `settingsSubScreenBack`.
    enum Kind: String {
        case back = "Back"
        case close = "Close"
    }

    let kind: Kind
    let action: () -> Void

    @Environment(\.accessibilityReduceTransparency) private var reduceTransparency
    @Environment(\.locale) private var locale

    private static let side: CGFloat = 40
    private static let flatFill = Color(hex: "F5F5F4")

    var body: some View {
        Button(action: action) {
            PillieIcon(kind == .back ? .chevronLeft : .x, tone: .ink, size: 20)
                .dynamicTypeSize(...DynamicTypeSize.xxxLarge)
                .frame(width: Self.side, height: Self.side)
                .contentShape(Circle())
        }
        .buttonStyle(SettingsPressStyle())
        .modifier(GlassCircle(reduceTransparency: reduceTransparency, flatFill: Self.flatFill))
        .accessibilityLabel(PillieLocalization.string(
            kind == .back ? "global.action.back" : "global.action.close",
            locale: locale
        ))
        .accessibilityIdentifier("settingsSubScreen\(kind.rawValue)")
    }
}

private struct GlassCircle: ViewModifier {
    let reduceTransparency: Bool
    let flatFill: Color

    private static let ink = PillieTheme.textPrimary

    func body(content: Content) -> some View {
        if reduceTransparency {
            content.background(flatFill, in: Circle())
        } else if #available(iOS 26.0, *) {
            content
                .glassEffect(.clear.tint(.white.opacity(0.6)).interactive(), in: Circle())
                .overlay(Circle().strokeBorder(.white.opacity(0.9), lineWidth: 1).allowsHitTesting(false))
                .background(
                    Circle()
                        .fill(PillieTheme.bg)
                        .shadow(color: Self.ink.opacity(0.12), radius: 6, y: 4)
                        .shadow(color: Self.ink.opacity(0.08), radius: 1, y: 1)
                )
        } else {
            content.background(flatFill, in: Circle())
        }
    }
}
