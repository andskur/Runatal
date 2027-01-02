import CoreText
import UIKit

@MainActor
final class RuneInputView: UIInputView, UIInputViewAudioFeedback {
    var enableInputClicksWhenVisible: Bool { true }
}

@MainActor
final class KeyboardViewController: UIInputViewController {
    private var runeInputView: RuneInputView?
    private var surfaceView: RuneKeyboardSurfaceView?
    private var heightConstraint: NSLayoutConstraint?
    private var lastNeedsGlobeKey: Bool?

    override func loadView() {
        let input = RuneInputView(frame: CGRect(x: 0, y: 0, width: 393, height: 272), inputViewStyle: .keyboard)
        input.allowsSelfSizing = true
        self.inputView = input
        self.view = input
        self.runeInputView = input
    }

    override func viewDidLoad() {
        super.viewDidLoad()
        Self.registerRunicFontOnce()

        guard let container = runeInputView else { return }
        let surface = RuneKeyboardSurfaceView(
            needsGlobeKey: false,
            readContextBeforeInput: { [weak self] in
                self?.textDocumentProxy.documentContextBeforeInput
            },
            readHostShowsWurdaFont: { [weak self] in
                self?.hostShowsWurdaFont ?? false
            },
            onInsert: { [weak self] text in
                self?.textDocumentProxy.insertText(text)
            },
            onDelete: { [weak self] in
                guard let self else { return }
                RuneBindruneController.performDelete(
                    readContext: { self.textDocumentProxy.documentContextBeforeInput },
                    deleteBackward: { self.textDocumentProxy.deleteBackward() },
                    insertText: { self.textDocumentProxy.insertText($0) }
                )
            },
            onReturn: { [weak self] in
                self?.textDocumentProxy.insertText("\n")
            },
            onAdvanceInputMode: { [weak self] in
                self?.advanceToNextInputMode()
            },
            onConfigureGlobeButton: { [weak self] button in
                guard let self else { return }
                button.removeTarget(nil, action: nil, for: .allEvents)
                button.addTarget(
                    self,
                    action: #selector(self.handleInputModeList(from:with:)),
                    for: .allTouchEvents
                )
            }
        )
        surface.translatesAutoresizingMaskIntoConstraints = false
        container.addSubview(surface)

        let initialViewport = currentViewport(for: container.bounds.size)
        let hc = container.heightAnchor.constraint(equalToConstant: RuneKeyboardMetrics.height(for: initialViewport))
        hc.priority = UILayoutPriority(999)
        hc.isActive = true
        self.heightConstraint = hc

        NSLayoutConstraint.activate([
            surface.leadingAnchor.constraint(equalTo: container.leadingAnchor),
            surface.trailingAnchor.constraint(equalTo: container.trailingAnchor),
            surface.topAnchor.constraint(equalTo: container.topAnchor),
            surface.bottomAnchor.constraint(equalTo: container.bottomAnchor),
        ])

        self.surfaceView = surface
        self.lastNeedsGlobeKey = false
        surface.updateViewport(initialViewport)

        registerForTraitChanges([UITraitHorizontalSizeClass.self, UITraitUserInterfaceStyle.self]) { (self: KeyboardViewController, _) in
            self.syncViewportAndHeight()
            self.surfaceView?.refreshColors()
        }
    }

    private var hostShowsWurdaFont: Bool {
        RuneBindruneController.hostShowsWurdaFont(
            contentTypeRawValue: textDocumentProxy.textContentType?.rawValue
        )
    }

    private func syncHostContext() {
        surfaceView?.updateDocumentContext(
            textDocumentProxy.documentContextBeforeInput,
            hostShowsWurdaFont: hostShowsWurdaFont
        )
    }

    override func viewWillAppear(_ animated: Bool) {
        super.viewWillAppear(animated)
        let currentGlobe = needsInputModeSwitchKey
        if currentGlobe != lastNeedsGlobeKey {
            lastNeedsGlobeKey = currentGlobe
            surfaceView?.updateNeedsGlobeKey(currentGlobe)
        }
        syncViewportAndHeight()
        syncHostContext()
    }

    override func textWillChange(_ textInput: (any UITextInput)?) {
        super.textWillChange(textInput)
        syncHostContext()
    }

    override func textDidChange(_ textInput: (any UITextInput)?) {
        super.textDidChange(textInput)
        syncHostContext()
    }

    override func selectionDidChange(_ textInput: (any UITextInput)?) {
        super.selectionDidChange(textInput)
        syncHostContext()
    }

    override func viewWillLayoutSubviews() {
        super.viewWillLayoutSubviews()
        let currentGlobe = needsInputModeSwitchKey
        if currentGlobe != lastNeedsGlobeKey {
            lastNeedsGlobeKey = currentGlobe
            surfaceView?.updateNeedsGlobeKey(currentGlobe)
        }
        syncViewportAndHeight()
    }

    override func viewWillTransition(to size: CGSize, with coordinator: any UIViewControllerTransitionCoordinator) {
        super.viewWillTransition(to: size, with: coordinator)
        coordinator.animate { [weak self] _ in
            guard let self else { return }
            self.syncViewportAndHeight(overrideSize: size)
        } completion: { [weak self] _ in
            guard let self else { return }
            self.syncViewportAndHeight()
        }
    }

    override func viewDidDisappear(_ animated: Bool) {
        super.viewDidDisappear(animated)
        surfaceView?.cancelAllInteractions()
    }

    private func currentViewport(for size: CGSize) -> KeyboardViewport {
        let isPad = UIDevice.current.userInterfaceIdiom == .pad
        let width: CGFloat
        if size.width > 1 {
            width = size.width
        } else if let winSize = view.window?.bounds.size, winSize.width > 1 {
            width = winSize.width
        } else {
            width = traitCollection.horizontalSizeClass == .regular ? 768 : 393
        }

        let isLandscape: Bool
        if let sceneOrientation = view.window?.windowScene?.interfaceOrientation, sceneOrientation != .unknown {
            isLandscape = sceneOrientation.isLandscape
        } else if let winSize = view.window?.bounds.size, winSize.width > 1, winSize.height > 1 {
            isLandscape = winSize.width > winSize.height
        } else {
            isLandscape = width > 560 && !isPad
        }

        let isCompactWidth: Bool
        if isPad {
            isCompactWidth = traitCollection.horizontalSizeClass == .compact || width < 520
        } else {
            isCompactWidth = true
        }

        return KeyboardViewport(
            width: width,
            isPad: isPad,
            isLandscape: isLandscape,
            isCompactWidth: isCompactWidth
        )
    }

    private func syncViewportAndHeight(overrideSize: CGSize? = nil) {
        let size = overrideSize ?? runeInputView?.bounds.size ?? view.bounds.size
        let viewport = currentViewport(for: size)
        let targetHeight = RuneKeyboardMetrics.height(for: viewport)
        if let hc = heightConstraint, abs(hc.constant - targetHeight) > 0.5 {
            hc.constant = targetHeight
        }
        surfaceView?.updateViewport(viewport)
    }

    private static let fontOnce: Bool = {
        let bundle = Bundle(for: KeyboardViewController.self)
        for fontName in ["WurdaRunes-Regular", "NotoSansRunic-Regular"] {
            if let url = bundle.url(forResource: fontName, withExtension: "ttf") {
                var err: Unmanaged<CFError>?
                _ = CTFontManagerRegisterFontsForURL(url as CFURL, .process, &err)
            }
        }
        return true
    }()

    private static func registerRunicFontOnce() {
        _ = fontOnce
    }
}
