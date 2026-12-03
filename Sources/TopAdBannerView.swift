import Combine
import Foundation
import SwiftUI

struct RemoteAdConfig: Codable {
    let enabled: Bool
    let badge: String
    let title: String
    let subtitle: String
    let ctaText: String
    let imageURL: String?
    let targetURL: String
}

@MainActor
final class AdBannerManager: ObservableObject {
    @Published var config = RemoteAdConfig(
        enabled: true,
        badge: "AD",
        title: "Wireless Bass Headphones • Special Offer",
        subtitle: "Tap to check top audio gear & music deals",
        ctaText: "View",
        imageURL: nil,
        targetURL: "https://www.amazon.com/s?k=wireless+over+ear+headphones"
    )
    @Published var isDismissed = false

    private let feedURL = "https://raw.githubusercontent.com/tushxr2000/BEAT-XR-IOS/main/ad_banner.json"

    func refresh() async {
        let stamp = Int(Date().timeIntervalSince1970)
        guard let url = URL(string: "\(feedURL)?t=\(stamp)") else { return }
        var req = URLRequest(url: url, cachePolicy: .reloadIgnoringLocalCacheData, timeoutInterval: 8)
        req.setValue("BEAT-XR-iOS/1.1", forHTTPHeaderField: "User-Agent")

        guard let (data, resp) = try? await URLSession.shared.data(for: req),
              let http = resp as? HTTPURLResponse,
              (200...299).contains(http.statusCode),
              let decoded = try? JSONDecoder().decode(RemoteAdConfig.self, from: data) else {
            return
        }
        self.config = decoded
    }
}

struct TopAdBannerView: View {
    @StateObject private var manager = AdBannerManager()
    @Environment(\.openURL) private var openURL

    var body: some View {
        Group {
            if manager.config.enabled && !manager.isDismissed {
                HStack(spacing: 10) {
                    bannerThumb

                    VStack(alignment: .leading, spacing: 2) {
                        HStack(spacing: 5) {
                            Text(manager.config.badge.isEmpty ? "AD" : manager.config.badge)
                                .font(.system(size: 9, weight: .black))
                                .foregroundStyle(.black)
                                .padding(.horizontal, 5)
                                .padding(.vertical, 1.5)
                                .background(Color.beatLavender, in: Capsule())

                            Text(manager.config.title)
                                .font(.caption.weight(.bold))
                                .foregroundStyle(.white)
                                .lineLimit(1)
                        }

                        Text(manager.config.subtitle)
                            .font(.caption2)
                            .foregroundStyle(Color.beatLavender.opacity(0.85))
                            .lineLimit(1)
                    }

                    Spacer(minLength: 4)

                    Text(manager.config.ctaText.isEmpty ? "Open" : manager.config.ctaText)
                        .font(.caption2.weight(.bold))
                        .foregroundStyle(.white)
                        .padding(.horizontal, 10)
                        .padding(.vertical, 5)
                        .background(Color.beatPurple, in: Capsule())

                    Button {
                        withAnimation(.easeOut(duration: 0.2)) {
                            manager.isDismissed = true
                        }
                    } label: {
                        Image(systemName: "xmark")
                            .font(.system(size: 10, weight: .bold))
                            .foregroundStyle(.secondary)
                            .padding(5)
                    }
                    .buttonStyle(.plain)
                }
                .padding(.horizontal, 10)
                .padding(.vertical, 7)
                .background(
                    LinearGradient(
                        colors: [
                            Color(red: 0.16, green: 0.09, blue: 0.30),
                            Color(red: 0.10, green: 0.06, blue: 0.19)
                        ],
                        startPoint: .leading,
                        endPoint: .trailing
                    ),
                    in: RoundedRectangle(cornerRadius: 12)
                )
                .overlay(
                    RoundedRectangle(cornerRadius: 12)
                        .stroke(Color.beatPurple.opacity(0.55), lineWidth: 1)
                )
                .padding(.horizontal, 14)
                .padding(.bottom, 6)
                .contentShape(Rectangle())
                .onTapGesture {
                    openTarget()
                }
            }
        }
        .background(Color.beatBg)
        .task {
            await manager.refresh()
        }
    }

    @ViewBuilder
    private var bannerThumb: some View {
        if let str = manager.config.imageURL?.trimmingCharacters(in: .whitespacesAndNewlines),
           !str.isEmpty,
           let url = URL(string: str) {
            AsyncImage(url: url) { image in
                image.resizable().scaledToFill()
            } placeholder: {
                defaultIcon
            }
            .frame(width: 34, height: 34)
            .clipShape(RoundedRectangle(cornerRadius: 8))
        } else {
            defaultIcon
        }
    }

    private var defaultIcon: some View {
        ZStack {
            RoundedRectangle(cornerRadius: 8)
                .fill(Color.beatPurple.opacity(0.3))
            Image(systemName: "megaphone.fill")
                .font(.caption)
                .foregroundStyle(Color.beatLavender)
        }
        .frame(width: 34, height: 34)
    }

    private func openTarget() {
        let clean = manager.config.targetURL.trimmingCharacters(in: .whitespacesAndNewlines)
        guard (clean.hasPrefix("https://") || clean.hasPrefix("http://")),
              let url = URL(string: clean) else { return }
        openURL(url)
    }
}
