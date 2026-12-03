import Combine
import Foundation
import SwiftUI

struct AdCampaign: Codable, Identifiable, Equatable {
    let id: String
    let enabled: Bool
    let dismissible: Bool?
    let badge: String
    let title: String
    let subtitle: String
    let ctaText: String
    let imageURL: String?
    let targetURL: String
    let startDate: String?
    let endDate: String?
    let appendUTM: Bool?
    let impressionPixelURL: String?
    let clickWebhookURL: String?

    func isActive(on date: Date = Date()) -> Bool {
        guard enabled else { return false }
        let fmt = DateFormatter()
        fmt.locale = Locale(identifier: "en_US_POSIX")
        fmt.dateFormat = "yyyy-MM-dd"

        if let s = startDate, !s.isEmpty, let start = fmt.date(from: s), date < start {
            return false
        }
        if let e = endDate, !e.isEmpty, let end = fmt.date(from: e) {
            let endOfDay = end.addingTimeInterval(86399)
            if date > endOfDay { return false }
        }
        return true
    }
}

struct AdFeedPayload: Codable {
    let rotationIntervalSec: Int
    let sponsorContactURL: String
    let sponsorPitchTitle: String
    let sponsorPitchBody: String
    let campaigns: [AdCampaign]
    let houseAd: AdCampaign
}

@MainActor
final class AdBannerManager: ObservableObject {
    @Published var feed: AdFeedPayload
    @Published var currentIndex: Int = 0
    @Published var dismissedIds: Set<String> = []
    @Published var sessionImpressions: Int = 0
    @Published var sessionClicks: Int = 0

    private var pingedImpressions: Set<String> = []
    private let feedURL = "https://raw.githubusercontent.com/tushxr2000/BEAT-XR-IOS/main/ad_banner.json"

    init() {
        let defaultHouse = AdCampaign(
            id: "beatxr_house_sponsor",
            enabled: true,
            dismissible: false,
            badge: "SPONSOR",
            title: "Promote Your Song or Brand Here",
            subtitle: "Feature your track or business at the top of BEAT-XR",
            ctaText: "Advertise",
            imageURL: nil,
            targetURL: "mailto:tushxr0001@gmail.com?subject=BEAT-XR%20Banner%20Ad%20Inquiry",
            startDate: nil,
            endDate: nil,
            appendUTM: false,
            impressionPixelURL: nil,
            clickWebhookURL: nil
        )
        self.feed = AdFeedPayload(
            rotationIntervalSec: 18,
            sponsorContactURL: "mailto:tushxr0001@gmail.com?subject=BEAT-XR%20Banner%20Ad%20Inquiry",
            sponsorPitchTitle: "Advertise on BEAT-XR",
            sponsorPitchBody: "Reach music listeners every day with a pinned top banner across Home, Search, and Library. Includes custom headline, artwork, direct link, and UTM click tracking.",
            campaigns: [],
            houseAd: defaultHouse
        )
    }

    var activeCampaigns: [AdCampaign] {
        let valid = feed.campaigns.filter { $0.isActive() && !dismissedIds.contains($0.id) }
        if !valid.isEmpty { return valid }
        if feed.houseAd.isActive() && !dismissedIds.contains(feed.houseAd.id) {
            return [feed.houseAd]
        }
        return []
    }

    var currentCampaign: AdCampaign? {
        let list = activeCampaigns
        guard !list.isEmpty else { return nil }
        return list[currentIndex % list.count]
    }

    func advanceCampaign() {
        let list = activeCampaigns
        guard list.count > 1 else { return }
        currentIndex = (currentIndex + 1) % list.count
    }

    func dismiss(_ campaign: AdCampaign) {
        dismissedIds.insert(campaign.id)
        currentIndex = 0
    }

    func refresh() async {
        let stamp = Int(Date().timeIntervalSince1970)
        guard let url = URL(string: "\(feedURL)?t=\(stamp)") else { return }
        var req = URLRequest(url: url, cachePolicy: .reloadIgnoringLocalCacheData, timeoutInterval: 8)
        req.setValue("BEAT-XR-iOS/1.2", forHTTPHeaderField: "User-Agent")

        guard let (data, resp) = try? await URLSession.shared.data(for: req),
              let http = resp as? HTTPURLResponse,
              (200...299).contains(http.statusCode),
              let decoded = try? JSONDecoder().decode(AdFeedPayload.self, from: data) else {
            return
        }
        self.feed = decoded
        self.currentIndex = 0
    }

    func recordImpression(for campaign: AdCampaign) {
        guard !pingedImpressions.contains(campaign.id) else { return }
        pingedImpressions.insert(campaign.id)
        sessionImpressions += 1

        if let pixel = campaign.impressionPixelURL?.trimmingCharacters(in: .whitespacesAndNewlines),
           !pixel.isEmpty,
           let url = URL(string: pixel) {
            Task.detached {
                var req = URLRequest(url: url, timeoutInterval: 6)
                req.setValue("BEAT-XR-iOS/1.2", forHTTPHeaderField: "User-Agent")
                _ = try? await URLSession.shared.data(for: req)
            }
        }
    }

    func buildTrackedURL(for campaign: AdCampaign) -> URL? {
        let raw = campaign.targetURL.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !raw.isEmpty else { return nil }
        if campaign.appendUTM == false || raw.hasPrefix("mailto:") || raw.hasPrefix("tel:") {
            return URL(string: raw)
        }
        guard var comps = URLComponents(string: raw) else { return URL(string: raw) }
        var items = comps.queryItems ?? []
        if !items.contains(where: { $0.name == "utm_source" }) {
            items.append(URLQueryItem(name: "utm_source", value: "beatxr"))
            items.append(URLQueryItem(name: "utm_medium", value: "top_banner"))
            items.append(URLQueryItem(name: "utm_campaign", value: campaign.id))
            comps.queryItems = items
        }
        return comps.url ?? URL(string: raw)
    }

    func recordClick(for campaign: AdCampaign) {
        sessionClicks += 1
        if let webhook = campaign.clickWebhookURL?.trimmingCharacters(in: .whitespacesAndNewlines),
           !webhook.isEmpty,
           let url = URL(string: webhook) {
            Task.detached {
                var req = URLRequest(url: url, timeoutInterval: 6)
                req.setValue("BEAT-XR-iOS/1.2", forHTTPHeaderField: "User-Agent")
                _ = try? await URLSession.shared.data(for: req)
            }
        }
    }
}

struct TopAdBannerView: View {
    @StateObject private var manager = AdBannerManager()
    @Environment(\.openURL) private var openURL
    @State private var showSponsorSheet = false

    var body: some View {
        Group {
            if let campaign = manager.currentCampaign {
                HStack(spacing: 10) {
                    bannerThumb(urlString: campaign.imageURL)

                    VStack(alignment: .leading, spacing: 2) {
                        HStack(spacing: 5) {
                            Button {
                                showSponsorSheet = true
                            } label: {
                                HStack(spacing: 2) {
                                    Text(campaign.badge.isEmpty ? "AD" : campaign.badge)
                                    Image(systemName: "info.circle")
                                }
                                .font(.system(size: 9, weight: .black))
                                .foregroundStyle(.black)
                                .padding(.horizontal, 5)
                                .padding(.vertical, 1.5)
                                .background(Color.beatLavender, in: Capsule())
                            }
                            .buttonStyle(.plain)

                            Text(campaign.title)
                                .font(.caption.weight(.bold))
                                .foregroundStyle(.white)
                                .lineLimit(1)
                        }

                        Text(campaign.subtitle)
                            .font(.caption2)
                            .foregroundStyle(Color.beatLavender.opacity(0.85))
                            .lineLimit(1)
                    }

                    Spacer(minLength: 4)

                    Text(campaign.ctaText.isEmpty ? "Open" : campaign.ctaText)
                        .font(.caption2.weight(.bold))
                        .foregroundStyle(.white)
                        .padding(.horizontal, 10)
                        .padding(.vertical, 5)
                        .background(Color.beatPurple, in: Capsule())

                    if campaign.dismissible ?? true {
                        Button {
                            withAnimation(.easeOut(duration: 0.2)) {
                                manager.dismiss(campaign)
                            }
                        } label: {
                            Image(systemName: "xmark")
                                .font(.system(size: 10, weight: .bold))
                                .foregroundStyle(.secondary)
                                .padding(5)
                        }
                        .buttonStyle(.plain)
                    }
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
                    manager.recordClick(for: campaign)
                    if let url = manager.buildTrackedURL(for: campaign) {
                        openURL(url)
                    }
                }
                .onAppear {
                    manager.recordImpression(for: campaign)
                }
                .onChange(of: campaign.id) { _ in
                    manager.recordImpression(for: campaign)
                }
            }
        }
        .background(Color.beatBg)
        .sheet(isPresented: $showSponsorSheet) {
            SponsorInfoSheet(manager: manager)
        }
        .task {
            await manager.refresh()
            while !Task.isCancelled {
                let waitSec = max(8, manager.feed.rotationIntervalSec)
                try? await Task.sleep(nanoseconds: UInt64(waitSec) * 1_000_000_000)
                guard !Task.isCancelled else { break }
                withAnimation(.easeInOut(duration: 0.3)) {
                    manager.advanceCampaign()
                }
            }
        }
    }

    @ViewBuilder
    private func bannerThumb(urlString: String?) -> some View {
        if let str = urlString?.trimmingCharacters(in: .whitespacesAndNewlines),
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
}

struct SponsorInfoSheet: View {
    @ObservedObject var manager: AdBannerManager
    @Environment(\.openURL) private var openURL
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        VStack(spacing: 18) {
            Capsule()
                .fill(Color.secondary.opacity(0.5))
                .frame(width: 42, height: 5)
                .padding(.top, 10)

            Image(systemName: "megaphone.fill")
                .font(.system(size: 36))
                .foregroundStyle(Color.beatPurple)

            Text(manager.feed.sponsorPitchTitle)
                .font(.title3.bold())

            Text(manager.feed.sponsorPitchBody)
                .font(.subheadline)
                .foregroundStyle(.secondary)
                .multilineTextAlignment(.center)
                .padding(.horizontal, 24)

            VStack(alignment: .leading, spacing: 8) {
                Label("Top-of-screen visibility on Home, Search & Library", systemImage: "checkmark.circle.fill")
                Label("Automatic UTM click tracking for client analytics", systemImage: "chart.bar.fill")
                Label("Scheduled campaign dates & multi-ad rotation", systemImage: "calendar")
            }
            .font(.caption)
            .foregroundStyle(Color.beatLavender)
            .padding(14)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(Color.beatCard, in: RoundedRectangle(cornerRadius: 14))
            .padding(.horizontal, 20)

            Button {
                let raw = manager.feed.sponsorContactURL.trimmingCharacters(in: .whitespacesAndNewlines)
                if let url = URL(string: raw) {
                    openURL(url)
                }
            } label: {
                Text("Book This Ad Banner")
                    .font(.headline)
                    .foregroundStyle(.white)
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 12)
                    .background(Color.beatPurple, in: RoundedRectangle(cornerRadius: 12))
            }
            .padding(.horizontal, 20)

            Spacer()
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(Color.beatBg)
        .preferredColorScheme(.dark)
    }
}
