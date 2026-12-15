import SwiftUI
import UIKit

private struct ShareChat: Identifiable, Sendable {
    let id: String
    let name: String
    var portrait: String? = nil
    var symbol: String? = nil
    var colors: [Color] = [.blue, .cyan]
}

private let shareChats: [ShareChat] = [
    .init(id: "saved", name: "Saved Messages", symbol: "bookmark.fill", colors: [.init(red: 0.32, green: 0.77, blue: 1), .init(red: 0.13, green: 0.57, blue: 0.95)]),
    .init(id: "studio", name: "Studio Notes", symbol: "scribble.variable", colors: [.purple, .indigo]),
    .init(id: "news", name: "Daily Signal", symbol: "paperplane.fill", colors: [.cyan, .blue]),
    .init(id: "outdoors", name: "Outdoor Club", symbol: "mountain.2.fill", colors: [.mint, .green]),
    .init(id: "maya", name: "Maya", portrait: "women-44"),
    .init(id: "tech", name: "Tech Room", symbol: "T", colors: [.cyan, .teal]),
    .init(id: "design", name: "Design Lab", symbol: "square.stack.3d.up.fill", colors: [.orange, .brown]),
    .init(id: "art", name: "Art Space", symbol: "paintpalette.fill", colors: [.mint, .blue]),
    .init(id: "alex", name: "Alex", portrait: "men-32"),
    .init(id: "coffee", name: "Coffee Chat", symbol: "cup.and.saucer.fill", colors: [.brown, .orange]),
    .init(id: "nina", name: "Nina", portrait: "women-68"),
    .init(id: "music", name: "Sound Club", symbol: "waveform", colors: [.pink, .indigo]),
    .init(id: "science", name: "Science Notes", symbol: "atom", colors: [.gray, .black]),
    .init(id: "ml", name: "ML Circle", symbol: "network", colors: [.indigo, .black]),
    .init(id: "travel", name: "Travel Desk", symbol: "globe.europe.africa.fill", colors: [.blue, .cyan]),
    .init(id: "leo", name: "Leo", portrait: "men-46"),
    .init(id: "ella", name: "Ella", portrait: "women-65"),
    .init(id: "sam", name: "Sam", portrait: "men-75"),
    .init(id: "lena", name: "Lena", portrait: "women-47"),
    .init(id: "max", name: "Max", portrait: "men-52")
]

@MainActor
private enum SharePortraitStore {
    static let images: [String: UIImage] = {
        var images: [String: UIImage] = [:]
        for name in shareChats.compactMap(\.portrait) {
            guard let url = Bundle.main.url(forResource: name, withExtension: "jpg", subdirectory: "ChatPortraits"),
                  let image = UIImage(contentsOfFile: url.path) else { continue }
            images[name] = image.preparingForDisplay() ?? image
        }
        return images
    }()
}

struct TelegramVideoSharePanel: View {
    enum Media { case frame, video }

    var media: Media = .video
    var onClose: () -> Void
    var onSystemShare: () -> Void
    var onSave: () -> Void
    var onShare: ([String]) -> Void

    @State private var query = ""
    @State private var selected: Set<String> = []
    @State private var showContacts = false
    @State private var detent: PresentationDetent = .fraction(0.6)
    @FocusState private var searchFocused: Bool
    private let panelColor = Color(red: 0.12, green: 0.125, blue: 0.125)

    @MainActor static func preloadPortraits() {
        _ = SharePortraitStore.images
    }

    private var filteredChats: [ShareChat] {
        guard !query.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else { return shareChats }
        return shareChats.filter { $0.name.localizedCaseInsensitiveContains(query) }
    }

    var body: some View {
        panel
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
        .presentationDetents([.fraction(0.6), .large], selection: $detent)
        .presentationDragIndicator(.hidden)
        .presentationCornerRadius(40)
        .presentationBackground(panelColor)
        .onChange(of: searchFocused) { _, focused in
            withAnimation { detent = focused ? .large : .fraction(0.6) }
        }
        .preferredColorScheme(.dark)
        .sheet(isPresented: $showContacts) {
            NavigationStack {
                List(shareChats) { chat in
                    Button {
                        toggle(chat)
                    } label: {
                        HStack {
                            ChatShareAvatar(chat: chat, size: 36)
                            Text(chat.name)
                            Spacer()
                            if selected.contains(chat.id) { Image(systemName: "checkmark") }
                        }
                    }
                }
                .navigationTitle("Select chats")
                .navigationBarTitleDisplayMode(.inline)
                .toolbar {
                    ToolbarItem(placement: .confirmationAction) {
                        Button("Done") { showContacts = false }
                    }
                }
            }
            .presentationDetents([.medium, .large])
        }
    }

    private var panel: some View {
        VStack(spacing: 0) {
            ZStack {
                VStack(spacing: 1) {
                    Text("Share with")
                        .font(.system(size: 17, weight: .semibold))
                        .foregroundStyle(.white)
                    Text("Select chats")
                        .font(.system(size: 12))
                        .foregroundStyle(Color(white: 0.62))
                }
                HStack {
                    circleButton("xmark", label: "Close", action: onClose)
                    Spacer()
                    circleButton("square.and.arrow.up", label: "Share using iOS", action: onSystemShare)
                }
            }
            .padding(.horizontal, 16)
            .padding(.top, 16)

            HStack(spacing: 10) {
                HStack(spacing: 10) {
                    Image(systemName: "magnifyingglass")
                        .font(.system(size: 19, weight: .regular))
                        .foregroundStyle(Color(white: 0.72))
                    TextField("Search", text: $query)
                        .font(.system(size: 17))
                        .focused($searchFocused)
                        .submitLabel(.search)
                    if !query.isEmpty {
                        Button { query = "" } label: {
                            Image(systemName: "xmark.circle.fill").foregroundStyle(.secondary)
                        }
                    }
                }
                .padding(.horizontal, 14)
                .frame(height: 44)
                .background(.white.opacity(0.025), in: Capsule())
                .overlay(Capsule().strokeBorder(.white.opacity(0.17), lineWidth: 1))

                circleButton(label: "Select chats", action: {
                    searchFocused = false
                    showContacts = true
                }) {
                    ShareChatsIcon()
                        .stroke(.white, style: StrokeStyle(lineWidth: 1.75, lineCap: .round, lineJoin: .round))
                }
            }
            .padding(.horizontal, 16)
            .padding(.top, 14)
            .padding(.bottom, 17)

            ZStack(alignment: .bottom) {
                ScrollView {
                    LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 0), count: 5), spacing: 10) {
                        ForEach(filteredChats) { chat in
                            Button {
                                toggle(chat)
                            } label: {
                                VStack(spacing: 5) {
                                    ChatShareAvatar(chat: chat, size: 58)
                                        .overlay(alignment: .bottomTrailing) {
                                            if selected.contains(chat.id) {
                                                Image(systemName: "checkmark.circle.fill")
                                                    .font(.system(size: 19, weight: .semibold))
                                                    .foregroundStyle(.white, .blue)
                                                    .background(.white, in: Circle())
                                            }
                                        }
                                    Text(chat.name)
                                        .font(.system(size: 11, weight: .medium))
                                        .foregroundStyle(.white)
                                        .lineLimit(2)
                                        .multilineTextAlignment(.center)
                                        .frame(height: 28, alignment: .top)
                                }
                                .frame(maxWidth: .infinity)
                                .contentShape(Rectangle())
                            }
                            .buttonStyle(.plain)
                            .accessibilityAddTraits(selected.contains(chat.id) ? .isSelected : [])
                        }
                    }
                    .padding(.horizontal, 8)
                    .padding(.bottom, 82)
                }
                .scrollIndicators(.hidden)
                .scrollDismissesKeyboard(.interactively)

                if !searchFocused {
                    VStack(spacing: 0) {
                        LinearGradient(colors: [panelColor.opacity(0), panelColor.opacity(0.96)],
                                       startPoint: .top, endPoint: .bottom)
                            .frame(height: 22)
                        Button {
                            if selected.isEmpty { onSave() }
                            else { onShare(shareChats.filter { selected.contains($0.id) }.map(\.name)) }
                        } label: {
                            Text(media == .frame ? "Send Image" : "Send Video")
                                .font(.system(size: 17, weight: .semibold))
                                .foregroundStyle(.white)
                                .frame(maxWidth: .infinity)
                                .frame(height: 48)
                                .background(Color(red: 0.23, green: 0.51, blue: 0.98)
                                    .opacity(selected.isEmpty ? 0.45 : 1), in: Capsule())
                                .overlay(Capsule().strokeBorder(.white.opacity(0.2), lineWidth: 1))
                        }
                        .buttonStyle(.plain)
                        .disabled(selected.isEmpty)
                        .padding(.horizontal, 29)
                        .padding(.bottom, 29)
                        .background(panelColor)
                    }
                }
            }
        }
    }

    private func toggle(_ chat: ShareChat) {
        if selected.contains(chat.id) { selected.remove(chat.id) }
        else { selected.insert(chat.id) }
        UISelectionFeedbackGenerator().selectionChanged()
    }

    private func circleButton(_ symbol: String, label: String, action: @escaping () -> Void) -> some View {
        circleButton(label: label, action: action) {
            Image(systemName: symbol)
                .font(.system(size: 21, weight: .regular))
                .foregroundStyle(.white)
        }
    }

    private func circleButton<Icon: View>(
        label: String, action: @escaping () -> Void, @ViewBuilder icon: () -> Icon
    ) -> some View {
        Button(action: action) {
            icon()
                .frame(width: 44, height: 44)
                .background(.white.opacity(0.025), in: Circle())
                .overlay(Circle().strokeBorder(.white.opacity(0.19), lineWidth: 1))
        }
        .buttonStyle(.plain)
        .accessibilityLabel(label)
    }
}

private struct ShareChatsIcon: Shape {
    func path(in rect: CGRect) -> Path {
        // Coordinates follow the supplied 62-pixel circular button reference.
        let scale = rect.width / 62
        func point(_ x: CGFloat, _ y: CGFloat) -> CGPoint {
            CGPoint(x: (x - 25.5) * scale, y: (y - 15.5) * scale)
        }
        var path = Path()
        path.addEllipse(in: CGRect(origin: point(48.5, 33), size: CGSize(width: 10 * scale, height: 10 * scale)))
        path.addEllipse(in: CGRect(origin: point(62.5, 35), size: CGSize(width: 9 * scale, height: 9 * scale)))

        path.move(to: point(45, 50))
        path.addQuadCurve(to: point(53.5, 47.5), control: point(48, 47.5))
        path.addQuadCurve(to: point(64.5, 55.5), control: point(62, 47.5))
        path.addQuadCurve(to: point(62.5, 58), control: point(65, 58))
        path.addLine(to: point(51.5, 58))

        path.move(to: point(64, 47.5))
        path.addQuadCurve(to: point(75.5, 55), control: point(73, 47.5))
        path.addQuadCurve(to: point(74, 56.5), control: point(76.5, 56.5))
        path.addLine(to: point(67.5, 56.5))

        path.move(to: point(37.5, 58))
        path.addLine(to: point(48.5, 58))
        path.move(to: point(43, 52.5))
        path.addLine(to: point(43, 63.5))
        return path
    }
}

private struct ChatShareAvatar: View {
    let chat: ShareChat
    let size: CGFloat

    var body: some View {
        ZStack {
            LinearGradient(colors: chat.colors, startPoint: .top, endPoint: .bottom)
            if let portrait = chat.portrait,
               let image = SharePortraitStore.images[portrait] {
                Image(uiImage: image)
                    .resizable()
                    .scaledToFill()
            } else if let symbol = chat.symbol {
                if symbol == "T" {
                    Text(symbol).font(.system(size: size * 0.43, weight: .semibold))
                } else {
                    Image(systemName: symbol)
                        .font(.system(size: size * 0.40, weight: .semibold))
                }
            }
        }
        .foregroundStyle(.white)
        .frame(width: size, height: size)
        .clipShape(Circle())
        .accessibilityHidden(true)
    }
}
