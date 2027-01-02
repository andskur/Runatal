import CoreText
import UIKit

@MainActor
final class RuneKeyboardSurfaceView: UIView {
    private static let rowKey = "runatal_keyboard_row"
    private static let youngerFormKey = "runatal_keyboard_younger_form"
    private static let showLatinKey = "runatal_keyboard_show_latin"
    private static let holdDuration: TimeInterval = 0.35
    private static let deleteInitialDelay: TimeInterval = 0.35
    private static let deleteRepeatInterval: TimeInterval = 0.08

    private let onInsert: (String) -> Void
    private let onDelete: () -> Void
    private let onReturn: () -> Void
    private let onAdvanceInputMode: () -> Void
    private let onConfigureGlobeButton: (UIButton) -> Void
    private let readContextBeforeInput: () -> String?
    private let readHostShowsWurdaFont: () -> Bool

    private var selectedRow: RuneKeyboardRow
    private var youngerForm: RuneKeyboardYoungerForm
    private var showLatin: Bool
    private var needsGlobeKey: Bool
    private var viewport: KeyboardViewport
    private var layoutState: RuneKeyboardLayout
    private var joinState = RuneBindruneController.JoinState()

    private var canActivateJoin: Bool {
        joinState.canActivateJoin
    }

    private var touchEngine = RuneKeyboardTouchEngine()
    private var touchIDMap: [ObjectIdentifier: Int] = [:]
    private var nextTouchID: Int = 1

    private var activeControlTouches: [ObjectIdentifier: KeyboardControlID] = [:]
    private var pressedControlID: KeyboardControlID?

    private var holdTimer: Timer?
    private var pendingHoldTouchID: Int?
    private var pendingHoldKeyID: String?

    private var deleteInitialTimer: Timer?
    private var deleteRepeatTimer: Timer?
    private var activeDeleteTouchID: ObjectIdentifier?

    private let topBarBackingView = UIView()
    private let youngerSubBarBackingView = UIView()
    private let keyViewsContainer = UIView()
    private let globeButton = UIButton(type: .custom)
    private let bubbleView = RuneKeyBubbleView()
    private let alternatesView = RuneAlternatesPopupView()

    private var keyCapViews: [String: RuneKeyCapView] = [:]
    private var controlViews: [KeyboardControlID: RuneControlCapView] = [:]
    private var cachedA11yElements: [UIAccessibilityElement] = []

    // Dynamic wurda-design colors for Light and Dark modes.
    private let bgColor = UIColor { traits in
        traits.userInterfaceStyle == .dark
            ? UIColor(red: 0.11, green: 0.10, blue: 0.09, alpha: 1.0)
            : UIColor(red: 0.95, green: 0.93, blue: 0.90, alpha: 1.0)
    }
    private let topBarColor = UIColor { traits in
        traits.userInterfaceStyle == .dark
            ? UIColor(red: 0.15, green: 0.14, blue: 0.12, alpha: 1.0)
            : UIColor(red: 0.91, green: 0.89, blue: 0.85, alpha: 1.0)
    }
    private let accentColor = UIColor { traits in
        traits.userInterfaceStyle == .dark
            ? UIColor(red: 0.90, green: 0.45, blue: 0.36, alpha: 1.0)
            : UIColor(red: 0.61, green: 0.20, blue: 0.14, alpha: 1.0)
    }
    private let keyFillColor = UIColor { traits in
        traits.userInterfaceStyle == .dark
            ? UIColor(red: 0.21, green: 0.19, blue: 0.17, alpha: 1.0)
            : UIColor.white
    }
    private let keyPressedColor = UIColor { traits in
        traits.userInterfaceStyle == .dark
            ? UIColor(red: 0.34, green: 0.31, blue: 0.28, alpha: 1.0)
            : UIColor(red: 0.82, green: 0.79, blue: 0.74, alpha: 1.0)
    }
    private let specialKeyFillColor = UIColor { traits in
        traits.userInterfaceStyle == .dark
            ? UIColor(red: 0.16, green: 0.15, blue: 0.13, alpha: 1.0)
            : UIColor(red: 0.85, green: 0.82, blue: 0.77, alpha: 1.0)
    }
    private let specialKeyPressedColor = UIColor { traits in
        traits.userInterfaceStyle == .dark
            ? UIColor(red: 0.29, green: 0.26, blue: 0.23, alpha: 1.0)
            : UIColor(red: 0.74, green: 0.70, blue: 0.64, alpha: 1.0)
    }
    private let keyTextColor = UIColor { traits in
        traits.userInterfaceStyle == .dark
            ? UIColor(red: 0.95, green: 0.93, blue: 0.90, alpha: 1.0)
            : UIColor(red: 0.12, green: 0.11, blue: 0.10, alpha: 1.0)
    }
    private let mutedTextColor = UIColor { traits in
        traits.userInterfaceStyle == .dark
            ? UIColor(red: 0.66, green: 0.62, blue: 0.58, alpha: 1.0)
            : UIColor(red: 0.42, green: 0.39, blue: 0.36, alpha: 1.0)
    }
    private let keyBorderColor = UIColor { traits in
        traits.userInterfaceStyle == .dark
            ? UIColor.white.withAlphaComponent(0.10)
            : UIColor.black.withAlphaComponent(0.10)
    }
    private let keyShadowColor = UIColor { traits in
        traits.userInterfaceStyle == .dark
            ? UIColor.black.withAlphaComponent(0.45)
            : UIColor.black.withAlphaComponent(0.22)
    }

    init(
        needsGlobeKey: Bool,
        readContextBeforeInput: @escaping () -> String? = { nil },
        readHostShowsWurdaFont: @escaping () -> Bool = { false },
        onInsert: @escaping (String) -> Void,
        onDelete: @escaping () -> Void,
        onReturn: @escaping () -> Void,
        onAdvanceInputMode: @escaping () -> Void,
        onConfigureGlobeButton: @escaping (UIButton) -> Void
    ) {
        self.needsGlobeKey = needsGlobeKey
        self.readContextBeforeInput = readContextBeforeInput
        self.readHostShowsWurdaFont = readHostShowsWurdaFont
        self.onInsert = onInsert
        self.onDelete = onDelete
        self.onReturn = onReturn
        self.onAdvanceInputMode = onAdvanceInputMode
        self.onConfigureGlobeButton = onConfigureGlobeButton

        let defaults = UserDefaults.standard
        if let rawRow = defaults.string(forKey: Self.rowKey), let parsed = RuneKeyboardRow(rawValue: rawRow) {
            self.selectedRow = parsed
        } else {
            self.selectedRow = .elder
        }
        if let rawForm = defaults.string(forKey: Self.youngerFormKey), let parsed = RuneKeyboardYoungerForm(rawValue: rawForm) {
            self.youngerForm = parsed
        } else {
            self.youngerForm = .longBranch
        }
        if defaults.object(forKey: Self.showLatinKey) != nil {
            self.showLatin = defaults.bool(forKey: Self.showLatinKey)
        } else {
            self.showLatin = true
        }

        let initialViewport = KeyboardViewport(
            width: 393,
            isPad: UIDevice.current.userInterfaceIdiom == .pad,
            isLandscape: false,
            isCompactWidth: UIDevice.current.userInterfaceIdiom != .pad
        )
        self.viewport = initialViewport
        self.layoutState = RuneKeyboardLayout.compute(
            viewport: initialViewport,
            row: selectedRow,
            youngerForm: youngerForm,
            showLatin: showLatin,
            needsGlobeKey: needsGlobeKey
        )

        super.init(frame: .zero)
        isMultipleTouchEnabled = true
        isExclusiveTouch = false
        clipsToBounds = true
        backgroundColor = bgColor

        topBarBackingView.isUserInteractionEnabled = false
        topBarBackingView.layer.cornerRadius = 10
        topBarBackingView.layer.cornerCurve = .continuous
        addSubview(topBarBackingView)

        youngerSubBarBackingView.isUserInteractionEnabled = false
        youngerSubBarBackingView.layer.cornerRadius = 8
        youngerSubBarBackingView.layer.cornerCurve = .continuous
        addSubview(youngerSubBarBackingView)

        keyViewsContainer.isUserInteractionEnabled = false
        addSubview(keyViewsContainer)

        setupGlobeButton()
        addSubview(globeButton)

        bubbleView.isUserInteractionEnabled = false
        bubbleView.isHidden = true
        addSubview(bubbleView)

        alternatesView.isUserInteractionEnabled = false
        alternatesView.isHidden = true
        addSubview(alternatesView)

        rebuildViews()
        updateDocumentContext(readContextBeforeInput(), hostShowsWurdaFont: readHostShowsWurdaFont())
    }

    func updateDocumentContext(_ context: String?, hostShowsWurdaFont: Bool? = nil) {
        let wasActive = joinState.isJoinModeActive
        let changed = joinState.update(
            contextBeforeInput: context,
            hostShowsWurdaFont: hostShowsWurdaFont ?? readHostShowsWurdaFont(),
            row: selectedRow
        )
        touchEngine.allowedJoinRunes = joinState.isJoinModeActive ? joinState.allowedJoinRunes : nil
        if changed {
            applyControlVisualStates()
            applyKeyVisualStates()
            updateOverlays()
            rebuildAccessibilityElements()
            if wasActive != joinState.isJoinModeActive {
                UIAccessibility.post(notification: .layoutChanged, argument: nil)
            }
        }
    }

    private func refreshJoinState() {
        updateDocumentContext(joinState.lastKnownContext, hostShowsWurdaFont: joinState.hostShowsWurdaFont)
    }

    private func setJoinModeActive(_ active: Bool) {
        guard joinState.setJoinModeActive(active) else { return }
        touchEngine.allowedJoinRunes = joinState.isJoinModeActive ? joinState.allowedJoinRunes : nil
        applyControlVisualStates()
        applyKeyVisualStates()
        updateOverlays()
        rebuildAccessibilityElements()
        UIAccessibility.post(notification: .layoutChanged, argument: nil)
    }

    private func insertRuneFromKeyboard(_ rune: String) {
        let hostAllowed = readHostShowsWurdaFont()
        if joinState.isJoinModeActive {
            guard hostAllowed, joinState.allowedJoinRunes.contains(rune) else {
                joinState.endJoinMode()
                joinState.update(
                    contextBeforeInput: readContextBeforeInput() ?? joinState.lastKnownContext,
                    hostShowsWurdaFont: hostAllowed,
                    row: selectedRow
                )
                touchEngine.allowedJoinRunes = nil
                applyControlVisualStates()
                applyKeyVisualStates()
                updateOverlays()
                rebuildAccessibilityElements()
                UIAccessibility.post(notification: .layoutChanged, argument: nil)
                return
            }
            let joined = RuneBindruneController.zwjString + rune
            onInsert(joined)
            joinState.endJoinMode()
            joinState.update(
                contextBeforeInput: readContextBeforeInput() ?? (joinState.lastKnownContext + joined),
                hostShowsWurdaFont: hostAllowed,
                row: selectedRow
            )
            touchEngine.allowedJoinRunes = nil
            applyControlVisualStates()
            applyKeyVisualStates()
            updateOverlays()
            rebuildAccessibilityElements()
            UIAccessibility.post(notification: .layoutChanged, argument: nil)
        } else {
            onInsert(rune)
            updateDocumentContext(
                readContextBeforeInput() ?? (joinState.lastKnownContext + rune),
                hostShowsWurdaFont: hostAllowed
            )
        }
    }

    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    private func setupGlobeButton() {
        let cfg = UIImage.SymbolConfiguration(pointSize: 16, weight: .regular)
        globeButton.setImage(UIImage(systemName: "globe", withConfiguration: cfg), for: .normal)
        globeButton.layer.cornerRadius = 7
        globeButton.layer.cornerCurve = .continuous
        globeButton.layer.borderWidth = 0.5
        globeButton.accessibilityLabel = "Next keyboard"
        onConfigureGlobeButton(globeButton)
        globeButton.addTarget(self, action: #selector(globeTouchDown), for: .touchDown)
        globeButton.addTarget(self, action: #selector(globeTouchUp), for: [.touchUpInside, .touchUpOutside, .touchCancel, .touchDragExit])
    }

    @objc private func globeTouchDown() {
        UIDevice.current.playInputClick()
        globeButton.backgroundColor = specialKeyPressedColor
    }

    @objc private func globeTouchUp() {
        globeButton.backgroundColor = specialKeyFillColor
    }

    func updateViewport(_ newViewport: KeyboardViewport) {
        let clampedWidth = bounds.width > 1 ? bounds.width : newViewport.width
        let effective = KeyboardViewport(
            width: clampedWidth,
            isPad: newViewport.isPad,
            isLandscape: newViewport.isLandscape,
            isCompactWidth: newViewport.isCompactWidth
        )
        guard effective != viewport else { return }
        viewport = effective
        recomputeLayout(rebuildKeyCaps: false)
    }

    func updateNeedsGlobeKey(_ needed: Bool) {
        guard needed != needsGlobeKey else { return }
        needsGlobeKey = needed
        recomputeLayout(rebuildKeyCaps: true)
    }

    func refreshColors() {
        backgroundColor = bgColor
        topBarBackingView.backgroundColor = topBarColor
        youngerSubBarBackingView.backgroundColor = topBarColor
        updateGlobeColors()
        applyControlVisualStates()
        applyKeyVisualStates()
        updateOverlays()
    }

    func cancelAllInteractions() {
        cancelHoldTimer()
        cancelDeleteTimers()
        touchEngine.reset()
        touchIDMap.removeAll()
        activeControlTouches.removeAll()
        pressedControlID = nil
        applyControlVisualStates()
        applyKeyVisualStates()
        updateOverlays()
    }

    override func layoutSubviews() {
        super.layoutSubviews()
        if bounds.width > 1 && abs(bounds.width - viewport.width) > 0.5 {
            viewport = KeyboardViewport(
                width: bounds.width,
                isPad: viewport.isPad,
                isLandscape: viewport.isLandscape,
                isCompactWidth: viewport.isCompactWidth
            )
            recomputeLayout(rebuildKeyCaps: false)
        }
    }

    private func recomputeLayout(rebuildKeyCaps: Bool) {
        cancelHoldTimer()
        cancelDeleteTimers()
        touchEngine.reset()
        touchIDMap.removeAll()
        activeControlTouches.removeAll()
        pressedControlID = nil

        layoutState = RuneKeyboardLayout.compute(
            viewport: viewport,
            row: selectedRow,
            youngerForm: youngerForm,
            showLatin: showLatin,
            needsGlobeKey: needsGlobeKey
        )
        joinState.update(
            contextBeforeInput: joinState.lastKnownContext,
            hostShowsWurdaFont: joinState.hostShowsWurdaFont,
            row: selectedRow
        )
        touchEngine.allowedJoinRunes = joinState.isJoinModeActive ? joinState.allowedJoinRunes : nil
        if rebuildKeyCaps || keyCapViews.count != layoutState.runeKeys.count || controlViews.count != expectedNonGlobeControlCount() {
            rebuildViews()
        } else {
            applyFrames()
            applyControlVisualStates()
            applyKeyVisualStates()
            updateOverlays()
            rebuildAccessibilityElements()
        }
    }

    private func expectedNonGlobeControlCount() -> Int {
        layoutState.controls.filter { $0.id != .globe }.count
    }

    private func rebuildViews() {
        keyViewsContainer.subviews.forEach { $0.removeFromSuperview() }
        keyCapViews.removeAll()
        controlViews.removeAll()

        topBarBackingView.backgroundColor = topBarColor
        youngerSubBarBackingView.backgroundColor = topBarColor

        for ctrl in layoutState.controls {
            if ctrl.id == .globe {
                continue
            }
            let view = RuneControlCapView(id: ctrl.id)
            view.frame = ctrl.frame
            keyViewsContainer.addSubview(view)
            controlViews[ctrl.id] = view
        }

        for pos in layoutState.runeKeys {
            let cap = RuneKeyCapView(key: pos.key)
            cap.frame = pos.frame
            keyViewsContainer.addSubview(cap)
            keyCapViews[pos.key.id] = cap
        }

        applyFrames()
        refreshColors()
        bringSubviewToFront(globeButton)
        bringSubviewToFront(bubbleView)
        bringSubviewToFront(alternatesView)
        rebuildAccessibilityElements()
    }

    private func applyFrames() {
        let tabFrames = layoutState.controls.compactMap { ctrl -> CGRect? in
            if case .alphabet = ctrl.id { return ctrl.frame }
            return nil
        }
        if let first = tabFrames.first, let last = tabFrames.last {
            topBarBackingView.frame = CGRect(
                x: first.minX - 2,
                y: layoutState.topBarFrame.minY,
                width: (last.maxX - first.minX) + 4,
                height: layoutState.topBarFrame.height
            )
        } else {
            topBarBackingView.frame = layoutState.topBarFrame
        }
        if let sub = layoutState.youngerSubBarFrame {
            youngerSubBarBackingView.isHidden = false
            youngerSubBarBackingView.frame = sub
        } else if viewport.usesInlineYoungerToggle && selectedRow == .younger {
            let yfFrames = layoutState.controls.compactMap { ctrl -> CGRect? in
                if case .youngerForm = ctrl.id { return ctrl.frame }
                return nil
            }
            if let first = yfFrames.first, let last = yfFrames.last {
                youngerSubBarBackingView.isHidden = false
                youngerSubBarBackingView.frame = CGRect(
                    x: first.minX - 2,
                    y: layoutState.topBarFrame.minY,
                    width: (last.maxX - first.minX) + 4,
                    height: layoutState.topBarFrame.height
                )
            } else {
                youngerSubBarBackingView.isHidden = true
            }
        } else {
            youngerSubBarBackingView.isHidden = true
        }
        keyViewsContainer.frame = bounds

        if let globeCtrl = layoutState.controls.first(where: { $0.id == .globe }) {
            globeButton.isHidden = false
            globeButton.frame = globeCtrl.frame
        } else {
            globeButton.isHidden = true
        }

        for ctrl in layoutState.controls where ctrl.id != .globe {
            controlViews[ctrl.id]?.frame = ctrl.frame
        }
        for pos in layoutState.runeKeys {
            keyCapViews[pos.key.id]?.frame = pos.frame
        }
    }

    private func updateGlobeColors() {
        globeButton.backgroundColor = specialKeyFillColor
        globeButton.tintColor = keyTextColor
        globeButton.layer.borderColor = keyBorderColor.cgColor
    }

    private func applyControlVisualStates() {
        let compactTop = viewport.isCompactWidth
        for ctrl in layoutState.controls where ctrl.id != .globe {
            guard let view = controlViews[ctrl.id] else { continue }
            let isPressed = (pressedControlID == ctrl.id)
            switch ctrl.id {
            case .alphabet(let r):
                let isSelected = (r == selectedRow)
                view.configure(
                    title: r.title,
                    symbolName: nil,
                    font: .systemFont(ofSize: compactTop ? 12.5 : 14, weight: isSelected ? .semibold : .medium),
                    textColor: isSelected ? keyTextColor : mutedTextColor,
                    fillColor: isPressed ? keyPressedColor : (isSelected ? keyFillColor : .clear),
                    borderColor: isSelected ? keyBorderColor : .clear,
                    shadowColor: isSelected ? keyShadowColor : .clear,
                    cornerRadius: 8
                )
            case .youngerForm(let form):
                let isSelected = (form == youngerForm)
                let label = viewport.usesInlineYoungerToggle && viewport.isCompactWidth ? form.shortTitle : form.title
                view.configure(
                    title: label,
                    symbolName: nil,
                    font: .systemFont(ofSize: compactTop ? 11.5 : 13, weight: isSelected ? .semibold : .medium),
                    textColor: isSelected ? keyTextColor : mutedTextColor,
                    fillColor: isPressed ? keyPressedColor : (isSelected ? keyFillColor : .clear),
                    borderColor: isSelected ? keyBorderColor : .clear,
                    shadowColor: isSelected ? keyShadowColor : .clear,
                    cornerRadius: 7
                )
            case .toggleLatin:
                let active = showLatin
                let fill: UIColor
                if isPressed {
                    fill = active ? accentColor.withAlphaComponent(0.75) : keyPressedColor
                } else {
                    fill = active ? accentColor : keyFillColor
                }
                view.configure(
                    title: "abc",
                    symbolName: nil,
                    font: .systemFont(ofSize: compactTop ? 12.5 : 13.5, weight: .semibold),
                    textColor: active ? .white : keyTextColor,
                    fillColor: fill,
                    borderColor: active ? .clear : keyBorderColor,
                    shadowColor: keyShadowColor,
                    cornerRadius: 8
                )
            case .punctSingle:
                view.configure(
                    title: "᛫",
                    symbolName: nil,
                    font: Self.runicFont(size: compactTop ? 22 : 24),
                    textColor: keyTextColor,
                    fillColor: isPressed ? keyPressedColor : keyFillColor,
                    borderColor: keyBorderColor,
                    shadowColor: keyShadowColor,
                    cornerRadius: 7
                )
            case .punctDouble:
                view.configure(
                    title: "᛬",
                    symbolName: nil,
                    font: Self.runicFont(size: compactTop ? 22 : 24),
                    textColor: keyTextColor,
                    fillColor: isPressed ? keyPressedColor : keyFillColor,
                    borderColor: keyBorderColor,
                    shadowColor: keyShadowColor,
                    cornerRadius: 7
                )
            case .joinBindrune:
                let enabled = canActivateJoin
                let active = joinState.isJoinModeActive && enabled
                let fill: UIColor
                let textCol: UIColor
                let borderCol: UIColor
                let shadowCol: UIColor
                if !enabled {
                    fill = specialKeyFillColor
                    textCol = mutedTextColor.withAlphaComponent(0.45)
                    borderCol = keyBorderColor
                    shadowCol = .clear
                } else if active {
                    fill = isPressed ? accentColor.withAlphaComponent(0.75) : accentColor
                    textCol = .white
                    borderCol = .clear
                    shadowCol = keyShadowColor
                } else {
                    fill = isPressed ? keyPressedColor : keyFillColor
                    textCol = keyTextColor
                    borderCol = keyBorderColor
                    shadowCol = keyShadowColor
                }
                view.configure(
                    title: "ᛆ\u{200D}ᚱ",
                    symbolName: nil,
                    font: Self.runicFont(size: compactTop ? 22 : 24),
                    textColor: textCol,
                    fillColor: fill,
                    borderColor: borderCol,
                    shadowColor: shadowCol,
                    cornerRadius: 7
                )
            case .space:
                view.configure(
                    title: "space",
                    symbolName: nil,
                    font: .systemFont(ofSize: compactTop ? 14 : 15, weight: .regular),
                    textColor: keyTextColor,
                    fillColor: isPressed ? keyPressedColor : keyFillColor,
                    borderColor: keyBorderColor,
                    shadowColor: keyShadowColor,
                    cornerRadius: 7
                )
            case .delete:
                view.configure(
                    title: nil,
                    symbolName: "delete.left",
                    font: .systemFont(ofSize: compactTop ? 16 : 18, weight: .regular),
                    textColor: keyTextColor,
                    fillColor: isPressed ? specialKeyPressedColor : specialKeyFillColor,
                    borderColor: keyBorderColor,
                    shadowColor: keyShadowColor,
                    cornerRadius: 7
                )
            case .returnKey:
                view.configure(
                    title: nil,
                    symbolName: "return",
                    font: .systemFont(ofSize: compactTop ? 16 : 18, weight: .regular),
                    textColor: keyTextColor,
                    fillColor: isPressed ? specialKeyPressedColor : specialKeyFillColor,
                    borderColor: keyBorderColor,
                    shadowColor: keyShadowColor,
                    cornerRadius: 7
                )
            case .globe:
                break
            }
        }
    }

    private func applyKeyVisualStates() {
        let pressedID = touchEngine.pressedRuneKeyId
        let anchorID = touchEngine.activeAlternates?.anchorKey.id
        let isCompact = viewport.isCompactWidth
        let isDense = selectedRow.maxColumns >= 10

        let runeSize: CGFloat
        if viewport.isLandscape && isCompact {
            runeSize = showLatin ? 18 : 22
        } else if isDense && isCompact {
            runeSize = showLatin ? 19 : 23
        } else if isCompact {
            runeSize = showLatin ? 21 : 25
        } else {
            runeSize = showLatin ? 24 : 28
        }
        let latinSize: CGFloat = (isCompact && (viewport.isLandscape || isDense)) ? 9 : 10

        for pos in layoutState.runeKeys {
            guard let cap = keyCapViews[pos.key.id] else { continue }
            let isEnabled = !joinState.isJoinModeActive || RuneBindruneController.canJoinKey(pos.key, allowed: joinState.allowedJoinRunes)
            let isAnchor = (pos.key.id == anchorID)
            let isPressed = isEnabled && (pos.key.id == pressedID) && (!viewport.usesKeyBubbles || isAnchor)
            cap.configure(
                runeFont: Self.runicFont(size: runeSize),
                latinFont: .systemFont(ofSize: latinSize, weight: .regular),
                showLatin: showLatin,
                fillColor: isEnabled ? (isPressed ? keyPressedColor : keyFillColor) : keyFillColor.withAlphaComponent(0.45),
                textColor: isEnabled ? keyTextColor : mutedTextColor.withAlphaComponent(0.35),
                mutedColor: isEnabled ? mutedTextColor : mutedTextColor.withAlphaComponent(0.28),
                accentColor: isEnabled ? accentColor : mutedTextColor.withAlphaComponent(0.25),
                borderColor: keyBorderColor,
                shadowColor: isEnabled ? keyShadowColor : .clear
            )
        }
    }

    private func updateOverlays() {
        if let bubble = touchEngine.activeBubble {
            bubbleView.isHidden = false
            bubbleView.frame = bubble.bubbleFrame
            bubbleView.configure(
                glyph: bubble.key.rune,
                font: Self.runicFont(size: viewport.isLandscape ? 30 : 36),
                fillColor: keyFillColor,
                textColor: keyTextColor,
                borderColor: keyBorderColor
            )
            bringSubviewToFront(bubbleView)
        } else {
            bubbleView.isHidden = true
        }

        if let alts = touchEngine.activeAlternates {
            alternatesView.isHidden = false
            alternatesView.frame = alts.containerFrame
            let localItemFrames = alts.itemFrames.map {
                $0.offsetBy(dx: -alts.containerFrame.minX, dy: -alts.containerFrame.minY)
            }
            let enabledIndices: Set<Int>? = joinState.isJoinModeActive
                ? Set(alts.options.enumerated().compactMap { joinState.allowedJoinRunes.contains($0.element) ? $0.offset : nil })
                : nil
            alternatesView.configure(
                options: alts.options,
                selectedIndex: alts.selectedIndex,
                enabledIndices: enabledIndices,
                localItemFrames: localItemFrames,
                font: Self.runicFont(size: viewport.isLandscape ? 22 : 26),
                containerFill: keyFillColor,
                selectedFill: accentColor,
                textColor: keyTextColor,
                disabledTextColor: mutedTextColor.withAlphaComponent(0.35),
                borderColor: keyBorderColor
            )
            bringSubviewToFront(alternatesView)
        } else {
            alternatesView.isHidden = true
        }
    }

    // MARK: - Touch Handling

    private func touchID(for touch: UITouch) -> Int {
        let key = ObjectIdentifier(touch)
        if let existing = touchIDMap[key] {
            return existing
        }
        let assigned = nextTouchID
        nextTouchID += 1
        touchIDMap[key] = assigned
        return assigned
    }

    override func touchesBegan(_ touches: Set<UITouch>, with event: UIEvent?) {
        for touch in touches {
            let point = touch.location(in: self)
            let objID = ObjectIdentifier(touch)

            if let ctrl = layoutState.control(at: point), ctrl.id != .globe {
                if touchEngine.activeAlternates != nil {
                    continue
                }
                if ctrl.id == .joinBindrune && !canActivateJoin {
                    continue
                }
                UIDevice.current.playInputClick()
                activeControlTouches[objID] = ctrl.id
                pressedControlID = ctrl.id
                applyControlVisualStates()

                if ctrl.id == .delete {
                    beginDeleteRepeat(for: objID)
                }
                continue
            }

            let tid = touchID(for: touch)
            let effects = touchEngine.touchBegan(id: tid, at: point, layout: layoutState)
            process(effects)
        }
        applyKeyVisualStates()
        updateOverlays()
    }

    override func touchesMoved(_ touches: Set<UITouch>, with event: UIEvent?) {
        for touch in touches {
            let point = touch.location(in: self)
            let objID = ObjectIdentifier(touch)

            if let ctrlID = activeControlTouches[objID] {
                let inside = layoutState.controls.first(where: { $0.id == ctrlID })?.frame.insetBy(dx: -14, dy: -14).contains(point) ?? false
                if inside {
                    if pressedControlID != ctrlID {
                        pressedControlID = ctrlID
                        applyControlVisualStates()
                    }
                } else {
                    if pressedControlID == ctrlID {
                        pressedControlID = nil
                        applyControlVisualStates()
                    }
                    if ctrlID == .delete {
                        cancelDeleteTimers()
                    }
                }
                continue
            }

            let tid = touchID(for: touch)
            let effects = touchEngine.touchMoved(id: tid, to: point, layout: layoutState)
            process(effects)
        }
        applyKeyVisualStates()
        updateOverlays()
    }

    override func touchesEnded(_ touches: Set<UITouch>, with event: UIEvent?) {
        for touch in touches {
            let point = touch.location(in: self)
            let objID = ObjectIdentifier(touch)

            if let ctrlID = activeControlTouches.removeValue(forKey: objID) {
                let inside = layoutState.controls.first(where: { $0.id == ctrlID })?.frame.insetBy(dx: -14, dy: -14).contains(point) ?? false
                if pressedControlID == ctrlID {
                    pressedControlID = nil
                }
                if ctrlID == .delete {
                    cancelDeleteTimers()
                } else if inside {
                    activateControl(ctrlID)
                }
                applyControlVisualStates()
                continue
            }

            if let tid = touchIDMap.removeValue(forKey: objID) {
                let effects = touchEngine.touchEnded(id: tid, at: point, layout: layoutState)
                process(effects)
            }
        }
        applyKeyVisualStates()
        updateOverlays()
    }

    override func touchesCancelled(_ touches: Set<UITouch>, with event: UIEvent?) {
        for touch in touches {
            let objID = ObjectIdentifier(touch)
            if let ctrlID = activeControlTouches.removeValue(forKey: objID) {
                if pressedControlID == ctrlID {
                    pressedControlID = nil
                }
                if ctrlID == .delete {
                    cancelDeleteTimers()
                }
                applyControlVisualStates()
                continue
            }
            if let tid = touchIDMap.removeValue(forKey: objID) {
                let effects = touchEngine.touchCancelled(id: tid)
                process(effects)
            }
        }
        applyKeyVisualStates()
        updateOverlays()
    }

    private func activateControl(_ id: KeyboardControlID) {
        let defaults = UserDefaults.standard
        switch id {
        case .alphabet(let row):
            joinState.endJoinMode()
            touchEngine.allowedJoinRunes = nil
            guard row != selectedRow else {
                refreshJoinState()
                return
            }
            selectedRow = row
            defaults.set(row.rawValue, forKey: Self.rowKey)
            recomputeLayout(rebuildKeyCaps: true)
        case .youngerForm(let form):
            joinState.endJoinMode()
            touchEngine.allowedJoinRunes = nil
            guard form != youngerForm else {
                refreshJoinState()
                return
            }
            youngerForm = form
            defaults.set(form.rawValue, forKey: Self.youngerFormKey)
            recomputeLayout(rebuildKeyCaps: true)
        case .toggleLatin:
            showLatin.toggle()
            defaults.set(showLatin, forKey: Self.showLatinKey)
            applyControlVisualStates()
            applyKeyVisualStates()
            rebuildAccessibilityElements()
        case .joinBindrune:
            let hostAllowed = readHostShowsWurdaFont()
            if hostAllowed != joinState.hostShowsWurdaFont {
                updateDocumentContext(readContextBeforeInput() ?? joinState.lastKnownContext, hostShowsWurdaFont: hostAllowed)
            }
            guard canActivateJoin else { return }
            setJoinModeActive(!joinState.isJoinModeActive)
        case .punctSingle:
            if joinState.isJoinModeActive {
                setJoinModeActive(false)
                return
            }
            onInsert("᛫")
            updateDocumentContext(readContextBeforeInput() ?? (joinState.lastKnownContext + "᛫"), hostShowsWurdaFont: readHostShowsWurdaFont())
        case .punctDouble:
            if joinState.isJoinModeActive {
                setJoinModeActive(false)
                return
            }
            onInsert("᛬")
            updateDocumentContext(readContextBeforeInput() ?? (joinState.lastKnownContext + "᛬"), hostShowsWurdaFont: readHostShowsWurdaFont())
        case .space:
            if joinState.isJoinModeActive {
                setJoinModeActive(false)
                return
            }
            onInsert(" ")
            updateDocumentContext(readContextBeforeInput() ?? (joinState.lastKnownContext + " "), hostShowsWurdaFont: readHostShowsWurdaFont())
        case .returnKey:
            if joinState.isJoinModeActive {
                setJoinModeActive(false)
                return
            }
            onReturn()
            updateDocumentContext(readContextBeforeInput() ?? (joinState.lastKnownContext + "\n"), hostShowsWurdaFont: readHostShowsWurdaFont())
        case .delete, .globe:
            break
        }
    }

    private func process(_ effects: [TouchEffect]) {
        for effect in effects {
            switch effect {
            case .playClick:
                UIDevice.current.playInputClick()
            case .insert(let text):
                insertRuneFromKeyboard(text)
            case .scheduleHoldTimer(let tid, let keyID):
                scheduleHoldTimer(touchID: tid, keyID: keyID)
            case .cancelHoldTimer:
                cancelHoldTimer()
            }
        }
    }

    // MARK: - Hold & Repeating Delete Timers

    private func scheduleHoldTimer(touchID: Int, keyID: String) {
        cancelHoldTimer()
        pendingHoldTouchID = touchID
        pendingHoldKeyID = keyID
        holdTimer = Timer.scheduledTimer(withTimeInterval: Self.holdDuration, repeats: false) { [weak self] _ in
            Task { @MainActor [weak self] in
                guard let self,
                      let tid = self.pendingHoldTouchID,
                      let kid = self.pendingHoldKeyID
                else { return }
                self.cancelHoldTimer()
                if self.touchEngine.holdTimerFired(touchID: tid, keyID: kid, layout: self.layoutState) {
                    self.applyKeyVisualStates()
                    self.updateOverlays()
                }
            }
        }
    }

    private func cancelHoldTimer() {
        holdTimer?.invalidate()
        holdTimer = nil
        pendingHoldTouchID = nil
        pendingHoldKeyID = nil
    }

    private func performSingleDelete() {
        if joinState.isJoinModeActive {
            joinState.endJoinMode()
            touchEngine.allowedJoinRunes = nil
        }
        onDelete()
        updateDocumentContext(readContextBeforeInput() ?? "", hostShowsWurdaFont: readHostShowsWurdaFont())
    }

    private func beginDeleteRepeat(for objID: ObjectIdentifier) {
        cancelDeleteTimers()
        activeDeleteTouchID = objID
        performSingleDelete()
        deleteInitialTimer = Timer.scheduledTimer(withTimeInterval: Self.deleteInitialDelay, repeats: false) { [weak self] _ in
            Task { @MainActor [weak self] in
                guard let self, self.activeDeleteTouchID == objID else { return }
                self.deleteRepeatTimer = Timer.scheduledTimer(withTimeInterval: Self.deleteRepeatInterval, repeats: true) { [weak self] _ in
                    Task { @MainActor [weak self] in
                        guard let self, self.activeDeleteTouchID == objID else { return }
                        UIDevice.current.playInputClick()
                        self.performSingleDelete()
                    }
                }
            }
        }
    }

    private func cancelDeleteTimers() {
        deleteInitialTimer?.invalidate()
        deleteInitialTimer = nil
        deleteRepeatTimer?.invalidate()
        deleteRepeatTimer = nil
        activeDeleteTouchID = nil
    }

    // MARK: - VoiceOver Accessibility

    private func rebuildAccessibilityElements() {
        var elements: [UIAccessibilityElement] = []

        for ctrl in layoutState.controls {
            if ctrl.id == .globe {
                if !globeButton.isHidden {
                    let el = makeA11yElement(
                        label: "Next keyboard",
                        traits: .button,
                        frame: ctrl.frame
                    ) { [weak self] in
                        self?.onAdvanceInputMode()
                        return true
                    }
                    elements.append(el)
                }
                continue
            }

            let label: String
            var traits: UIAccessibilityTraits = .button
            switch ctrl.id {
            case .alphabet(let r):
                label = r.title
                if r == selectedRow { traits.insert(.selected) }
            case .youngerForm(let form):
                label = form.title
                if form == youngerForm { traits.insert(.selected) }
            case .toggleLatin:
                label = showLatin ? "Hide Latin letters" : "Show Latin letters"
                if showLatin { traits.insert(.selected) }
            case .punctSingle:
                label = "Single punctuation dot"
                traits = .keyboardKey
            case .punctDouble:
                label = "Double punctuation dot"
                traits = .keyboardKey
            case .joinBindrune:
                label = joinState.accessibilityLabel
                traits = .button
                if !canActivateJoin {
                    traits.insert(.notEnabled)
                } else if joinState.isJoinModeActive {
                    traits.insert(.selected)
                }
            case .space:
                label = "Space"
                traits = .keyboardKey
            case .delete:
                label = "Delete"
                traits = .keyboardKey
            case .returnKey:
                label = "Return"
                traits = .keyboardKey
            case .globe:
                continue
            }

            let el = makeA11yElement(label: label, traits: traits, frame: ctrl.frame) { [weak self] in
                guard let self else { return false }
                if ctrl.id == .joinBindrune && !self.canActivateJoin {
                    return false
                }
                UIDevice.current.playInputClick()
                if ctrl.id == .delete {
                    self.performSingleDelete()
                } else {
                    self.activateControl(ctrl.id)
                }
                return true
            }
            if ctrl.id == .joinBindrune && canActivateJoin {
                el.accessibilityValue = joinState.isJoinModeActive ? "On" : "Off"
            }
            elements.append(el)
        }

        for pos in layoutState.runeKeys {
            let key = pos.key
            let isEnabled = !joinState.isJoinModeActive || RuneBindruneController.canJoinKey(key, allowed: joinState.allowedJoinRunes)
            let cleanName = key.spokenName.replacingOccurrences(of: "*", with: "")
            let label = showLatin ? "\(cleanName), \(key.latin)" : cleanName
            var traits: UIAccessibilityTraits = .keyboardKey
            if !isEnabled {
                traits.insert(.notEnabled)
            }
            let el = makeA11yElement(label: label, traits: traits, frame: pos.frame) { [weak self] in
                guard let self, isEnabled else { return false }
                UIDevice.current.playInputClick()
                self.insertRuneFromKeyboard(key.rune)
                return true
            }
            let availableAlts = joinState.isJoinModeActive
                ? key.alternates.filter { joinState.allowedJoinRunes.contains($0) }
                : key.alternates
            if !availableAlts.isEmpty {
                el.accessibilityHint = "Actions available for other forms"
                el.accessibilityCustomActions = availableAlts.map { alt in
                    UIAccessibilityCustomAction(name: "Insert \(alt)") { [weak self] _ in
                        guard let self else { return false }
                        UIDevice.current.playInputClick()
                        self.insertRuneFromKeyboard(alt)
                        return true
                    }
                }
            }
            elements.append(el)
        }

        cachedA11yElements = elements
        accessibilityElements = elements
    }

    private func makeA11yElement(
        label: String,
        traits: UIAccessibilityTraits,
        frame: CGRect,
        activate: @escaping () -> Bool
    ) -> UIAccessibilityElement {
        let el = RuneAccessibilityElement(accessibilityContainer: self, onActivate: activate)
        el.accessibilityLabel = label
        el.accessibilityTraits = traits
        el.accessibilityFrameInContainerSpace = frame
        return el
    }

    private static func runicFont(size: CGFloat) -> UIFont {
        let fallback = CTFontDescriptorCreateWithNameAndSize("NotoSansRunic-Regular" as CFString, 0)
        let attrs: [CFString: Any] = [
            kCTFontNameAttribute: "WurdaRunes-Regular" as CFString,
            kCTFontCascadeListAttribute: [fallback] as CFArray,
        ]
        let descriptor = CTFontDescriptorCreateWithAttributes(attrs as CFDictionary)
        return UIFont(descriptor: descriptor, size: size)
    }
}

private final class RuneAccessibilityElement: UIAccessibilityElement {
    private let onActivate: () -> Bool

    init(accessibilityContainer container: Any, onActivate: @escaping () -> Bool) {
        self.onActivate = onActivate
        super.init(accessibilityContainer: container)
    }

    override func accessibilityActivate() -> Bool {
        onActivate()
    }
}

private final class RuneKeyCapView: UIView {
    let key: RuneKey
    private let runeLabel = UILabel()
    private let latinLabel = UILabel()
    private let altDot = UIView()
    private var lastShowLatin: Bool = true

    init(key: RuneKey) {
        self.key = key
        super.init(frame: .zero)
        isUserInteractionEnabled = false
        layer.cornerRadius = 7
        layer.cornerCurve = .continuous
        layer.borderWidth = 0.5
        layer.shadowOffset = CGSize(width: 0, height: 1)
        layer.shadowRadius = 0
        layer.shadowOpacity = 1.0

        runeLabel.text = key.rune
        runeLabel.textAlignment = .center
        runeLabel.adjustsFontSizeToFitWidth = true
        runeLabel.minimumScaleFactor = 0.7
        addSubview(runeLabel)

        latinLabel.text = key.latin
        latinLabel.textAlignment = .center
        latinLabel.lineLimit(1)
        addSubview(latinLabel)

        altDot.isHidden = key.alternates.isEmpty
        altDot.layer.cornerRadius = 2.25
        addSubview(altDot)
    }

    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    func configure(
        runeFont: UIFont,
        latinFont: UIFont,
        showLatin: Bool,
        fillColor: UIColor,
        textColor: UIColor,
        mutedColor: UIColor,
        accentColor: UIColor,
        borderColor: UIColor,
        shadowColor: UIColor
    ) {
        backgroundColor = fillColor
        layer.borderColor = borderColor.cgColor
        layer.shadowColor = shadowColor.cgColor

        runeLabel.font = runeFont
        runeLabel.textColor = textColor
        latinLabel.font = latinFont
        latinLabel.textColor = mutedColor
        latinLabel.isHidden = !showLatin
        altDot.backgroundColor = accentColor

        if lastShowLatin != showLatin {
            lastShowLatin = showLatin
            setNeedsLayout()
        }
    }

    override func layoutSubviews() {
        super.layoutSubviews()
        let w = bounds.width
        let h = bounds.height
        if lastShowLatin {
            let latinH: CGFloat = min(13, h * 0.30)
            let topPad: CGFloat = max(2, (h - latinH - 22) * 0.35)
            runeLabel.frame = CGRect(x: 1, y: topPad, width: w - 2, height: max(h - latinH - topPad - 1, 16))
            latinLabel.frame = CGRect(x: 1, y: h - latinH - 2, width: w - 2, height: latinH)
        } else {
            runeLabel.frame = bounds.insetBy(dx: 1, dy: 2)
        }
        let dotSize: CGFloat = 4.5
        altDot.frame = CGRect(x: w - dotSize - 3.5, y: 3.5, width: dotSize, height: dotSize)
    }
}

private final class RuneControlCapView: UIView {
    let controlID: KeyboardControlID
    private let titleLabel = UILabel()
    private let iconView = UIImageView()

    init(id: KeyboardControlID) {
        self.controlID = id
        super.init(frame: .zero)
        isUserInteractionEnabled = false
        layer.cornerCurve = .continuous
        layer.shadowOffset = CGSize(width: 0, height: 1)
        layer.shadowRadius = 0
        layer.shadowOpacity = 1.0

        titleLabel.textAlignment = .center
        titleLabel.adjustsFontSizeToFitWidth = true
        titleLabel.minimumScaleFactor = 0.72
        titleLabel.numberOfLines = 1
        addSubview(titleLabel)

        iconView.contentMode = .center
        addSubview(iconView)
    }

    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    func configure(
        title: String?,
        symbolName: String?,
        font: UIFont,
        textColor: UIColor,
        fillColor: UIColor,
        borderColor: UIColor,
        shadowColor: UIColor,
        cornerRadius: CGFloat
    ) {
        backgroundColor = fillColor
        layer.cornerRadius = cornerRadius
        layer.borderWidth = borderColor == .clear ? 0 : 0.5
        layer.borderColor = borderColor.cgColor
        layer.shadowColor = shadowColor.cgColor
        layer.shadowOpacity = shadowColor == .clear ? 0 : 1.0

        if let title {
            titleLabel.isHidden = false
            titleLabel.text = title
            titleLabel.font = font
            titleLabel.textColor = textColor
            iconView.isHidden = true
        } else if let symbolName {
            titleLabel.isHidden = true
            iconView.isHidden = false
            let cfg = UIImage.SymbolConfiguration(pointSize: font.pointSize, weight: .regular)
            iconView.image = UIImage(systemName: symbolName, withConfiguration: cfg)
            iconView.tintColor = textColor
        }
    }

    override func layoutSubviews() {
        super.layoutSubviews()
        titleLabel.frame = bounds.insetBy(dx: 2, dy: 0)
        iconView.frame = bounds
    }
}

private final class RuneKeyBubbleView: UIView {
    private let label = UILabel()

    override init(frame: CGRect) {
        super.init(frame: frame)
        layer.cornerRadius = 11
        layer.cornerCurve = .continuous
        layer.borderWidth = 0.5
        layer.shadowColor = UIColor.black.cgColor
        layer.shadowOpacity = 0.22
        layer.shadowRadius = 7
        layer.shadowOffset = CGSize(width: 0, height: 3)

        label.textAlignment = .center
        addSubview(label)
    }

    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    func configure(glyph: String, font: UIFont, fillColor: UIColor, textColor: UIColor, borderColor: UIColor) {
        backgroundColor = fillColor
        layer.borderColor = borderColor.cgColor
        label.text = glyph
        label.font = font
        label.textColor = textColor
    }

    override func layoutSubviews() {
        super.layoutSubviews()
        label.frame = bounds
    }
}

private final class RuneAlternatesPopupView: UIView {
    private var optionLabels: [UILabel] = []

    override init(frame: CGRect) {
        super.init(frame: frame)
        layer.cornerRadius = 11
        layer.cornerCurve = .continuous
        layer.borderWidth = 0.5
        layer.shadowColor = UIColor.black.cgColor
        layer.shadowOpacity = 0.26
        layer.shadowRadius = 10
        layer.shadowOffset = CGSize(width: 0, height: 3)
    }

    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    func configure(
        options: [String],
        selectedIndex: Int?,
        enabledIndices: Set<Int>? = nil,
        localItemFrames: [CGRect],
        font: UIFont,
        containerFill: UIColor,
        selectedFill: UIColor,
        textColor: UIColor,
        disabledTextColor: UIColor? = nil,
        borderColor: UIColor
    ) {
        backgroundColor = containerFill
        layer.borderColor = borderColor.cgColor

        while optionLabels.count < options.count {
            let l = UILabel()
            l.textAlignment = .center
            l.layer.cornerRadius = 7
            l.layer.cornerCurve = .continuous
            l.clipsToBounds = true
            addSubview(l)
            optionLabels.append(l)
        }
        while optionLabels.count > options.count {
            optionLabels.removeLast().removeFromSuperview()
        }

        for (idx, glyph) in options.enumerated() {
            let l = optionLabels[idx]
            l.text = glyph
            l.font = font
            if localItemFrames.indices.contains(idx) {
                l.frame = localItemFrames[idx]
            }
            let isEnabled = enabledIndices?.contains(idx) ?? true
            let isSelected = isEnabled && (selectedIndex == idx)
            l.backgroundColor = isSelected ? selectedFill : .clear
            l.textColor = isSelected ? .white : (isEnabled ? textColor : (disabledTextColor ?? textColor.withAlphaComponent(0.35)))
        }
    }
}

private extension UILabel {
    func lineLimit(_ count: Int) {
        numberOfLines = count
    }
}
