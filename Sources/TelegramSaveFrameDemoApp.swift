import SwiftUI
import UIKit

@main
struct TelegramSaveFrameDemoApp: App {
    @State private var showsPlayer = true

    var body: some Scene {
        WindowGroup {
            if showsPlayer {
                TelegramVideoPlayerView {
                    showsPlayer = false
                }
                .preferredColorScheme(.dark)
            } else {
                DemoChatView {
                    showsPlayer = true
                }
                .preferredColorScheme(.dark)
            }
        }
    }
}

private struct DemoChatView: View {
    let openVideo: () -> Void

    var body: some View {
        VStack(spacing: 16) {
            Text("Дудь")
                .font(.headline)
                .frame(maxWidth: .infinity)
                .padding()
                .glassEffect(.regular, in: Capsule())

            Spacer()

            HStack {
                Button(action: openVideo) {
                    VStack(alignment: .leading, spacing: 8) {
                        ZStack {
                            if let url = Bundle.main.url(forResource: "DemoPreview", withExtension: "jpg"),
                               let image = UIImage(contentsOfFile: url.path) {
                                Image(uiImage: image)
                                    .resizable()
                                    .scaledToFill()
                                    .frame(width: 200, height: 300)
                                    .clipped()
                            }
                            Image(systemName: "play.fill")
                                .font(.system(size: 24))
                                .frame(width: 52, height: 52)
                                .glassEffect(.regular, in: Circle())
                        }
                        .clipShape(RoundedRectangle(cornerRadius: 16))
                    }
                    .font(.system(size: 16))
                    .foregroundStyle(.white)
                    .padding(10)
                    .background(Color.white.opacity(0.1), in: RoundedRectangle(cornerRadius: 20))
                }
                .buttonStyle(.plain)
                Spacer()
            }
        }
        .padding(16)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(Color.black.ignoresSafeArea())
    }
}
