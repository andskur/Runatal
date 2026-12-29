// Adapted from wurda-dictionary-ui 1.1.0 (MIT License, Copyright (c) 2026 Wurda contributors).

#if !os(watchOS)
import SwiftUI
import Wurda
import WurdaDesign
import WurdaDesignUI

#if os(iOS)
import UIKit
#elseif os(macOS)
import AppKit
#endif

/// Compact 60x60 pt rounded row thumbnail decoded off the main thread at row pixel size.
/// Shows a quiet empty tile when an inscription has no bundled local photo.
public struct InscriptionRowThumbnailView: View {
    @Environment(\.displayScale) private var displayScale
    public let fileURL: URL?
    public let size: CGFloat

    public init(fileURL: URL?, size: CGFloat = 60) {
        self.fileURL = fileURL
        self.size = size
    }

    public var body: some View {
        let shape = RoundedRectangle(cornerRadius: 10, style: .continuous)
        Group {
            if let fileURL {
                InscriptionAsyncImage(
                    fileURL: fileURL,
                    maxPixelSize: Int(ceil(size * displayScale)),
                    contentMode: .fill,
                    useThumbnailCache: true
                )
                .frame(width: size, height: size)
                .background(WurdaColor.bgSurface)
                .clipShape(shape)
            } else {
                shape
                    .fill(WurdaColor.bgSurface)
                    .frame(width: size, height: size)
                    .overlay(shape.stroke(WurdaColor.border.opacity(0.6), lineWidth: 1))
                    .accessibilityHidden(true)
            }
        }
    }
}

/// Full-width uncropped photo (or swipeable carousel) placed first on an inscription page,
/// with its full credit caption directly underneath.
public struct InscriptionHeroPhotoView: View {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.displayScale) private var displayScale

    let signum: String
    let photos: [ResolvedInscriptionPhoto]
    let maxImageHeight: CGFloat
    let availableWidth: CGFloat

    @State private var selectedIndex = 0
    @State private var viewerPresented = false

    public init(
        signum: String,
        photos: [ResolvedInscriptionPhoto],
        maxImageHeight: CGFloat = 340,
        availableWidth: CGFloat = 360
    ) {
        self.signum = signum
        self.photos = photos
        self.maxImageHeight = maxImageHeight
        self.availableWidth = availableWidth
    }

    public var body: some View {
        if !photos.isEmpty {
            let safeIndex = min(max(selectedIndex, 0), photos.count - 1)
            VStack(alignment: .leading, spacing: WurdaSpace.s2) {
                if photos.count == 1 {
                    singlePhotoFrame(photos[0], index: 0, total: 1)
                } else {
                    carouselFrame(photos, activeIndex: safeIndex)
                }

                Text(Self.underlinedLinks(InscriptionPhotoCaptionBuilder.caption(for: photos[safeIndex].photo)))
                    .font(WurdaTypography.small)
                    .foregroundStyle(WurdaColor.textSecondary)
                    .tint(WurdaColor.accent)
                    .fixedSize(horizontal: false, vertical: true)
                    .textSelection(.enabled)
            }
            .onChange(of: photos.map(\.id)) { _, _ in
                selectedIndex = 0
            }
            #if os(iOS)
            .fullScreenCover(isPresented: $viewerPresented) {
                InscriptionPhotoViewer(
                    signum: signum,
                    photos: photos,
                    selectedIndex: $selectedIndex
                )
            }
            #else
            .sheet(isPresented: $viewerPresented) {
                InscriptionPhotoViewer(
                    signum: signum,
                    photos: photos,
                    selectedIndex: $selectedIndex
                )
            }
            #endif
        }
    }

    @ViewBuilder
    private func singlePhotoFrame(_ item: ResolvedInscriptionPhoto, index: Int, total: Int) -> some View {
        let ratio = max(CGFloat(max(item.photo.width, 1)) / CGFloat(max(item.photo.height, 1)), 0.55)
        let frameWidth = max(availableWidth, 220)
        let frameHeight = min(maxImageHeight, max(180, frameWidth / ratio))
        let maxPixel = Int(ceil(max(frameWidth, frameHeight) * displayScale))
        Button {
            selectedIndex = index
            viewerPresented = true
        } label: {
            InscriptionAsyncImage(
                fileURL: item.fileURL,
                maxPixelSize: maxPixel,
                contentMode: .fit
            )
            .frame(maxWidth: .infinity)
            .frame(height: frameHeight)
            .background(WurdaColor.runePanelBg)
            .clipShape(RoundedRectangle(cornerRadius: WurdaRadius.card, style: .continuous))
        }
        .buttonStyle(.plain)
        .accessibilityLabel(
            InscriptionPhotoCaptionBuilder.accessibilityLabel(
                signum: signum,
                photo: item.photo,
                index: index,
                total: total
            )
        )
        .accessibilityHint("Opens a larger view")
        .accessibilityIdentifier("inscription-photo-button")
    }

    @ViewBuilder
    private func carouselFrame(_ items: [ResolvedInscriptionPhoto], activeIndex: Int) -> some View {
        let minRatio = items
            .map { max(CGFloat(max($0.photo.width, 1)) / CGFloat(max($0.photo.height, 1)), 0.55) }
            .min() ?? 1.0
        let frameWidth = max(availableWidth, 220)
        let frameHeight = min(maxImageHeight, max(180, frameWidth / minRatio))
        let maxPixel = Int(ceil(max(frameWidth, frameHeight) * displayScale))

        ZStack {
            #if os(iOS)
            TabView(selection: $selectedIndex) {
                ForEach(Array(items.enumerated()), id: \.element.id) { idx, item in
                    Button {
                        selectedIndex = idx
                        viewerPresented = true
                    } label: {
                        InscriptionAsyncImage(
                            fileURL: item.fileURL,
                            maxPixelSize: maxPixel,
                            contentMode: .fit
                        )
                        .frame(maxWidth: .infinity, maxHeight: .infinity)
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel(
                        InscriptionPhotoCaptionBuilder.accessibilityLabel(
                            signum: signum,
                            photo: item.photo,
                            index: idx,
                            total: items.count
                        )
                    )
                    .accessibilityHint("Opens a larger view")
                    .tag(idx)
                }
            }
            .tabViewStyle(.page(indexDisplayMode: .never))
            .background(CarouselPopGestureCoordinator())
            #else
            let item = items[activeIndex]
            Button {
                viewerPresented = true
            } label: {
                InscriptionAsyncImage(
                    fileURL: item.fileURL,
                    maxPixelSize: maxPixel,
                    contentMode: .fit
                )
                .frame(maxWidth: .infinity, maxHeight: .infinity)
            }
            .buttonStyle(.plain)
            .accessibilityLabel(
                InscriptionPhotoCaptionBuilder.accessibilityLabel(
                    signum: signum,
                    photo: item.photo,
                    index: activeIndex,
                    total: items.count
                )
            )
            .accessibilityHint("Opens a larger view")
            .gesture(
                DragGesture(minimumDistance: 24)
                    .onEnded { value in
                        if value.translation.width < -40 {
                            step(by: 1, count: items.count)
                        } else if value.translation.width > 40 {
                            step(by: -1, count: items.count)
                        }
                    }
            )
            #endif

            HStack {
                carouselArrowButton(systemName: "chevron.left", label: "Previous photo") {
                    step(by: -1, count: items.count)
                }
                Spacer()
                carouselArrowButton(systemName: "chevron.right", label: "Next photo") {
                    step(by: 1, count: items.count)
                }
            }
            .padding(.horizontal, WurdaSpace.s2)

            VStack {
                Spacer()
                Text("\(activeIndex + 1) of \(items.count)")
                    .font(WurdaTypography.small.weight(.medium))
                    .foregroundStyle(WurdaColor.runePanelFg)
                    .padding(.horizontal, WurdaSpace.s3)
                    .padding(.vertical, 4)
                    .background(Capsule(style: .continuous).fill(WurdaColor.runePanelBg.opacity(0.92)))
                    .padding(.bottom, WurdaSpace.s2)
                    .accessibilityLabel("Photo \(activeIndex + 1) of \(items.count)")
            }
            .allowsHitTesting(false)
        }
        .frame(maxWidth: .infinity)
        .frame(height: frameHeight)
        .background(WurdaColor.runePanelBg)
        .clipShape(RoundedRectangle(cornerRadius: WurdaRadius.card, style: .continuous))
        #if os(macOS)
        .focusable()
        .onKeyPress(.leftArrow) {
            step(by: -1, count: items.count)
            return .handled
        }
        .onKeyPress(.rightArrow) {
            step(by: 1, count: items.count)
            return .handled
        }
        #endif
    }

    private func carouselArrowButton(
        systemName: String,
        label: String,
        action: @escaping () -> Void
    ) -> some View {
        Button(action: action) {
            Image(systemName: systemName)
                .font(.system(size: 16, weight: .semibold))
                .foregroundStyle(WurdaColor.runePanelFg)
                .frame(width: 44, height: 44)
                .background(Circle().fill(WurdaColor.runePanelBg.opacity(0.9)))
                .overlay(Circle().stroke(WurdaColor.runePanelMeta, lineWidth: 1))
                .contentShape(Circle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel(label)
    }

    static func underlinedLinks(_ source: AttributedString) -> AttributedString {
        var result = source
        for run in result.runs where run.link != nil {
            result[run.range].underlineStyle = .single
        }
        return result
    }

    private func step(by delta: Int, count: Int) {
        guard count > 1 else { return }
        let next = (selectedIndex + delta + count) % count
        if reduceMotion {
            selectedIndex = next
        } else {
            withAnimation(.easeInOut(duration: 0.2)) {
                selectedIndex = next
            }
        }
    }
}

/// Decodes an inscription photo off the main thread at the requested pixel cap.
struct InscriptionAsyncImage: View {
    let fileURL: URL
    let maxPixelSize: Int
    let contentMode: ContentMode
    var useThumbnailCache: Bool = false

    @State private var cgImage: CGImage?
    @State private var failed = false

    private var taskKey: String {
        "\(fileURL.path)#\(InscriptionPhotoImageCache.bucketedPixelSize(CGFloat(maxPixelSize)))#\(useThumbnailCache ? "t" : "f")"
    }

    var body: some View {
        Group {
            if let cgImage {
                #if os(iOS)
                Image(uiImage: UIImage(cgImage: cgImage))
                    .resizable()
                    .aspectRatio(contentMode: contentMode)
                #else
                Image(nsImage: NSImage(cgImage: cgImage, size: NSSize(width: cgImage.width, height: cgImage.height)))
                    .resizable()
                    .aspectRatio(contentMode: contentMode)
                #endif
            } else if failed {
                if useThumbnailCache {
                    Color.clear
                } else {
                    Text("This picture could not be loaded.")
                        .font(WurdaTypography.small)
                        .foregroundStyle(WurdaColor.runePanelMeta)
                        .multilineTextAlignment(.center)
                        .padding(WurdaSpace.s4)
                }
            } else if useThumbnailCache {
                Color.clear
            } else {
                ProgressView()
                    .tint(WurdaColor.runePanelFg)
            }
        }
        .task(id: taskKey) {
            failed = false
            let cache = useThumbnailCache ? InscriptionPhotoImageCache.thumbnailCache : InscriptionPhotoImageCache.shared
            let decoded = await cache.image(
                for: fileURL,
                maxPixelSize: maxPixelSize
            )
            if !Task.isCancelled {
                cgImage = decoded
                failed = (decoded == nil)
            }
        }
    }
}

/// Full-size photo viewer with pinch-to-zoom on iOS/iPadOS and zoom/arrow controls on macOS.
public struct InscriptionPhotoViewer: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    let signum: String
    let photos: [ResolvedInscriptionPhoto]
    @Binding var selectedIndex: Int

    #if os(macOS)
    @State private var zoomScale: CGFloat = 1.0
    @GestureState private var activeMagnification: CGFloat = 1.0
    #endif

    public init(
        signum: String,
        photos: [ResolvedInscriptionPhoto],
        selectedIndex: Binding<Int>
    ) {
        self.signum = signum
        self.photos = photos
        self._selectedIndex = selectedIndex
    }

    private var safeIndex: Int {
        min(max(selectedIndex, 0), max(photos.count - 1, 0))
    }

    public var body: some View {
        let activePhoto = photos[safeIndex]
        VStack(spacing: 0) {
            HStack(spacing: WurdaSpace.s3) {
                Text(signum)
                    .font(WurdaTypography.bodySemibold)
                    .foregroundStyle(WurdaColor.runePanelFg)

                if photos.count > 1 {
                    Text("\(safeIndex + 1) of \(photos.count)")
                        .font(WurdaTypography.small)
                        .foregroundStyle(WurdaColor.runePanelMeta)
                        .accessibilityLabel("Photo \(safeIndex + 1) of \(photos.count)")
                }

                Spacer()

                #if os(macOS)
                HStack(spacing: WurdaSpace.s1) {
                    Button {
                        zoomScale = max(1.0, zoomScale - 0.5)
                    } label: {
                        Image(systemName: "minus.magnifyingglass")
                            .frame(width: 36, height: 36)
                    }
                    .buttonStyle(.plain)
                    .foregroundStyle(WurdaColor.runePanelFg)
                    .accessibilityLabel("Zoom out")

                    Button {
                        zoomScale = 1.0
                    } label: {
                        Text("\(Int(round(zoomScale * 100)))%")
                            .font(WurdaTypography.small)
                            .frame(minWidth: 48, minHeight: 36)
                    }
                    .buttonStyle(.plain)
                    .foregroundStyle(WurdaColor.runePanelFg)
                    .accessibilityLabel("Reset zoom")

                    Button {
                        zoomScale = min(4.0, zoomScale + 0.5)
                    } label: {
                        Image(systemName: "plus.magnifyingglass")
                            .frame(width: 36, height: 36)
                    }
                    .buttonStyle(.plain)
                    .foregroundStyle(WurdaColor.runePanelFg)
                    .accessibilityLabel("Zoom in")
                }
                #endif

                Button {
                    dismiss()
                } label: {
                    Image(systemName: "xmark")
                        .font(.system(size: 16, weight: .semibold))
                        .foregroundStyle(WurdaColor.runePanelFg)
                        .frame(width: 44, height: 44)
                        .background(Circle().fill(WurdaColor.runePanelBg.opacity(0.9)))
                        .overlay(Circle().stroke(WurdaColor.runePanelMeta, lineWidth: 1))
                        .contentShape(Circle())
                }
                .buttonStyle(.plain)
                .keyboardShortcut(.cancelAction)
                .accessibilityLabel("Close photo")
                .accessibilityIdentifier("inscription-photo-close")
            }
            .padding(.horizontal, WurdaSpace.s4)
            .padding(.vertical, WurdaSpace.s2)

            ZStack {
                #if os(iOS)
                ZoomablePhotoRepresentable(
                    fileURL: activePhoto.fileURL,
                    accessibilityText: InscriptionPhotoCaptionBuilder.accessibilityLabel(
                        signum: signum,
                        photo: activePhoto.photo,
                        index: safeIndex,
                        total: photos.count
                    )
                )
                .id(activePhoto.id)
                #else
                GeometryReader { proxy in
                    let effectiveZoom = min(4.0, max(1.0, zoomScale * activeMagnification))
                    let baseW = max(proxy.size.width - 32, 200)
                    let baseH = max(proxy.size.height - 32, 200)
                    ScrollView([.horizontal, .vertical]) {
                        InscriptionAsyncImage(
                            fileURL: activePhoto.fileURL,
                            maxPixelSize: 2048,
                            contentMode: .fit
                        )
                        .frame(width: baseW * effectiveZoom, height: baseH * effectiveZoom)
                        .padding(16)
                    }
                    .gesture(
                        MagnifyGesture()
                            .updating($activeMagnification) { value, state, _ in
                                state = value.magnification
                            }
                            .onEnded { value in
                                zoomScale = min(4.0, max(1.0, zoomScale * value.magnification))
                            }
                    )
                    .onChange(of: selectedIndex) { _, _ in
                        zoomScale = 1.0
                    }
                }
                #endif

                if photos.count > 1 {
                    HStack {
                        Button {
                            step(by: -1)
                        } label: {
                            Image(systemName: "chevron.left")
                                .font(.system(size: 18, weight: .semibold))
                                .foregroundStyle(WurdaColor.runePanelFg)
                                .frame(width: 44, height: 44)
                                .background(Circle().fill(WurdaColor.runePanelBg.opacity(0.85)))
                                .overlay(Circle().stroke(WurdaColor.runePanelMeta, lineWidth: 1))
                        }
                        .buttonStyle(.plain)
                        .accessibilityLabel("Previous photo")

                        Spacer()

                        Button {
                            step(by: 1)
                        } label: {
                            Image(systemName: "chevron.right")
                                .font(.system(size: 18, weight: .semibold))
                                .foregroundStyle(WurdaColor.runePanelFg)
                                .frame(width: 44, height: 44)
                                .background(Circle().fill(WurdaColor.runePanelBg.opacity(0.85)))
                                .overlay(Circle().stroke(WurdaColor.runePanelMeta, lineWidth: 1))
                        }
                        .buttonStyle(.plain)
                        .accessibilityLabel("Next photo")
                    }
                    .padding(.horizontal, WurdaSpace.s3)
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)

            VStack(alignment: .leading, spacing: WurdaSpace.s1) {
                Text(InscriptionHeroPhotoView.underlinedLinks(InscriptionPhotoCaptionBuilder.caption(for: activePhoto.photo)))
                    .font(WurdaTypography.small)
                    .foregroundStyle(WurdaColor.runePanelMeta)
                    .tint(WurdaColor.runePanelFg)
                    .fixedSize(horizontal: false, vertical: true)
                    .textSelection(.enabled)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.horizontal, WurdaSpace.s4)
            .padding(.vertical, WurdaSpace.s3)
            .background(WurdaColor.runePanelBg)
        }
        .background(WurdaColor.runePanelBg.ignoresSafeArea())
        #if os(macOS)
        .frame(minWidth: 720, minHeight: 580)
        .onKeyPress(.leftArrow) {
            step(by: -1)
            return .handled
        }
        .onKeyPress(.rightArrow) {
            step(by: 1)
            return .handled
        }
        #endif
    }

    private func step(by delta: Int) {
        guard photos.count > 1 else { return }
        let next = (selectedIndex + delta + photos.count) % photos.count
        if reduceMotion {
            selectedIndex = next
        } else {
            withAnimation(.easeInOut(duration: 0.2)) {
                selectedIndex = next
            }
        }
    }
}

#if os(iOS)
/// Ensures the enclosing `UINavigationController` interactive pop gesture takes
/// precedence over the horizontal `TabView(.page)` scroll view at the left edge.
private struct CarouselPopGestureCoordinator: UIViewRepresentable {
    func makeUIView(context: Context) -> UIView {
        let view = PopCoordinatorView()
        view.isUserInteractionEnabled = false
        view.backgroundColor = .clear
        return view
    }

    func updateUIView(_ uiView: UIView, context: Context) {
        (uiView as? PopCoordinatorView)?.coordinatePopGesture()
    }

    private final class PopCoordinatorView: UIView {
        override func didMoveToWindow() {
            super.didMoveToWindow()
            DispatchQueue.main.async { [weak self] in
                self?.coordinatePopGesture()
            }
        }

        func coordinatePopGesture() {
            guard let nav = findNavigationController(),
                  let popGesture = nav.interactivePopGestureRecognizer,
                  let host = superview else { return }
            for scrollView in findScrollViews(in: host) where scrollView.isPagingEnabled {
                scrollView.panGestureRecognizer.require(toFail: popGesture)
            }
        }

        private func findNavigationController() -> UINavigationController? {
            var responder: UIResponder? = self
            while let current = responder {
                if let nav = current as? UINavigationController {
                    return nav
                }
                responder = current.next
            }
            return nil
        }

        private func findScrollViews(in root: UIView) -> [UIScrollView] {
            var result: [UIScrollView] = []
            if let sv = root as? UIScrollView {
                result.append(sv)
            }
            for child in root.subviews {
                result.append(contentsOf: findScrollViews(in: child))
            }
            return result
        }
    }
}

private struct ZoomablePhotoRepresentable: UIViewRepresentable {
    let fileURL: URL
    let accessibilityText: String

    func makeCoordinator() -> Coordinator {
        Coordinator()
    }

    func makeUIView(context: Context) -> UIScrollView {
        let scrollView = UIScrollView()
        scrollView.minimumZoomScale = 1.0
        scrollView.maximumZoomScale = 5.0
        scrollView.showsHorizontalScrollIndicator = false
        scrollView.showsVerticalScrollIndicator = false
        scrollView.backgroundColor = .clear
        scrollView.delegate = context.coordinator

        let imageView = UIImageView()
        imageView.contentMode = .scaleAspectFit
        imageView.translatesAutoresizingMaskIntoConstraints = false
        imageView.isAccessibilityElement = true
        imageView.accessibilityLabel = accessibilityText
        imageView.accessibilityTraits = .image
        scrollView.addSubview(imageView)

        NSLayoutConstraint.activate([
            imageView.leadingAnchor.constraint(equalTo: scrollView.contentLayoutGuide.leadingAnchor),
            imageView.trailingAnchor.constraint(equalTo: scrollView.contentLayoutGuide.trailingAnchor),
            imageView.topAnchor.constraint(equalTo: scrollView.contentLayoutGuide.topAnchor),
            imageView.bottomAnchor.constraint(equalTo: scrollView.contentLayoutGuide.bottomAnchor),
            imageView.widthAnchor.constraint(equalTo: scrollView.frameLayoutGuide.widthAnchor),
            imageView.heightAnchor.constraint(equalTo: scrollView.frameLayoutGuide.heightAnchor),
        ])

        let doubleTap = UITapGestureRecognizer(target: context.coordinator, action: #selector(Coordinator.handleDoubleTap(_:)))
        doubleTap.numberOfTapsRequired = 2
        scrollView.addGestureRecognizer(doubleTap)

        context.coordinator.scrollView = scrollView
        context.coordinator.imageView = imageView
        context.coordinator.load(url: fileURL)
        return scrollView
    }

    func updateUIView(_ scrollView: UIScrollView, context: Context) {
        context.coordinator.imageView?.accessibilityLabel = accessibilityText
        if context.coordinator.loadedURL != fileURL {
            scrollView.setZoomScale(1.0, animated: false)
            context.coordinator.load(url: fileURL)
        }
    }

    static func dismantleUIView(_ scrollView: UIScrollView, coordinator: Coordinator) {
        coordinator.loadTask?.cancel()
    }

    @MainActor
    final class Coordinator: NSObject, UIScrollViewDelegate {
        weak var scrollView: UIScrollView?
        weak var imageView: UIImageView?
        var loadedURL: URL?
        var loadTask: Task<Void, Never>?

        func load(url: URL) {
            loadTask?.cancel()
            loadedURL = url
            imageView?.image = nil
            loadTask = Task {
                let cgImage = await InscriptionPhotoImageCache.shared.image(for: url, maxPixelSize: 2048)
                guard !Task.isCancelled else { return }
                if let cgImage {
                    imageView?.image = UIImage(cgImage: cgImage)
                }
            }
        }

        func viewForZooming(in scrollView: UIScrollView) -> UIView? {
            imageView
        }

        @objc func handleDoubleTap(_ gesture: UITapGestureRecognizer) {
            guard let scrollView else { return }
            if scrollView.zoomScale > 1.05 {
                scrollView.setZoomScale(1.0, animated: true)
            } else {
                let point = gesture.location(in: imageView)
                let size = scrollView.bounds.size
                let targetScale: CGFloat = 2.5
                let w = size.width / targetScale
                let h = size.height / targetScale
                let rect = CGRect(x: point.x - w / 2, y: point.y - h / 2, width: w, height: h)
                scrollView.zoom(to: rect, animated: true)
            }
        }
    }
}
#endif
#endif
