import SwiftUI
import WurdaDesign
#if DEBUG
import AppKit
import ImageIO
import UniformTypeIdentifiers
import WurdaDesignUI
#endif

@main
struct RunatalMacApp: App {
    @State private var store = RunatalStore()

    init() {
        WurdaFonts.registerAll()
        StavelessFont.registerIfNeeded()
    }

    var body: some Scene {
        WindowGroup {
            RunatalRootView()
                .environment(store)
                .frame(minWidth: 820, minHeight: 560)
                #if DEBUG
                .task {
                    if let outPath = Self.screenshotOutputPath() {
                        await Self.captureScreenshotWhenReady(store: store, to: outPath)
                    }
                }
                #endif
        }
        .commands {
            CommandMenu("Navigate") {
                Button("Back") { store.goBack(isSplitLayout: true) }
                    .keyboardShortcut("[", modifiers: .command)
                    .disabled(!store.canGoBack(isSplitLayout: true))
                Divider()
                Button("Runes") { store.selectedTab = .runes }
                    .keyboardShortcut("1", modifiers: .command)
                Button("Poems") { store.selectedTab = .poems }
                    .keyboardShortcut("2", modifiers: .command)
                Button("Write") { store.selectedTab = .write }
                    .keyboardShortcut("3", modifiers: .command)
                Button("Inscriptions") { store.selectedTab = .inscriptions }
                    .keyboardShortcut("4", modifiers: .command)
                Button("More") { store.selectedTab = .more }
                    .keyboardShortcut("5", modifiers: .command)
                Divider()
                Button("Elder Futhark") {
                    store.selectedTab = .runes
                    store.selectedScriptTab = .elder
                }
                .keyboardShortcut("e", modifiers: [.command, .shift])
                Button("Younger Futhark") {
                    store.selectedTab = .runes
                    store.selectedScriptTab = .younger
                }
                .keyboardShortcut("y", modifiers: [.command, .shift])
                Button("Medieval runes") {
                    store.selectedTab = .runes
                    store.selectedScriptTab = .medieval
                }
                .keyboardShortcut("m", modifiers: [.command, .shift])
                Button("Anglo-Saxon runes") {
                    store.selectedTab = .runes
                    store.selectedScriptTab = .angloSaxon
                }
                .keyboardShortcut("a", modifiers: [.command, .shift])
            }
        }
    }

    #if DEBUG
    private static func screenshotOutputPath() -> String? {
        let args = ProcessInfo.processInfo.arguments
        guard let i = args.firstIndex(of: "--mac-screenshot-out"), i + 1 < args.count else {
            return nil
        }
        return args[i + 1]
    }

    @MainActor
    private static func captureScreenshotWhenReady(store: RunatalStore, to outPath: String) async {
        fputs("SHOT: waiting for store load...\n", stderr)
        for _ in 0..<100 {
            switch store.loadState {
            case .ready:
                if store.selectedTab == .inscriptions || store.selectedTab == .runes {
                    await store.ensureInscriptionsLoaded()
                    if store.mapState.viewMode == .map {
                        _ = await store.ensureMapFacetsLoaded()
                        _ = await store.ensureMapGeometryAndPointsLoaded()
                        try? await Task.sleep(nanoseconds: 2_000_000_000)
                    } else {
                        try? await Task.sleep(nanoseconds: 1_500_000_000)
                    }
                } else {
                    try? await Task.sleep(nanoseconds: 600_000_000)
                }
                await renderMacScreenshot(store: store, to: outPath)
                return
            case .failed(let msg):
                fputs("SHOT_ERROR: store failed: \(msg)\n", stderr)
                exit(2)
            case .loading:
                try? await Task.sleep(nanoseconds: 100_000_000)
            }
        }
        fputs("SHOT_ERROR: timed out waiting for store\n", stderr)
        exit(3)
    }

    @MainActor
    private static func renderMacScreenshot(store: RunatalStore, to outPath: String) async {
        let size = NSSize(width: 1440, height: 900)
        let rootView = DebugMacScreenshotView()
            .environment(store)
            .frame(width: size.width, height: size.height)
            .environment(\.colorScheme, .light)

        let hosting = NSHostingView(rootView: rootView)
        hosting.frame = NSRect(origin: .zero, size: size)
        hosting.appearance = NSAppearance(named: .aqua)

        let window = NSWindow(
            contentRect: NSRect(origin: .zero, size: size),
            styleMask: [.borderless],
            backing: .buffered,
            defer: false
        )
        window.appearance = NSAppearance(named: .aqua)
        window.backgroundColor = NSColor(red: 0.96, green: 0.94, blue: 0.91, alpha: 1.0)
        window.contentView = hosting
        window.makeKeyAndOrderFront(nil)
        hosting.layoutSubtreeIfNeeded()
        hosting.displayIfNeeded()
        try? await Task.sleep(nanoseconds: 500_000_000)
        hosting.layoutSubtreeIfNeeded()

        let targetW = 2880
        let targetH = 1800
        guard let rep = NSBitmapImageRep(
            bitmapDataPlanes: nil,
            pixelsWide: targetW,
            pixelsHigh: targetH,
            bitsPerSample: 8,
            samplesPerPixel: 4,
            hasAlpha: true,
            isPlanar: false,
            colorSpaceName: .deviceRGB,
            bytesPerRow: 0,
            bitsPerPixel: 0
        ) else {
            fputs("ERROR: failed to create bitmap rep\n", stderr)
            exit(1)
        }
        rep.size = size
        hosting.cacheDisplay(in: hosting.bounds, to: rep)

        guard let src = rep.cgImage,
              let colorSpace = CGColorSpace(name: CGColorSpace.sRGB),
              let ctx = CGContext(
                  data: nil,
                  width: targetW,
                  height: targetH,
                  bitsPerComponent: 8,
                  bytesPerRow: 0,
                  space: colorSpace,
                  bitmapInfo: CGImageAlphaInfo.noneSkipLast.rawValue
              ) else {
            fputs("ERROR: failed to create opaque CGContext\n", stderr)
            exit(1)
        }
        ctx.setFillColor(red: 0.96, green: 0.94, blue: 0.91, alpha: 1.0)
        ctx.fill(CGRect(x: 0, y: 0, width: targetW, height: targetH))
        ctx.draw(src, in: CGRect(x: 0, y: 0, width: targetW, height: targetH))

        guard let outCG = ctx.makeImage() else {
            fputs("ERROR: failed to render opaque CGImage\n", stderr)
            exit(1)
        }
        let outURL = URL(fileURLWithPath: outPath)
        try? FileManager.default.createDirectory(
            at: outURL.deletingLastPathComponent(),
            withIntermediateDirectories: true
        )
        guard let dest = CGImageDestinationCreateWithURL(
            outURL as CFURL,
            UTType.png.identifier as CFString,
            1,
            nil
        ) else {
            fputs("ERROR: failed to create PNG destination\n", stderr)
            exit(1)
        }
        CGImageDestinationAddImage(dest, outCG, nil)
        if CGImageDestinationFinalize(dest) {
            fputs("CAPTURED: \(outPath) (\(targetW)x\(targetH), opaque)\n", stderr)
            exit(0)
        } else {
            fputs("ERROR: failed to finalize PNG\n", stderr)
            exit(1)
        }
    }
    #endif
}

#if DEBUG
private struct DebugMacScreenshotView: View {
    @Environment(RunatalStore.self) private var store

    var body: some View {
        HStack(spacing: 0) {
            VStack(alignment: .leading, spacing: WurdaSpace.s2) {
                HStack(spacing: 8) {
                    Circle().fill(Color(red: 1.0, green: 0.37, blue: 0.34)).frame(width: 12, height: 12)
                    Circle().fill(Color(red: 1.0, green: 0.74, blue: 0.18)).frame(width: 12, height: 12)
                    Circle().fill(Color(red: 0.15, green: 0.79, blue: 0.25)).frame(width: 12, height: 12)
                }
                .padding(.bottom, WurdaSpace.s3)

                Text("Runatal")
                    .font(WurdaTypography.heading)
                    .foregroundStyle(WurdaColor.textPrimary)
                    .padding(.horizontal, WurdaSpace.s2)
                    .padding(.bottom, WurdaSpace.s2)

                ForEach(AppTab.allCases) { tab in
                    let isSelected = store.selectedTab == tab
                    HStack(spacing: 10) {
                        if tab == .runes {
                            Image("RuneTabIcon")
                                .renderingMode(.template)
                                .resizable()
                                .scaledToFit()
                                .frame(width: 16, height: 16)
                        } else {
                            Image(systemName: tab.systemImage)
                                .font(.system(size: 14, weight: .medium))
                                .frame(width: 16, height: 16)
                        }
                        Text(tab.title)
                            .font(WurdaTypography.body.weight(isSelected ? .semibold : .regular))
                        Spacer()
                    }
                    .foregroundStyle(isSelected ? WurdaColor.accent : WurdaColor.textPrimary)
                    .padding(.horizontal, WurdaSpace.s3)
                    .padding(.vertical, 8)
                    .background(
                        RoundedRectangle(cornerRadius: 8, style: .continuous)
                            .fill(isSelected ? WurdaColor.accent.opacity(0.12) : Color.clear)
                    )
                }
                Spacer()
            }
            .padding(WurdaSpace.s4)
            .frame(width: 220)
            .frame(maxHeight: .infinity)
            .background(WurdaColor.bgSurface)

            Rectangle()
                .fill(WurdaColor.border)
                .frame(width: 1)

            Group {
                switch store.selectedTab {
                case .runes:
                    RunesView(useSplitLayout: true)
                case .poems:
                    PoemsView(useSplitLayout: true)
                case .write:
                    WriteView()
                case .inscriptions:
                    InscriptionsView(useSplitLayout: true)
                case .more:
                    MoreView()
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .background(WurdaColor.bgPage)
        }
        .background(WurdaColor.bgPage)
    }
}
#endif
