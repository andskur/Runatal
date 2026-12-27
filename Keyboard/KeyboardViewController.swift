import CoreText
import SwiftUI
import UIKit

final class KeyboardViewController: UIInputViewController {
    private var hostingController: UIHostingController<RuneKeyboardView>?
    private var lastNeedsGlobeKey: Bool?

    private func makeRootView(needsGlobeKey: Bool) -> RuneKeyboardView {
        RuneKeyboardView(
            needsGlobeKey: needsGlobeKey,
            onInsert: { [weak self] text in
                self?.textDocumentProxy.insertText(text)
            },
            onDelete: { [weak self] in
                self?.textDocumentProxy.deleteBackward()
            },
            onReturn: { [weak self] in
                self?.textDocumentProxy.insertText("\n")
            },
            onAdvanceInputMode: { [weak self] in
                self?.advanceToNextInputMode()
            }
        )
    }

    override func viewDidLoad() {
        super.viewDidLoad()
        Self.registerRunicFontOnce()

        let initialGlobe = needsInputModeSwitchKey
        lastNeedsGlobeKey = initialGlobe
        let host = UIHostingController(rootView: makeRootView(needsGlobeKey: initialGlobe))
        host.view.backgroundColor = .clear
        host.view.translatesAutoresizingMaskIntoConstraints = false
        addChild(host)
        view.addSubview(host.view)
        NSLayoutConstraint.activate([
            host.view.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            host.view.trailingAnchor.constraint(equalTo: view.trailingAnchor),
            host.view.topAnchor.constraint(equalTo: view.topAnchor),
            host.view.bottomAnchor.constraint(equalTo: view.bottomAnchor),
        ])
        host.didMove(toParent: self)
        self.hostingController = host
    }

    override func viewWillLayoutSubviews() {
        super.viewWillLayoutSubviews()
        let currentGlobe = needsInputModeSwitchKey
        if currentGlobe != lastNeedsGlobeKey {
            lastNeedsGlobeKey = currentGlobe
            hostingController?.rootView = makeRootView(needsGlobeKey: currentGlobe)
        }
    }

    private static let fontOnce: Bool = {
        let bundle = Bundle(for: KeyboardViewController.self)
        if let url = bundle.url(forResource: "NotoSansRunic-Regular", withExtension: "ttf") {
            var err: Unmanaged<CFError>?
            _ = CTFontManagerRegisterFontsForURL(url as CFURL, .process, &err)
        }
        return true
    }()

    private static func registerRunicFontOnce() {
        _ = fontOnce
    }
}
