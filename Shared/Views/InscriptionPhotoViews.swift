// Adapted from wurda-dictionary-ui 2.0.0 (MIT License, Copyright (c) 2026 Wurda contributors).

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

// MARK: - Thumbnails & Placeholders

/// Compact 60x60 pt rounded row thumbnail decoded off the main thread at row pixel size.
/// Shows a quiet default drawing by object kind when an inscription has no bundled photo.
public struct InscriptionRowThumbnailView: View {
    @Environment(\.displayScale) private var displayScale
    public let fileURL: URL?
    public let placeholderKind: InscriptionPlaceholderKind
    public let size: CGFloat

    public init(
        fileURL: URL?,
        placeholderKind: InscriptionPlaceholderKind = .other,
        size: CGFloat = 60
    ) {
        self.fileURL = fileURL
        self.placeholderKind = placeholderKind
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
                    useThumbnailCache: true,
                    placeholderKind: placeholderKind
                )
                .frame(width: size, height: size)
                .background(WurdaColor.bgSurface)
                .clipShape(shape)
            } else {
                placeholderTile(shape: shape)
            }
        }
    }

    private func placeholderTile(shape: RoundedRectangle) -> some View {
        Image(placeholderKind.assetName)
            .resizable()
            .scaledToFit()
            .padding(size * 0.08)
            .frame(width: size, height: size)
            .background(WurdaColor.bgSurface)
            .clipShape(shape)
            .accessibilityHidden(true)
    }
}

/// Quiet full-width banner shown at the top of an inscription page when no bundled photo exists.
public struct InscriptionPlaceholderBannerView: View {
    public let kind: InscriptionPlaceholderKind
    public let height: CGFloat

    public init(kind: InscriptionPlaceholderKind, height: CGFloat = 150) {
        self.kind = kind
        self.height = height
    }

    public var body: some View {
        ZStack {
            RoundedRectangle(cornerRadius: WurdaRadius.card, style: .continuous)
                .fill(WurdaColor.bgSurface)
            Image(kind.assetName)
                .resizable()
                .scaledToFit()
                .frame(maxHeight: max(height - 28, 72))
        }
        .frame(maxWidth: .infinity)
        .frame(height: height)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("No photo")
    }
}

// MARK: - Inline Hero Photo & Carousel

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
    @FocusState private var carouselFocused: Bool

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
                .presentationBackground(.clear)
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
                    .accessibilityIdentifier(idx == activeIndex ? "inscription-photo-button" : "inscription-photo-button-\(idx)")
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
            .accessibilityIdentifier("inscription-photo-button")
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
                .accessibilityIdentifier("inscription-photo-prev")

                Spacer()

                carouselArrowButton(systemName: "chevron.right", label: "Next photo") {
                    step(by: 1, count: items.count)
                }
                .accessibilityIdentifier("inscription-photo-next")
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
                    .accessibilityIdentifier("inscription-photo-count")
            }
            .allowsHitTesting(false)
        }
        .frame(maxWidth: .infinity)
        .frame(height: frameHeight)
        .background(WurdaColor.runePanelBg)
        .clipShape(RoundedRectangle(cornerRadius: WurdaRadius.card, style: .continuous))
        #if os(macOS)
        .focusable()
        .focused($carouselFocused)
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
    var placeholderKind: InscriptionPlaceholderKind? = nil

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
                    if let placeholderKind {
                        Image(placeholderKind.assetName)
                            .resizable()
                            .scaledToFit()
                            .padding(4)
                    } else {
                        Color.clear
                    }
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

// MARK: - Full-Screen Photo Viewer

/// Full-size photo viewer with interactive swipe paging, swipe-down dismiss, pinch-to-zoom,
/// double-tap zoom, and macOS two-finger trackpad swipe controls.
public struct InscriptionPhotoViewer: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    let signum: String
    let photos: [ResolvedInscriptionPhoto]
    @Binding var selectedIndex: Int

    @State private var backdropOpacity: Double = 1.0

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
                        .accessibilityIdentifier("inscription-photo-viewer-count")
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
            .opacity(backdropOpacity)

            ZStack {
                #if os(iOS)
                ZoomablePhotoRepresentable(
                    signum: signum,
                    photos: photos,
                    selectedIndex: $selectedIndex,
                    reduceMotion: reduceMotion,
                    onBackdropOpacityChange: { opacity in
                        backdropOpacity = opacity
                    },
                    onDismiss: {
                        var transaction = Transaction()
                        transaction.disablesAnimations = true
                        withTransaction(transaction) {
                            dismiss()
                        }
                    }
                )
                .frame(maxWidth: .infinity, maxHeight: .infinity)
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
                        .id(activePhoto.id)
                        .transition(.opacity)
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
                    .background(
                        MacTrackpadSwipeMonitor(
                            isZoomed: PhotoViewerGestureDecider.isZoomed(effectiveZoom),
                            currentIndex: safeIndex,
                            photoCount: photos.count,
                            onStep: { delta in
                                step(by: delta, wrap: false)
                            }
                        )
                    )
                    .onChange(of: selectedIndex) { _, _ in
                        zoomScale = 1.0
                    }
                }
                #endif

                if photos.count > 1 {
                    HStack {
                        Button {
                            step(by: -1, wrap: true)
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
                        .accessibilityIdentifier("inscription-photo-viewer-prev")

                        Spacer()

                        Button {
                            step(by: 1, wrap: true)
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
                        .accessibilityIdentifier("inscription-photo-viewer-next")
                    }
                    .padding(.horizontal, WurdaSpace.s3)
                    .opacity(backdropOpacity)
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .zIndex(1)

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
            .background(WurdaColor.runePanelBg.opacity(backdropOpacity))
            .opacity(backdropOpacity)
        }
        .background(WurdaColor.runePanelBg.opacity(backdropOpacity).ignoresSafeArea())
        .accessibilityAction(.escape) {
            dismiss()
        }
        #if os(macOS)
        .frame(minWidth: 720, minHeight: 580)
        .onKeyPress(.leftArrow) {
            step(by: -1, wrap: true)
            return .handled
        }
        .onKeyPress(.rightArrow) {
            step(by: 1, wrap: true)
            return .handled
        }
        #endif
    }

    private func step(by delta: Int, wrap: Bool) {
        guard photos.count > 1 else { return }
        let next: Int
        if wrap {
            next = (safeIndex + delta + photos.count) % photos.count
        } else {
            next = min(max(safeIndex + delta, 0), photos.count - 1)
            guard next != safeIndex else { return }
        }
        if reduceMotion {
            withAnimation(.easeInOut(duration: 0.16)) {
                selectedIndex = next
            }
        } else {
            withAnimation(.easeInOut(duration: 0.2)) {
                selectedIndex = next
            }
        }
    }
}

// MARK: - iOS Left-Edge Pop Coordination & Interactive Pager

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

private final class InteractivePhotoPagerView: UIView {
    let prevScrollView = UIScrollView()
    let currentScrollView = UIScrollView()
    let nextScrollView = UIScrollView()

    let prevImageView = UIImageView()
    let currentImageView = UIImageView()
    let nextImageView = UIImageView()

    let pageGap: CGFloat = 24
    var isGestureOrTransitionActive = false
    var onEscape: (() -> Void)?

    override init(frame: CGRect) {
        super.init(frame: frame)
        backgroundColor = .clear
        clipsToBounds = false

        configureSlot(scrollView: prevScrollView, imageView: prevImageView, accessible: false)
        configureSlot(scrollView: currentScrollView, imageView: currentImageView, accessible: true)
        configureSlot(scrollView: nextScrollView, imageView: nextImageView, accessible: false)

        currentImageView.accessibilityIdentifier = "inscription-photo-viewer-image"
        prevScrollView.isUserInteractionEnabled = false
        nextScrollView.isUserInteractionEnabled = false
        currentScrollView.isScrollEnabled = false
    }

    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    private func configureSlot(scrollView: UIScrollView, imageView: UIImageView, accessible: Bool) {
        scrollView.minimumZoomScale = 1.0
        scrollView.maximumZoomScale = 5.0
        scrollView.showsHorizontalScrollIndicator = false
        scrollView.showsVerticalScrollIndicator = false
        scrollView.contentInsetAdjustmentBehavior = .never
        scrollView.backgroundColor = .clear
        scrollView.bouncesZoom = true
        scrollView.accessibilityElementsHidden = !accessible

        imageView.contentMode = .scaleAspectFit
        imageView.translatesAutoresizingMaskIntoConstraints = false
        imageView.isAccessibilityElement = accessible
        imageView.accessibilityTraits = .image

        scrollView.addSubview(imageView)
        addSubview(scrollView)

        NSLayoutConstraint.activate([
            imageView.leadingAnchor.constraint(equalTo: scrollView.contentLayoutGuide.leadingAnchor),
            imageView.trailingAnchor.constraint(equalTo: scrollView.contentLayoutGuide.trailingAnchor),
            imageView.topAnchor.constraint(equalTo: scrollView.contentLayoutGuide.topAnchor),
            imageView.bottomAnchor.constraint(equalTo: scrollView.contentLayoutGuide.bottomAnchor),
            imageView.widthAnchor.constraint(equalTo: scrollView.frameLayoutGuide.widthAnchor),
            imageView.heightAnchor.constraint(equalTo: scrollView.frameLayoutGuide.heightAnchor),
        ])
    }

    override func layoutSubviews() {
        super.layoutSubviews()
        guard !isGestureOrTransitionActive else { return }
        layoutRestingFrames()
    }

    func layoutRestingFrames(offsetX: CGFloat = 0) {
        let w = bounds.width
        let h = bounds.height
        guard w > 0, h > 0 else { return }
        let stride = w + pageGap
        prevScrollView.frame = CGRect(x: -stride + offsetX, y: 0, width: w, height: h)
        currentScrollView.frame = CGRect(x: offsetX, y: 0, width: w, height: h)
        nextScrollView.frame = CGRect(x: stride + offsetX, y: 0, width: w, height: h)
    }

    override func accessibilityPerformEscape() -> Bool {
        onEscape?()
        return true
    }
}

private struct ZoomablePhotoRepresentable: UIViewRepresentable {
    let signum: String
    let photos: [ResolvedInscriptionPhoto]
    @Binding var selectedIndex: Int
    let reduceMotion: Bool
    let onBackdropOpacityChange: (Double) -> Void
    let onDismiss: () -> Void

    func makeCoordinator() -> Coordinator {
        Coordinator(parent: self)
    }

    func makeUIView(context: Context) -> InteractivePhotoPagerView {
        let view = InteractivePhotoPagerView()
        let coordinator = context.coordinator
        coordinator.pagerView = view

        view.currentScrollView.delegate = coordinator
        view.onEscape = { [weak coordinator] in
            coordinator?.parent.onDismiss()
        }

        let doubleTap = UITapGestureRecognizer(target: coordinator, action: #selector(Coordinator.handleDoubleTap(_:)))
        doubleTap.numberOfTapsRequired = 2
        view.currentScrollView.addGestureRecognizer(doubleTap)

        let pan = UIPanGestureRecognizer(target: coordinator, action: #selector(Coordinator.handlePan(_:)))
        pan.maximumNumberOfTouches = 1
        pan.delegate = coordinator
        view.addGestureRecognizer(pan)
        coordinator.panGesture = pan

        let safeIdx = clampedIndex(selectedIndex)
        coordinator.displayedIndex = safeIdx
        coordinator.reloadSlots(around: safeIdx, animatedFade: false)
        return view
    }

    func updateUIView(_ view: InteractivePhotoPagerView, context: Context) {
        let coordinator = context.coordinator
        coordinator.parent = self

        let safeIdx = clampedIndex(selectedIndex)
        view.currentImageView.accessibilityLabel = accessibilityLabel(for: safeIdx)

        guard !coordinator.isAnimatingTransition, !coordinator.isDragging else { return }

        if coordinator.displayedIndex != safeIdx || coordinator.loadedPhotoIDs != photos.map(\.id) {
            let previousIndex = coordinator.displayedIndex
            view.currentScrollView.setZoomScale(1.0, animated: false)
            view.currentScrollView.isScrollEnabled = false
            coordinator.displayedIndex = safeIdx
            coordinator.reloadSlots(around: safeIdx, animatedFade: previousIndex != safeIdx)
        }
    }

    static func dismantleUIView(_ view: InteractivePhotoPagerView, coordinator: Coordinator) {
        coordinator.cancelAllLoads()
    }

    private func clampedIndex(_ index: Int) -> Int {
        min(max(index, 0), max(photos.count - 1, 0))
    }

    private func accessibilityLabel(for index: Int) -> String {
        guard photos.indices.contains(index) else { return signum }
        return InscriptionPhotoCaptionBuilder.accessibilityLabel(
            signum: signum,
            photo: photos[index].photo,
            index: index,
            total: photos.count
        )
    }

    @MainActor
    final class Coordinator: NSObject, UIScrollViewDelegate, UIGestureRecognizerDelegate {
        var parent: ZoomablePhotoRepresentable
        weak var pagerView: InteractivePhotoPagerView?
        weak var panGesture: UIPanGestureRecognizer?

        var displayedIndex = 0
        var loadedPhotoIDs: [String] = []
        var isDragging = false
        var isAnimatingTransition = false
        private var lockedAxis: PhotoViewerDragAxis = .undecided

        private var prevURL: URL?
        private var currentURL: URL?
        private var nextURL: URL?

        private var prevTask: Task<Void, Never>?
        private var currentTask: Task<Void, Never>?
        private var nextTask: Task<Void, Never>?

        init(parent: ZoomablePhotoRepresentable) {
            self.parent = parent
        }

        func cancelAllLoads() {
            prevTask?.cancel()
            currentTask?.cancel()
            nextTask?.cancel()
        }

        func reloadSlots(around index: Int, animatedFade: Bool) {
            guard let pagerView, !parent.photos.isEmpty else { return }
            let photos = parent.photos
            let clamped = min(max(index, 0), photos.count - 1)
            loadedPhotoIDs = photos.map(\.id)

            let prevTarget = clamped > 0 ? photos[clamped - 1].fileURL : nil
            let currentTarget = photos[clamped].fileURL
            let nextTarget = clamped < photos.count - 1 ? photos[clamped + 1].fileURL : nil

            pagerView.currentImageView.accessibilityLabel = InscriptionPhotoCaptionBuilder.accessibilityLabel(
                signum: parent.signum,
                photo: photos[clamped].photo,
                index: clamped,
                total: photos.count
            )

            loadSlot(
                url: prevTarget,
                storedURL: &prevURL,
                task: &prevTask,
                imageView: pagerView.prevImageView,
                animatedFade: false
            )
            loadSlot(
                url: currentTarget,
                storedURL: &currentURL,
                task: &currentTask,
                imageView: pagerView.currentImageView,
                animatedFade: animatedFade
            )
            loadSlot(
                url: nextTarget,
                storedURL: &nextURL,
                task: &nextTask,
                imageView: pagerView.nextImageView,
                animatedFade: false
            )
        }

        private func loadSlot(
            url: URL?,
            storedURL: inout URL?,
            task: inout Task<Void, Never>?,
            imageView: UIImageView,
            animatedFade: Bool
        ) {
            guard let url else {
                task?.cancel()
                storedURL = nil
                imageView.image = nil
                return
            }
            if storedURL == url, imageView.image != nil {
                return
            }
            task?.cancel()
            storedURL = url
            if !animatedFade {
                imageView.image = nil
            }
            task = Task { [weak imageView] in
                let cgImage = await InscriptionPhotoImageCache.shared.image(for: url, maxPixelSize: 2048)
                guard !Task.isCancelled, let imageView else { return }
                let uiImage = cgImage.map { UIImage(cgImage: $0) }
                if animatedFade, let uiImage {
                    UIView.transition(
                        with: imageView,
                        duration: 0.18,
                        options: [.transitionCrossDissolve, .allowUserInteraction]
                    ) {
                        imageView.image = uiImage
                    }
                } else {
                    imageView.image = uiImage
                }
            }
        }

        func viewForZooming(in scrollView: UIScrollView) -> UIView? {
            guard scrollView === pagerView?.currentScrollView else { return nil }
            return pagerView?.currentImageView
        }

        func scrollViewDidZoom(_ scrollView: UIScrollView) {
            guard scrollView === pagerView?.currentScrollView else { return }
            scrollView.isScrollEnabled = PhotoViewerGestureDecider.isZoomed(scrollView.zoomScale)
        }

        func scrollViewDidEndZooming(_ scrollView: UIScrollView, with view: UIView?, atScale scale: CGFloat) {
            guard scrollView === pagerView?.currentScrollView else { return }
            let zoomed = PhotoViewerGestureDecider.isZoomed(scale)
            scrollView.isScrollEnabled = zoomed
            if !zoomed && abs(scale - 1.0) > 0.001 {
                scrollView.setZoomScale(1.0, animated: !parent.reduceMotion)
            }
        }

        @objc func handleDoubleTap(_ gesture: UITapGestureRecognizer) {
            guard let scrollView = pagerView?.currentScrollView,
                  let imageView = pagerView?.currentImageView
            else { return }
            if PhotoViewerGestureDecider.isZoomed(scrollView.zoomScale) {
                scrollView.setZoomScale(1.0, animated: !parent.reduceMotion)
                scrollView.isScrollEnabled = false
            } else {
                let point = gesture.location(in: imageView)
                let size = scrollView.bounds.size
                let targetScale: CGFloat = 2.5
                let w = size.width / targetScale
                let h = size.height / targetScale
                let rect = CGRect(x: point.x - w / 2, y: point.y - h / 2, width: w, height: h)
                scrollView.isScrollEnabled = true
                scrollView.zoom(to: rect, animated: !parent.reduceMotion)
            }
        }

        func gestureRecognizerShouldBegin(_ gestureRecognizer: UIGestureRecognizer) -> Bool {
            guard gestureRecognizer === panGesture, let pagerView else { return true }
            if isAnimatingTransition {
                return false
            }
            if PhotoViewerGestureDecider.isZoomed(pagerView.currentScrollView.zoomScale) {
                return false
            }
            return true
        }

        func gestureRecognizer(
            _ gestureRecognizer: UIGestureRecognizer,
            shouldRecognizeSimultaneouslyWith otherGestureRecognizer: UIGestureRecognizer
        ) -> Bool {
            false
        }

        @objc func handlePan(_ gesture: UIPanGestureRecognizer) {
            guard let pagerView else { return }
            let translationPoint = gesture.translation(in: pagerView)
            let velocityPoint = gesture.velocity(in: pagerView)
            let translation = CGSize(width: translationPoint.x, height: translationPoint.y)
            let velocity = CGSize(width: velocityPoint.x, height: velocityPoint.y)
            let zoomScale = pagerView.currentScrollView.zoomScale

            switch gesture.state {
            case .began:
                isDragging = true
                pagerView.isGestureOrTransitionActive = true
                lockedAxis = .undecided

            case .changed:
                lockedAxis = PhotoViewerGestureDecider.lockAxis(
                    translation: translation,
                    zoomScale: zoomScale,
                    photoCount: parent.photos.count,
                    currentAxis: lockedAxis
                )

                switch lockedAxis {
                case .horizontal:
                    pagerView.prevScrollView.isHidden = false
                    pagerView.nextScrollView.isHidden = false
                    pagerView.currentScrollView.transform = .identity
                    pagerView.currentScrollView.alpha = 1.0
                    parent.onBackdropOpacityChange(1.0)
                    if !parent.reduceMotion {
                        let offsetX = PhotoViewerGestureDecider.horizontalDisplayOffset(
                            translationX: translation.width,
                            containerWidth: pagerView.bounds.width,
                            currentIndex: displayedIndex,
                            photoCount: parent.photos.count
                        )
                        pagerView.layoutRestingFrames(offsetX: offsetX)
                    } else {
                        pagerView.layoutRestingFrames(offsetX: 0)
                    }

                case .verticalDown:
                    pagerView.prevScrollView.isHidden = true
                    pagerView.nextScrollView.isHidden = true
                    let dragY = max(0, translation.height)
                    let alpha = PhotoViewerGestureDecider.dismissBackdropOpacity(
                        translationY: dragY,
                        containerHeight: pagerView.bounds.height
                    )
                    parent.onBackdropOpacityChange(alpha)
                    if !parent.reduceMotion {
                        let scale = PhotoViewerGestureDecider.dismissPhotoScale(
                            translationY: dragY,
                            containerHeight: pagerView.bounds.height
                        )
                        pagerView.currentScrollView.transform = CGAffineTransform(
                            translationX: translation.width * 0.25,
                            y: dragY
                        ).scaledBy(x: scale, y: scale)
                        pagerView.currentScrollView.alpha = 1.0
                    } else {
                        pagerView.currentScrollView.transform = .identity
                        pagerView.currentScrollView.alpha = CGFloat(alpha)
                    }

                case .undecided, .panZoomed:
                    break
                }

            case .ended, .cancelled, .failed:
                isDragging = false
                let effectiveAxis: PhotoViewerDragAxis
                if lockedAxis == .undecided {
                    effectiveAxis = PhotoViewerGestureDecider.lockAxis(
                        translation: translation,
                        zoomScale: zoomScale,
                        photoCount: parent.photos.count,
                        currentAxis: .undecided
                    )
                } else {
                    effectiveAxis = lockedAxis
                }
                let metrics = PhotoViewerGestureMetrics(
                    translation: translation,
                    velocity: velocity,
                    containerSize: pagerView.bounds.size,
                    zoomScale: zoomScale,
                    currentIndex: displayedIndex,
                    photoCount: parent.photos.count,
                    lockedAxis: effectiveAxis
                )
                let outcome = gesture.state == .ended
                    ? PhotoViewerGestureDecider.decideOutcome(metrics)
                    : .springBack
                lockedAxis = .undecided
                handleOutcome(outcome, in: pagerView)

            default:
                break
            }
        }

        private func handleOutcome(_ outcome: PhotoViewerGestureOutcome, in pagerView: InteractivePhotoPagerView) {
            switch outcome {
            case .nextPhoto:
                transitionToPage(displayedIndex + 1, direction: 1, in: pagerView)
            case .previousPhoto:
                transitionToPage(displayedIndex - 1, direction: -1, in: pagerView)
            case .closeViewer:
                animateDismiss(in: pagerView)
            case .springBack, .moveZoomed:
                animateSpringBack(in: pagerView)
            }
        }

        private func transitionToPage(_ targetIndex: Int, direction: Int, in pagerView: InteractivePhotoPagerView) {
            guard parent.photos.indices.contains(targetIndex) else {
                animateSpringBack(in: pagerView)
                return
            }

            isAnimatingTransition = true
            pagerView.isGestureOrTransitionActive = true

            let preloadedImage = direction > 0 ? pagerView.nextImageView.image : pagerView.prevImageView.image
            let targetPhoto = parent.photos[targetIndex]

            displayedIndex = targetIndex
            parent.selectedIndex = targetIndex

            if parent.reduceMotion {
                pagerView.currentScrollView.transform = .identity
                pagerView.currentScrollView.alpha = 1.0
                pagerView.currentScrollView.setZoomScale(1.0, animated: false)
                pagerView.currentScrollView.isScrollEnabled = false
                pagerView.prevScrollView.isHidden = false
                pagerView.nextScrollView.isHidden = false
                pagerView.layoutRestingFrames(offsetX: 0)

                if let preloadedImage {
                    currentTask?.cancel()
                    currentURL = targetPhoto.fileURL
                    UIView.transition(
                        with: pagerView.currentImageView,
                        duration: 0.18,
                        options: [.transitionCrossDissolve]
                    ) {
                        pagerView.currentImageView.image = preloadedImage
                    }
                    reloadSlots(around: targetIndex, animatedFade: false)
                } else {
                    reloadSlots(around: targetIndex, animatedFade: true)
                }

                isAnimatingTransition = false
                pagerView.isGestureOrTransitionActive = false
                return
            }

            let targetOffset = direction > 0
                ? -(pagerView.bounds.width + pagerView.pageGap)
                : (pagerView.bounds.width + pagerView.pageGap)

            UIView.animate(
                withDuration: 0.28,
                delay: 0,
                usingSpringWithDamping: 0.9,
                initialSpringVelocity: 0,
                options: [.curveEaseOut]
            ) {
                pagerView.layoutRestingFrames(offsetX: targetOffset)
                self.parent.onBackdropOpacityChange(1.0)
            } completion: { _ in
                if let preloadedImage {
                    self.currentTask?.cancel()
                    self.currentURL = targetPhoto.fileURL
                    pagerView.currentImageView.image = preloadedImage
                }
                pagerView.currentScrollView.transform = .identity
                pagerView.currentScrollView.alpha = 1.0
                pagerView.currentScrollView.setZoomScale(1.0, animated: false)
                pagerView.currentScrollView.isScrollEnabled = false
                pagerView.prevScrollView.isHidden = false
                pagerView.nextScrollView.isHidden = false
                pagerView.layoutRestingFrames(offsetX: 0)
                self.reloadSlots(around: targetIndex, animatedFade: false)
                self.isAnimatingTransition = false
                pagerView.isGestureOrTransitionActive = false
            }
        }

        private func animateDismiss(in pagerView: InteractivePhotoPagerView) {
            isAnimatingTransition = true
            pagerView.isGestureOrTransitionActive = true

            UIView.animate(
                withDuration: 0.2,
                delay: 0,
                options: [.curveEaseIn]
            ) {
                self.parent.onBackdropOpacityChange(0.0)
                if self.parent.reduceMotion {
                    pagerView.currentScrollView.alpha = 0.0
                } else {
                    let dropY = max(pagerView.bounds.height * 0.6, 320)
                    pagerView.currentScrollView.transform = CGAffineTransform(translationX: 0, y: dropY)
                        .scaledBy(x: 0.85, y: 0.85)
                    pagerView.currentScrollView.alpha = 0.0
                }
            } completion: { _ in
                self.isAnimatingTransition = false
                pagerView.isGestureOrTransitionActive = false
                self.parent.onDismiss()
            }
        }

        private func animateSpringBack(in pagerView: InteractivePhotoPagerView) {
            isAnimatingTransition = true
            pagerView.isGestureOrTransitionActive = true

            let animations = {
                pagerView.currentScrollView.transform = .identity
                pagerView.currentScrollView.alpha = 1.0
                pagerView.layoutRestingFrames(offsetX: 0)
                self.parent.onBackdropOpacityChange(1.0)
            }
            let completion: (Bool) -> Void = { _ in
                pagerView.prevScrollView.isHidden = false
                pagerView.nextScrollView.isHidden = false
                self.isAnimatingTransition = false
                pagerView.isGestureOrTransitionActive = false
            }

            if parent.reduceMotion {
                UIView.animate(withDuration: 0.15, animations: animations, completion: completion)
            } else {
                UIView.animate(
                    withDuration: 0.3,
                    delay: 0,
                    usingSpringWithDamping: 0.86,
                    initialSpringVelocity: 0,
                    options: [.beginFromCurrentState, .allowUserInteraction],
                    animations: animations,
                    completion: completion
                )
            }
        }
    }
}
#endif

// MARK: - macOS Trackpad Two-Finger Swipe

#if os(macOS)
private struct MacTrackpadSwipeMonitor: NSViewRepresentable {
    let isZoomed: Bool
    let currentIndex: Int
    let photoCount: Int
    let onStep: (Int) -> Void

    func makeCoordinator() -> Coordinator {
        Coordinator(parent: self)
    }

    func makeNSView(context: Context) -> MonitorHostView {
        let view = MonitorHostView()
        let coordinator = context.coordinator
        coordinator.hostView = view
        view.onDetach = { [weak coordinator] in
            coordinator?.stopMonitoring()
        }
        coordinator.startMonitoring()
        return view
    }

    func updateNSView(_ view: MonitorHostView, context: Context) {
        context.coordinator.parent = self
        if context.coordinator.monitor == nil {
            context.coordinator.startMonitoring()
        }
    }

    static func dismantleNSView(_ view: MonitorHostView, coordinator: Coordinator) {
        coordinator.stopMonitoring()
    }

    final class MonitorHostView: NSView {
        var onDetach: (() -> Void)?

        override func viewWillMove(toWindow newWindow: NSWindow?) {
            if newWindow == nil {
                onDetach?()
            }
            super.viewWillMove(toWindow: newWindow)
        }
    }

    @MainActor
    final class Coordinator {
        var parent: MacTrackpadSwipeMonitor
        weak var hostView: MonitorHostView?
        var monitor: Any?

        private var accumulatedX: CGFloat = 0
        private var accumulatedY: CGFloat = 0
        private var triggeredInGesture = false

        init(parent: MacTrackpadSwipeMonitor) {
            self.parent = parent
        }

        func startMonitoring() {
            guard monitor == nil else { return }
            monitor = NSEvent.addLocalMonitorForEvents(matching: [.scrollWheel, .swipe]) { [weak self] event in
                guard let self else { return event }
                return self.handle(event)
            }
        }

        func stopMonitoring() {
            if let monitor {
                NSEvent.removeMonitor(monitor)
                self.monitor = nil
            }
        }

        private func resetAccumulator() {
            accumulatedX = 0
            accumulatedY = 0
            triggeredInGesture = false
        }

        private func handle(_ event: NSEvent) -> NSEvent? {
            guard let hostView, let window = hostView.window, event.window === window else {
                return event
            }
            if parent.isZoomed {
                resetAccumulator()
                return event
            }

            if event.type == .swipe {
                let syntheticX: CGFloat = event.deltaX > 0 ? 80 : (event.deltaX < 0 ? -80 : 0)
                let outcome = PhotoViewerGestureDecider.decideMacTrackpadSwipe(
                    accumulatedDeltaX: syntheticX,
                    accumulatedDeltaY: 0,
                    zoomScale: 1.0,
                    currentIndex: parent.currentIndex,
                    photoCount: parent.photoCount
                )
                switch outcome {
                case .nextPhoto:
                    parent.onStep(1)
                    return nil
                case .previousPhoto:
                    parent.onStep(-1)
                    return nil
                default:
                    return event
                }
            }

            guard event.type == .scrollWheel, event.hasPreciseScrollingDeltas else {
                return event
            }
            if !event.momentumPhase.isEmpty {
                return event
            }

            switch event.phase {
            case .began, .mayBegin:
                resetAccumulator()
                return event

            case .changed:
                accumulatedX += event.scrollingDeltaX
                accumulatedY += event.scrollingDeltaY
                if !triggeredInGesture {
                    let outcome = PhotoViewerGestureDecider.decideMacTrackpadSwipe(
                        accumulatedDeltaX: accumulatedX,
                        accumulatedDeltaY: accumulatedY,
                        zoomScale: 1.0,
                        currentIndex: parent.currentIndex,
                        photoCount: parent.photoCount
                    )
                    switch outcome {
                    case .nextPhoto:
                        triggeredInGesture = true
                        parent.onStep(1)
                        return nil
                    case .previousPhoto:
                        triggeredInGesture = true
                        parent.onStep(-1)
                        return nil
                    default:
                        break
                    }
                }
                if abs(accumulatedX) > abs(accumulatedY) {
                    return nil
                }
                return event

            case .ended, .cancelled:
                if !triggeredInGesture {
                    let outcome = PhotoViewerGestureDecider.decideMacTrackpadSwipe(
                        accumulatedDeltaX: accumulatedX,
                        accumulatedDeltaY: accumulatedY,
                        zoomScale: 1.0,
                        currentIndex: parent.currentIndex,
                        photoCount: parent.photoCount
                    )
                    switch outcome {
                    case .nextPhoto:
                        parent.onStep(1)
                    case .previousPhoto:
                        parent.onStep(-1)
                    default:
                        break
                    }
                }
                resetAccumulator()
                return event

            default:
                return event
            }
        }
    }
}
#endif
#endif
