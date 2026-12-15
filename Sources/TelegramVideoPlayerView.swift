import AVFoundation
import SwiftUI
import UIKit

struct TelegramVideoPlayerView: View {
    var onClose: (() -> Void)? = nil
    @StateObject private var model = VideoPlayerModel()
    @State private var isSharePresented = false
    @State private var isSystemSharePresented = false
    @State private var pendingShareAction: SharePanelAction?
    @State private var sharedFrame: UIImage?
    @State private var isScrubbing = false
    @State private var isMorePresented = false
    @State private var activeMenu: PlayerMenu?
    @Environment(\.dismiss) private var dismiss
    @Environment(\.scenePhase) private var scenePhase
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Namespace private var moreGlassNamespace

    private enum PlayerMenu { case speed, share }
    private let headerHiddenOffset: CGFloat = -120
    private enum SharePanelAction {
        case system
        case save(UIImage?)
        case share(UIImage?, [String])
    }

    var body: some View {
        ZStack {
            Color.black.ignoresSafeArea()

            PlayerLayerView(player: model.player) { [weak model] surface in
                model?.surface = surface
            }
                .ignoresSafeArea()

            if !model.hasStarted, let url = Bundle.main.url(forResource: "DemoPreview", withExtension: "jpg"),
               let image = UIImage(contentsOfFile: url.path) {
                Image(uiImage: image)
                    .resizable()
                    .scaledToFit()
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                    .ignoresSafeArea()
                    .allowsHitTesting(false)
            }

            Color.clear
                .ignoresSafeArea()
                .contentShape(Rectangle())
                .onTapGesture {
                    model.toggleControls()
                }

            LinearGradient(
                    stops: [
                        .init(color: .black.opacity(0.38), location: 0),
                        .init(color: .clear, location: 0.23),
                        .init(color: .clear, location: 0.68),
                        .init(color: .black.opacity(0.62), location: 0.755),
                        .init(color: .black.opacity(0.64), location: 0.91),
                        .init(color: .black.opacity(0.68), location: 1)
                    ],
                    startPoint: .top, endPoint: .bottom
                )
                .ignoresSafeArea()
                .opacity(model.controlsVisible ? 1 : 0)
                .animation(.easeInOut(duration: 0.2), value: model.controlsVisible)
                .allowsHitTesting(false)

            VStack {
                header
                    .padding(.horizontal, 16)
                    .padding(.top, 2)
                    .opacity(model.controlsVisible ? 1 : 0)
                    .animation(.spring(response: 0.4, dampingFraction: 1), value: model.controlsVisible)
                    .allowsHitTesting(model.controlsVisible)
                    .accessibilityHidden(!model.controlsVisible)
                Spacer(minLength: 0)
            }
            .animation(.easeInOut(duration: 0.3), value: model.controlsVisible)

            VStack {
                Spacer(minLength: 0)
                if model.controlsVisible {
                    controls.transition(
                        .offset(y: 54).animation(.spring(response: 0.4, dampingFraction: 1))
                            .combined(with: .opacity.animation(.easeInOut(duration: 0.2)))
                    )
                }
            }
            .animation(.easeInOut(duration: 0.2), value: model.controlsVisible)

            ZStack {
                if model.controlsVisible {
                    playbackControls.transition(.modifier(
                        active: PlaybackControlsFade(opacity: 0, radius: 10),
                        identity: PlaybackControlsFade(opacity: 1, radius: 0)
                    ))
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .ignoresSafeArea()
            .animation(.easeInOut(duration: 0.2), value: model.controlsVisible)

        }
        .overlayPreferenceValue(ShareButtonBoundsKey.self) { anchor in
            if let anchor, activeMenu == .share {
                GeometryReader { geometry in
                    let button = geometry[anchor]
                    let width = min(220, max(120, geometry.size.width - button.minX - 12))
                    ZStack(alignment: .topLeading) {
                        Color.clear
                            .contentShape(Rectangle())
                            .onTapGesture { closeShareMenu() }
                            .accessibilityHidden(true)

                        shareMenu
                            .frame(width: width, height: 104)
                            .glassEffect(.regular.tint(.black.opacity(0.75)),
                                         in: RoundedRectangle(cornerRadius: 34, style: .continuous))
                            .overlay {
                                RoundedRectangle(cornerRadius: 34, style: .continuous)
                                    .strokeBorder(.white.opacity(0.16), lineWidth: 1)
                                    .allowsHitTesting(false)
                            }
                            .transition(reduceMotion ? .opacity : .scale(scale: 0.7, anchor: .bottomLeading).combined(with: .opacity))
                            .position(x: button.minX + width / 2, y: button.minY - 8 - 52)
                    }
                }
            }
        }
        .overlayPreferenceValue(MoreButtonBoundsKey.self) { anchor in
            if let anchor {
                GeometryReader { geometry in
                    let button = geometry[anchor]
                    let width = min(264, geometry.size.width - 32)
                    GlassEffectContainer {
                        ZStack(alignment: .topLeading) {
                            if isMorePresented {
                                Color.clear
                                    .contentShape(Rectangle())
                                    .onTapGesture { setMorePresented(false) }
                                    .accessibilityHidden(true)

                                moreContextMenu
                                    .frame(width: width)
                                    .glassEffect(.regular.tint(.black.opacity(0.65)).interactive(),
                                                 in: RoundedRectangle(cornerRadius: 32, style: .continuous))
                                    .glassEffectID("moreMenu", in: moreGlassNamespace)
                                    .glassEffectTransition(reduceMotion ? .materialize : .matchedGeometry)
                                    .position(x: geometry.size.width - 16 - width / 2,
                                              y: button.minY + 86)
                                    .transition(.identity)
                            } else {
                                Image(systemName: "ellipsis")
                                    .font(.system(size: 17, weight: .semibold))
                                    .foregroundStyle(.white)
                                    .frame(width: button.width, height: button.height)
                                    .glassEffect(.regular.tint(.black.opacity(0.35)).interactive(), in: Circle())
                                    .glassEffectID("moreMenu", in: moreGlassNamespace)
                                    .glassEffectTransition(reduceMotion ? .materialize : .matchedGeometry)
                                    .offset(y: model.controlsVisible ? 0 : headerHiddenOffset)
                                    .opacity(model.controlsVisible ? 1 : 0)
                                    .position(x: button.midX, y: button.midY)
                                    .animation(.spring(response: 0.4, dampingFraction: 1), value: model.controlsVisible)
                                    .accessibilityHidden(true)
                            }
                        }
                        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
                    }
                    .allowsHitTesting(isMorePresented && model.controlsVisible)
                }
            }
        }
        .sheet(isPresented: $isSharePresented, onDismiss: finishSharePanel) {
            TelegramVideoSharePanel(
                media: sharedFrame == nil ? .video : .frame,
                onClose: { setSharePanel(false) },
                onSystemShare: {
                    pendingShareAction = .system
                    setSharePanel(false)
                },
                onSave: {
                    pendingShareAction = .save(sharedFrame)
                    setSharePanel(false)
                },
                onShare: { chats in
                    pendingShareAction = .share(sharedFrame, chats)
                    setSharePanel(false)
                }
            )
            .preferredColorScheme(.dark)
        }
        .overlay(alignment: .bottom) {
            if let toast = model.toast {
                PlayerToastView(toast: toast)
                    .id(toast.id)
                    .padding(.horizontal, 12)
                    .transition(.opacity)
                    .allowsHitTesting(false)
            }
        }
        .animation(.easeInOut(duration: 0.22), value: model.toast?.id)
        .background(.black)
        .preferredColorScheme(.dark)
        .statusBarHidden(false)
        .task { TelegramVideoSharePanel.preloadPortraits() }
        .disabled(model.isSaving)
        .onChange(of: isSharePresented) { _, presented in
            model.setControlsHold(.sharing, active: presented || isSystemSharePresented)
        }
        .onChange(of: isSystemSharePresented) { _, presented in
            model.setControlsHold(.sharing, active: presented || isSharePresented)
        }
        .onChange(of: activeMenu) { _, menu in
            model.setControlsHold(.menu, active: menu != nil || isMorePresented)
        }
        .onChange(of: isMorePresented) { _, presented in
            model.setControlsHold(.menu, active: presented || activeMenu != nil)
        }
        .onChange(of: scenePhase) { _, phase in
            model.setControlsHold(.inactive, active: phase != .active)
        }
        .sheet(isPresented: $isSystemSharePresented, onDismiss: { sharedFrame = nil }) {
            ActivitySheet(items: systemShareItems, onCompletion: handleSystemShareCompletion)
                .presentationDetents([.medium, .large])
        }
        .alert("Couldn't complete action", isPresented: $model.isShowingError) {
            Button("OK", role: .cancel) { }
        } message: {
            Text(model.errorMessage)
        }
        .onDisappear {
            model.pause()
        }
    }

    private var systemShareItems: [Any] {
        if let sharedFrame { return [sharedFrame] }
        return [model.videoURL]
    }

    private func handleSystemShareCompletion(_ activity: UIActivity.ActivityType?, completed: Bool) {
        guard completed, sharedFrame != nil else { return }
        let savedToPhotos = activity == UIActivity.ActivityType.saveToCameraRoll
        Task { @MainActor in
            try? await Task.sleep(for: .milliseconds(350))
            model.confirmSharedFrame(savedToPhotos: savedToPhotos)
        }
    }

    private var controls: some View {
        VStack(spacing: 0) {
            timeline
                .padding(.horizontal, 26)

            bottomBar
                .padding(.horizontal, 26)
                .padding(.top, 11)
                .padding(.bottom, -6)
        }
        .background { controlTouchSurface }
    }

    private var header: some View {
        ZStack {
        HStack(spacing: 0) {
            roundButton("chevron.left", size: 44) {
                if let onClose { onClose() } else { dismiss() }
            }

            Spacer(minLength: 12)

            VStack(spacing: 1) {
                Text("Дудь")
                    .font(.system(size: 17, weight: .semibold))
                    .foregroundStyle(.white)
                Text("11/30/26")
                    .font(.system(size: 12, weight: .regular))
                    .foregroundStyle(.white.opacity(0.68))
            }
            .frame(width: 178, height: 44)
            .darkPlayerGlass(in: Capsule())

            Spacer(minLength: 12)

            Button {
                setMorePresented(!isMorePresented)
            } label: {
                Color.clear
                .frame(width: 44, height: 44)
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityLabel("More")
            .accessibilityIdentifier("playerMore")
        }
        .offset(y: model.controlsVisible ? 0 : headerHiddenOffset)
        }
        .overlay(alignment: .trailing) {
            Color.clear
                .frame(width: 44, height: 44)
                .anchorPreference(key: MoreButtonBoundsKey.self, value: .bounds) { $0 }
                .allowsHitTesting(false)
        }
    }

    private var moreContextMenu: some View {
        VStack(alignment: .leading, spacing: 0) {
            moreContextRow("Save to Photos", icon: .save, height: 48) {
                model.saveVideoToPhotos()
            }
            moreContextRow("Save Frame to Photos", icon: .frame) {
                model.saveCurrentFrame()
            }
            moreMenuDivider
            moreContextRow("Show in Chat", icon: .chat) {
                model.pause()
                if let onClose { onClose() } else { dismiss() }
            }
        }
        .frame(height: 172)
    }

    private var moreMenuDivider: some View {
        Rectangle()
            .fill(.white.opacity(0.17))
            .frame(height: 1)
            .padding(.horizontal, 18)
    }

    private func moreContextRow(_ title: String, icon: MoreMenuIcon.Kind, height: CGFloat = 61.5, action: @escaping () -> Void) -> some View {
        Button {
            setMorePresented(false)
            action()
        } label: {
            HStack(spacing: 14) {
                Group {
                    if icon == .frame {
                        SaveFrameIcon()
                    } else {
                        MoreMenuIcon(kind: icon)
                    }
                }
                .frame(width: 22, height: 22)
                .offset(x: 1)
                Text(title)
                    .font(.system(size: 17))
                    .lineLimit(1)
                    .minimumScaleFactor(0.8)
                Spacer(minLength: 0)
            }
            .foregroundStyle(.white)
            .padding(.horizontal, 24)
            .frame(height: height)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }

    private func setMorePresented(_ presented: Bool) {
        model.revealControls()
        withAnimation(reduceMotion ? .easeInOut(duration: 0.15) : .spring(response: 0.38, dampingFraction: 0.82)) {
            isMorePresented = presented
        }
    }

    private var controlTouchSurface: some View {
        Color.clear
            .contentShape(Rectangle())
            .onTapGesture { model.revealControls() }
            .accessibilityHidden(true)
    }

    private var playbackControls: some View {
        HStack(spacing: 30) {
            skipButton(forward: false)
            centralPlayButton
            skipButton(forward: true)
        }
        .background { controlTouchSurface }
    }

    private func skipButton(forward: Bool) -> some View {
        Button {
            model.revealControls()
            model.skip(seconds: forward ? 15 : -15)
        } label: {
            ZStack {
                Circle()
                    .fill(Color(red: 0.55, green: 0.59, blue: 0.65).opacity(0.42))
                    .glassEffect(.clear.interactive(), in: Circle())
                    .overlay(Circle().fill(.black.opacity(0.18)))
                    .overlay(Circle().stroke(.white.opacity(0.85), lineWidth: 1))
                Image(systemName: forward ? "goforward.15" : "gobackward.15")
                    .font(.system(size: 28, weight: .medium))
                    .foregroundStyle(.white)
                    .modifier(PlaybackIconBlur())
            }
            .frame(width: 64, height: 64)
        }
        .buttonStyle(.plain)
        .accessibilityLabel(forward ? "Forward 15 seconds" : "Back 15 seconds")
    }

    private var centralPlayButton: some View {
        Button {
            model.revealControls()
            model.togglePlayback()
        } label: {
            ZStack {
                Circle()
                    .fill(.clear)
                    .frame(width: 92, height: 92)
                    .glassEffect(.clear.interactive(), in: Circle())
                    .overlay {
                        Circle().fill(Color(red: 0.55, green: 0.59, blue: 0.65).opacity(0.42))
                    }
                    .overlay(Circle().fill(.black.opacity(0.18)))
                    .overlay(Circle().stroke(.white.opacity(0.85), lineWidth: 1))

                Group {
                    if model.isPlaying {
                        Image(systemName: "pause.fill")
                            .font(.system(size: 42, weight: .medium))
                            .foregroundStyle(.white)
                    } else {
                        PlayTriangle()
                            .frame(width: 38, height: 42)
                            .foregroundStyle(.white)
                            .offset(x: 4)
                    }
                }
                .modifier(PlaybackIconBlur())
            }
        }
        .buttonStyle(.plain)
        .accessibilityLabel(model.isPlaying ? "Pause" : "Play")
    }

    private var timeline: some View {
        HStack(spacing: 14) {
            Text(timeString(model.currentTime))
                .font(.system(size: 16))
                .monospacedDigit()
                .foregroundStyle(.white)
                .frame(minWidth: 29, alignment: .leading)

            GeometryReader { geometry in
                let width = max(0, geometry.size.width)
                let fraction = model.duration > 0 ? min(max(model.currentTime / model.duration, 0), 1) : 0
                let bufferedFraction = model.duration > 0 ? min(max(model.bufferedTime / model.duration, fraction), 1) : 0
                ZStack(alignment: .leading) {
                    Capsule().fill(Color(white: 0.52))
                        .frame(height: 8)
                    Capsule().fill(Color(white: 0.76))
                        .frame(width: width * bufferedFraction, height: 8)
                    Capsule().fill(.white)
                        .frame(width: width * fraction, height: 8)
                }
                .frame(maxHeight: .infinity)
                .contentShape(Rectangle())
                .gesture(DragGesture(minimumDistance: 0)
                    .onChanged { value in
                        if !isScrubbing {
                            isScrubbing = true
                            model.setSeeking(true)
                        }
                        let position = min(max(value.location.x / max(width, 1), 0), 1)
                        model.updateScrubValue(position * model.duration)
                    }
                    .onEnded { _ in
                        isScrubbing = false
                        model.setSeeking(false)
                    })
            }
            .frame(height: 32)
            .accessibilityLabel("Video position")

            Text(timeString(model.duration))
                .font(.system(size: 16))
                .monospacedDigit()
                .foregroundStyle(.white)
                .frame(minWidth: 29, alignment: .trailing)
        }
        .padding(.horizontal, 16)
        .frame(height: 44)
        .darkPlayerGlass(in: Capsule())
    }

    private var bottomBar: some View {
        HStack {
            shareButton
                .anchorPreference(key: ShareButtonBoundsKey.self, value: .bounds) { $0 }

            Spacer()

            HStack(spacing: 0) {
                Button {
                    model.revealControls()
                    model.startPictureInPicture()
                } label: {
                    PictureInPictureIcon()
                        .stroke(.white, style: StrokeStyle(lineWidth: 1.4, lineCap: .round, lineJoin: .round))
                        .frame(width: 24, height: 24)
                        .frame(width: 40, height: 40)
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityLabel("Picture in Picture")

                Button {
                    model.revealControls()
                    activeMenu = .speed
                } label: {
                    Image(systemName: "gearshape")
                        .font(.system(size: 21, weight: .regular))
                        .foregroundStyle(.white)
                        .frame(width: 40, height: 40)
                }
                .buttonStyle(.plain)
                .accessibilityLabel("Playback speed")
                .popover(isPresented: menuBinding(.speed)) {
                    menuContent { playbackRateMenu }
                }
            }
            .padding(.horizontal, 4)
            .frame(height: 44)
            .darkPlayerGlass(in: Capsule())
        }
    }

    private var shareButton: some View {
        Button {
            if activeMenu == .share {
                closeShareMenu()
            } else {
                withAnimation(shareMenuOpeningAnimation) {
                    activeMenu = .share
                }
            }
        } label: {
            ShareArrowIcon()
                .stroke(.white, style: StrokeStyle(lineWidth: 1.7, lineCap: .round, lineJoin: .round))
                .frame(width: 25, height: 25)
                .frame(width: 44, height: 44)
                .contentShape(Rectangle())
                .glassEffect(.regular.tint(.black.opacity(0.35)).interactive(), in: Circle())
                .overlay {
                    Circle().strokeBorder(.white.opacity(0.16), lineWidth: 1)
                        .allowsHitTesting(false)
                }
        }
        .buttonStyle(.plain)
        .accessibilityLabel("Share")
    }

    private var shareMenu: some View {
        VStack(alignment: .leading, spacing: 0) {
            shareMenuRow("This Frame") {
                Task { @MainActor in
                    if let image = await model.frameForSharing() {
                        sharedFrame = image
                        setSharePanel(true)
                    }
                }
            }
            shareMenuRow("This Video") {
                model.pause()
                sharedFrame = nil
                setSharePanel(true)
            }
        }
        .padding(.horizontal, 27)
        .padding(.vertical, 10)
    }

    private func shareMenuRow(_ title: String, action: @escaping () -> Void) -> some View {
        Button {
            closeShareMenu()
            action()
        } label: {
            HStack(spacing: 13) {
                ShareArrowIcon()
                    .stroke(.white, style: StrokeStyle(lineWidth: 1.8, lineCap: .round, lineJoin: .round))
                    .frame(width: 20, height: 20)
                    .frame(width: 20)
                Text(title)
                    .font(.system(size: 17))
                Spacer(minLength: 0)
            }
            .foregroundStyle(.white)
            .frame(height: 42)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }

    private func closeShareMenu() {
        withAnimation(shareMenuAnimation) {
            activeMenu = nil
        }
    }

    private var shareMenuAnimation: Animation {
        reduceMotion ? .easeInOut(duration: 0.15) : .spring(response: 0.38, dampingFraction: 0.86)
    }

    private var shareMenuOpeningAnimation: Animation {
        reduceMotion ? .easeInOut(duration: 0.1) : .spring(response: 0.24, dampingFraction: 0.9)
    }

    private func setSharePanel(_ presented: Bool) {
        isSharePresented = presented
    }

    private func finishSharePanel() {
        let action = pendingShareAction
        pendingShareAction = nil
        if case .system = action {
            isSystemSharePresented = true
            return
        }
        sharedFrame = nil
        switch action {
        case .save(let frame):
            if let frame { model.saveSharedFrameToPhotos(frame) }
            else { model.saveVideoToPhotos() }
        case .share(let frame, let chats):
            if let frame { model.shareFrameToDemoChats(frame, chats: chats) }
            else { model.shareVideoToDemoChats(chats) }
        case .system, nil:
            break
        }
    }

    @ViewBuilder
    private var playbackRateMenu: some View {
        ForEach([0.5, 1.0, 1.25, 1.5, 2.0], id: \.self) { rate in
            menuButton("\(rate.formatted())×", icon: Float(rate) == model.playbackRate ? "checkmark" : "speedometer") {
                model.setPlaybackRate(Float(rate))
            }
        }
    }

    private func menuBinding(_ menu: PlayerMenu) -> Binding<Bool> {
        Binding(
            get: { activeMenu == menu },
            set: { presented in
                if presented { activeMenu = menu }
                else if activeMenu == menu { activeMenu = nil }
            }
        )
    }

    private func menuContent<Content: View>(@ViewBuilder content: () -> Content) -> some View {
        VStack(alignment: .leading, spacing: 2, content: content)
            .padding(10)
            .frame(width: 210)
            .presentationCompactAdaptation(.popover)
    }

    private func menuButton(_ title: String, icon: String, action: @escaping () -> Void) -> some View {
        Button {
            model.revealControls()
            activeMenu = nil
            action()
        } label: {
            Label {
                Text(title)
            } icon: {
                if icon == "photo.badge.plus" {
                    SaveFrameIcon()
                        .frame(width: 22, height: 22)
                } else {
                    Image(systemName: icon)
                }
            }
                .font(.system(size: 16))
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(.horizontal, 10)
                .padding(.vertical, 9)
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }

    private func roundButton(_ symbol: String, size: CGFloat, action: @escaping () -> Void) -> some View {
        Button {
            model.revealControls()
            action()
        } label: {
            Image(systemName: symbol)
                .font(.system(size: 20, weight: .medium))
                .foregroundStyle(.white)
                .frame(width: size, height: size)
                .darkPlayerGlass(in: Circle())
        }
        .buttonStyle(.plain)
    }

    private func timeString(_ time: Double) -> String {
        guard time.isFinite else { return "0:00" }
        let total = max(0, Int(time.rounded(.down)))
        return "\(total / 60):\(String(format: "%02d", total % 60))"
    }
}

private struct MoreMenuIcon: View {
    enum Kind { case save, frame, chat }
    let kind: Kind

    var body: some View {
        GeometryReader { geometry in
            Path { path in
                if kind == .save {
                    path.addEllipse(in: CGRect(x: 3.2, y: 3.2, width: 17.6, height: 17.6))
                    path.move(to: CGPoint(x: 12, y: 7.5))
                    path.addLine(to: CGPoint(x: 12, y: 16))
                    path.move(to: CGPoint(x: 8.5, y: 12.5))
                    path.addLine(to: CGPoint(x: 12, y: 16))
                    path.addLine(to: CGPoint(x: 15.5, y: 12.5))
                } else {
                    path.move(to: CGPoint(x: 3, y: 8))
                    path.addQuadCurve(to: CGPoint(x: 7, y: 3), control: CGPoint(x: 3, y: 3))
                    path.addLine(to: CGPoint(x: 19, y: 3))
                    path.addQuadCurve(to: CGPoint(x: 22, y: 6), control: CGPoint(x: 22, y: 3))
                    path.addLine(to: CGPoint(x: 22, y: 15))
                    path.addQuadCurve(to: CGPoint(x: 19, y: 18), control: CGPoint(x: 22, y: 18))
                    path.addLine(to: CGPoint(x: 12, y: 18))
                    path.addLine(to: CGPoint(x: 8, y: 22))
                    path.addLine(to: CGPoint(x: 8, y: 18))
                    path.addQuadCurve(to: CGPoint(x: 3, y: 14), control: CGPoint(x: 3, y: 18))
                    path.move(to: CGPoint(x: 1, y: 11))
                    path.addLine(to: CGPoint(x: 15, y: 11))
                    path.move(to: CGPoint(x: 11, y: 7))
                    path.addLine(to: CGPoint(x: 15, y: 11))
                    path.addLine(to: CGPoint(x: 11, y: 15))
                }
            }
            .applying(CGAffineTransform(scaleX: geometry.size.width / 24, y: geometry.size.height / 24))
            .stroke(style: StrokeStyle(lineWidth: 1.55, lineCap: .round, lineJoin: .round))
        }
        .foregroundStyle(.white)
        .accessibilityHidden(true)
    }
}

private struct PlaybackIconBlurKey: EnvironmentKey {
    static let defaultValue: CGFloat = 0
}

private extension EnvironmentValues {
    var playbackIconBlur: CGFloat {
        get { self[PlaybackIconBlurKey.self] }
        set { self[PlaybackIconBlurKey.self] = newValue }
    }
}

private struct PlaybackIconBlur: ViewModifier {
    @Environment(\.playbackIconBlur) private var radius

    func body(content: Content) -> some View {
        content.blur(radius: radius)
    }
}

private nonisolated struct PlaybackControlsFade: ViewModifier, Animatable {
    var opacity: Double
    var radius: CGFloat

    var animatableData: AnimatablePair<Double, CGFloat> {
        get { AnimatablePair(opacity, radius) }
        set { (opacity, radius) = (newValue.first, newValue.second) }
    }

    func body(content: Content) -> some View {
        content.environment(\.playbackIconBlur, radius).opacity(opacity)
    }
}

private struct PlayerToastView: View {
    let toast: PlayerToast

    var body: some View {
        HStack(spacing: 12) {
            if toast.kind == .photo {
                PhotoSavedIcon()
            } else {
                Image(systemName: "checkmark.circle.fill")
                    .font(.system(size: 23))
                    .frame(width: 26, height: 28)
            }
            Text(toast.message)
                .font(.system(size: 14))
                .multilineTextAlignment(.leading)
            Spacer(minLength: 0)
        }
        .foregroundStyle(.white)
        .padding(.horizontal, 14)
        .frame(minHeight: 50)
        .background {
            Capsule()
                .fill(.ultraThinMaterial)
                .overlay { Capsule().fill(Color(white: 0.11).opacity(0.94)) }
        }
        .accessibilityElement(children: .combine)
        .accessibilityAddTraits(.updatesFrequently)
    }
}

private struct PhotoSavedIcon: View {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var arrowDown = false
    @State private var showRays = false

    var body: some View {
        ZStack {
            Canvas { context, _ in
                var tray = Path()
                tray.move(to: CGPoint(x: 5, y: 12))
                tray.addQuadCurve(to: CGPoint(x: 9, y: 10.5), control: CGPoint(x: 6, y: 10.5))
                tray.addLine(to: CGPoint(x: 17, y: 10.5))
                tray.addQuadCurve(to: CGPoint(x: 21, y: 12), control: CGPoint(x: 20, y: 10.5))
                tray.addLine(to: CGPoint(x: 25, y: 17))
                tray.addLine(to: CGPoint(x: 25, y: 22))
                tray.addQuadCurve(to: CGPoint(x: 22, y: 25), control: CGPoint(x: 25, y: 25))
                tray.addLine(to: CGPoint(x: 4, y: 25))
                tray.addQuadCurve(to: CGPoint(x: 1, y: 22), control: CGPoint(x: 1, y: 25))
                tray.addLine(to: CGPoint(x: 1, y: 17))
                tray.closeSubpath()
                // Cut out the landscape and the rim of the photo tray.
                tray.move(to: CGPoint(x: 5, y: 21.5))
                tray.addLine(to: CGPoint(x: 9, y: 16.5))
                tray.addLine(to: CGPoint(x: 12, y: 19.5))
                tray.addLine(to: CGPoint(x: 16, y: 15.5))
                tray.addLine(to: CGPoint(x: 21, y: 21.5))
                tray.closeSubpath()
                tray.move(to: CGPoint(x: 5, y: 15))
                tray.addLine(to: CGPoint(x: 8, y: 12.5))
                tray.addLine(to: CGPoint(x: 18, y: 12.5))
                tray.addLine(to: CGPoint(x: 21, y: 15))
                tray.closeSubpath()
                context.fill(tray, with: .color(.white), style: FillStyle(eoFill: true))
            }
            ArrowShape()
                .fill(.white)
                .offset(y: arrowDown ? 7 : 0)
                .opacity(arrowDown ? 0 : 1)
            Canvas { context, _ in
                var rays = Path()
                rays.move(to: CGPoint(x: 13, y: 3))
                rays.addLine(to: CGPoint(x: 13, y: 6))
                rays.move(to: CGPoint(x: 5, y: 5))
                rays.addLine(to: CGPoint(x: 7, y: 8))
                rays.move(to: CGPoint(x: 21, y: 5))
                rays.addLine(to: CGPoint(x: 19, y: 8))
                context.stroke(rays, with: .color(.white), style: StrokeStyle(lineWidth: 1.8, lineCap: .round))
            }
            .opacity(showRays ? 1 : 0)
        }
        .frame(width: 26, height: 28)
        .accessibilityHidden(true)
        .task {
            guard !reduceMotion else { return }
            do {
                try await Task.sleep(for: .milliseconds(100))
                for _ in 0..<2 {
                    withAnimation(.easeIn(duration: 0.22)) { arrowDown = true }
                    try await Task.sleep(for: .milliseconds(200))
                    withAnimation(.easeOut(duration: 0.12)) { showRays = true }
                    try await Task.sleep(for: .milliseconds(160))
                    withAnimation(.easeOut(duration: 0.12)) { showRays = false }
                    arrowDown = false
                    try await Task.sleep(for: .milliseconds(240))
                }
            } catch { }
        }
    }
}

private struct ArrowShape: Shape {
    func path(in rect: CGRect) -> Path {
        var path = Path()
        path.move(to: CGPoint(x: 11, y: 1))
        path.addLine(to: CGPoint(x: 15, y: 1))
        path.addLine(to: CGPoint(x: 15, y: 5))
        path.addLine(to: CGPoint(x: 18, y: 5))
        path.addLine(to: CGPoint(x: 13, y: 10))
        path.addLine(to: CGPoint(x: 8, y: 5))
        path.addLine(to: CGPoint(x: 11, y: 5))
        path.closeSubpath()
        return path
    }
}


private extension View {
    func darkPlayerGlass<S: Shape>(in shape: S) -> some View {
        background {
            shape.fill(.black.opacity(0.48))
                .glassEffect(.regular.tint(.black.opacity(0.2)), in: shape)
        }
    }
}

private struct PlayTriangle: Shape {
    func path(in rect: CGRect) -> Path {
        let w = rect.width
        let h = rect.height
        var path = Path()
        path.move(to: CGPoint(x: 0, y: h * 0.09))
        path.addQuadCurve(to: CGPoint(x: w * 0.14, y: h * 0.02), control: .zero)
        path.addLine(to: CGPoint(x: w * 0.94, y: h * 0.42))
        path.addQuadCurve(to: CGPoint(x: w * 0.94, y: h * 0.58),
                          control: CGPoint(x: w * 1.06, y: h * 0.5))
        path.addLine(to: CGPoint(x: w * 0.14, y: h * 0.98))
        path.addQuadCurve(to: CGPoint(x: 0, y: h * 0.91), control: CGPoint(x: 0, y: h))
        path.closeSubpath()
        return path
    }
}

private struct SaveFrameIcon: View {
    var body: some View {
        Canvas { context, size in
            let scale = CGAffineTransform(scaleX: size.width / 24, y: size.height / 24)
            var outline = Path()
            outline.move(to: CGPoint(x: 13, y: 19))
            outline.addLine(to: CGPoint(x: 4, y: 19))
            outline.addQuadCurve(to: CGPoint(x: 2, y: 17), control: CGPoint(x: 2, y: 19))
            outline.addLine(to: CGPoint(x: 2, y: 5))
            outline.addQuadCurve(to: CGPoint(x: 4, y: 3), control: CGPoint(x: 2, y: 3))
            outline.addLine(to: CGPoint(x: 19, y: 3))
            outline.addQuadCurve(to: CGPoint(x: 21, y: 5), control: CGPoint(x: 21, y: 3))
            outline.addLine(to: CGPoint(x: 21, y: 11))
            outline.addEllipse(in: CGRect(x: 14, y: 13, width: 9, height: 9))
            outline.move(to: CGPoint(x: 16.3, y: 17.5))
            outline.addLine(to: CGPoint(x: 20.7, y: 17.5))
            outline.move(to: CGPoint(x: 18.5, y: 15.3))
            outline.addLine(to: CGPoint(x: 18.5, y: 19.7))
            context.stroke(outline.applying(scale), with: .foreground,
                           style: StrokeStyle(lineWidth: size.width * 0.075, lineCap: .round, lineJoin: .round))

            var landscape = Path(ellipseIn: CGRect(x: 6, y: 6, width: 3.5, height: 3.5))
            landscape.move(to: CGPoint(x: 4.5, y: 16.5))
            landscape.addLine(to: CGPoint(x: 9, y: 11.5))
            landscape.addLine(to: CGPoint(x: 11.8, y: 14))
            landscape.addLine(to: CGPoint(x: 15.5, y: 9.5))
            landscape.addLine(to: CGPoint(x: 19, y: 13))
            landscape.addQuadCurve(to: CGPoint(x: 12.5, y: 16.5), control: CGPoint(x: 13, y: 12))
            landscape.closeSubpath()
            context.fill(landscape.applying(scale), with: .foreground)
        }
        .accessibilityHidden(true)
    }
}

private struct ShareArrowIcon: Shape {
    func path(in rect: CGRect) -> Path {
        var path = Path()
        path.move(to: CGPoint(x: 2, y: 21))
        path.addQuadCurve(to: CGPoint(x: 13, y: 8), control: CGPoint(x: 3, y: 9))
        path.addLine(to: CGPoint(x: 13, y: 3))
        path.addQuadCurve(to: CGPoint(x: 15, y: 2.5), control: CGPoint(x: 13, y: 1.5))
        path.addLine(to: CGPoint(x: 22, y: 10))
        path.addQuadCurve(to: CGPoint(x: 22, y: 12), control: CGPoint(x: 23.5, y: 11))
        path.addLine(to: CGPoint(x: 15, y: 19))
        path.addQuadCurve(to: CGPoint(x: 13, y: 18), control: CGPoint(x: 13, y: 20))
        path.addLine(to: CGPoint(x: 13, y: 14.5))
        path.addQuadCurve(to: CGPoint(x: 2, y: 21), control: CGPoint(x: 6, y: 14.5))
        path.closeSubpath()
        return path.applying(CGAffineTransform(scaleX: rect.width / 24, y: rect.height / 24))
    }
}

private struct PictureInPictureIcon: Shape {
    func path(in rect: CGRect) -> Path {
        var path = Path()
        path.move(to: CGPoint(x: 10, y: 17))
        path.addLine(to: CGPoint(x: 4, y: 17))
        path.addQuadCurve(to: CGPoint(x: 2, y: 15), control: CGPoint(x: 2, y: 17))
        path.addLine(to: CGPoint(x: 2, y: 5))
        path.addQuadCurve(to: CGPoint(x: 4, y: 3), control: CGPoint(x: 2, y: 3))
        path.addLine(to: CGPoint(x: 18, y: 3))
        path.addQuadCurve(to: CGPoint(x: 20, y: 5), control: CGPoint(x: 20, y: 3))
        path.addLine(to: CGPoint(x: 20, y: 10))
        path.move(to: CGPoint(x: 5, y: 6))
        path.addLine(to: CGPoint(x: 10, y: 11))
        path.move(to: CGPoint(x: 6, y: 11))
        path.addLine(to: CGPoint(x: 10, y: 11))
        path.addLine(to: CGPoint(x: 10, y: 7))
        path.addRoundedRect(in: CGRect(x: 12, y: 13, width: 11, height: 8), cornerSize: CGSize(width: 1.5, height: 1.5))
        return path.applying(CGAffineTransform(scaleX: rect.width / 24, y: rect.height / 24))
    }
}

private struct ShareButtonBoundsKey: PreferenceKey {
    static let defaultValue: Anchor<CGRect>? = nil

    static func reduce(value: inout Anchor<CGRect>?, nextValue: () -> Anchor<CGRect>?) {
        if let next = nextValue() { value = next }
    }
}

private struct MoreButtonBoundsKey: PreferenceKey {
    static let defaultValue: Anchor<CGRect>? = nil

    static func reduce(value: inout Anchor<CGRect>?, nextValue: () -> Anchor<CGRect>?) {
        if let next = nextValue() { value = next }
    }
}

private struct ActivitySheet: UIViewControllerRepresentable {
    let items: [Any]
    var onCompletion: (UIActivity.ActivityType?, Bool) -> Void

    func makeUIViewController(context: Context) -> UIActivityViewController {
        let controller = UIActivityViewController(activityItems: items, applicationActivities: nil)
        let completion = onCompletion
        controller.completionWithItemsHandler = { activity, completed, _, _ in
            Task { @MainActor in completion(activity, completed) }
        }
        return controller
    }

    func updateUIViewController(_ controller: UIActivityViewController, context: Context) { }
}
