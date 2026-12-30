import AppTrackingTransparency
import AVFoundation
@preconcurrency import GoogleMobileAds
import UIKit
import UserMessagingPlatform

// The AdMob app ID is GADApplicationIdentifier in Info.plist.
// Builds from TestFlight, Xcode and App Review use Google's test ads. Only copies downloaded
// from the App Store use live ads, so the same build can be tested and released.
// Never tap your own live ads. AdMob can suspend the account for it.
private struct AdUnits {
    let rewarded: String
    let between: String
    let isTest: Bool

    static let test = AdUnits(rewarded: "ca-app-pub-3940256099942544/1712485313", // Google's demo ads
                              between: "ca-app-pub-3940256099942544/4411468910",
                              isTest: true)
    static let live = AdUnits(rewarded: "ca-app-pub-7907337772283594/4512915757",
                              between: "ca-app-pub-7907337772283594/9573670746",
                              isTest: false)

    static func forThisInstall() async -> AdUnits {
        await InstallSource.isAppStore() ? live : test
    }
}

/// Rewarded videos for Refill patience, Continue and Double cash, and a full-screen ad
/// between games. The game page decides when a between-games ad is due.
@MainActor
final class GameAds: NSObject, FullScreenContentDelegate {
    enum Outcome: String { case earned, closed, unavailable }

    private var units = AdUnits.test
    private var preparing = false
    private var started = false
    private var loading = false
    private var presenting = false
    private var earned = false
    private var loadedAd: RewardedAd?
    private var loadedAt = Date.distantPast
    private var requestID = 0
    private var completion: ((Outcome) -> Void)?
    private weak var presenter: UIViewController?

    private var betweenAd: InterstitialAd?
    private var betweenLoadedAt = Date.distantPast
    private var betweenLoading = false
    private var betweenCompletion: ((Bool) -> Void)?

    /// True where the law requires a way to change the ad consent choice later.
    var needsPrivacyOptions: Bool {
        ConsentInformation.shared.privacyOptionsRequirementStatus == .required
    }

    /// Asks for consent where needed, then shows Apple's tracking prompt, then starts the SDK.
    func prepare(from controller: UIViewController) async {
        guard !started, !preparing else { return }
        preparing = true
        defer { preparing = false }
        units = await AdUnits.forThisInstall()

        let problem: Error? = await withCheckedContinuation { continuation in
            ConsentInformation.shared.requestConsentInfoUpdate(with: RequestParameters()) { error in
                continuation.resume(returning: error)
            }
        }
        if let problem {
            print("Ad consent check failed: \(problem.localizedDescription)")
        } else {
            do {
                try await ConsentForm.loadAndPresentIfRequired(from: controller)
            } catch {
                print("Ad consent form failed: \(error.localizedDescription)")
            }
        }
        // Google's consent tool decides whether live ads may be requested at all.
        // Test ads skip this, because the check fails until a message is published in AdMob.
        guard units.isTest || ConsentInformation.shared.canRequestAds else { return }

        if ATTrackingManager.trackingAuthorizationStatus == .notDetermined {
            _ = await ATTrackingManager.requestTrackingAuthorization()
        }
        start()
    }

    private func start() {
        guard !started else { return }
        started = true
        MobileAds.shared.requestConfiguration.maxAdContentRating = .teen
        MobileAds.shared.start()
        load()
        loadBetween()
    }

    func showPrivacyOptions(from controller: UIViewController) async {
        do {
            try await ConsentForm.presentPrivacyOptionsForm(from: controller)
        } catch {
            print("Ad privacy form failed: \(error.localizedDescription)")
        }
    }

    /// Always calls completion exactly once.
    func show(from controller: UIViewController, completion: @escaping (Outcome) -> Void) {
        guard self.completion == nil, betweenCompletion == nil else { completion(.unavailable); return }
        guard started else {
            completion(.unavailable)
            Task { await prepare(from: controller) }
            return
        }
        self.completion = completion
        presenter = controller
        earned = false
        requestID += 1
        let id = requestID

        // A loaded ad expires after an hour.
        if Date().timeIntervalSince(loadedAt) > 55 * 60 { loadedAd = nil }
        if loadedAd != nil { present(); return }

        load()
        Task { [weak self] in
            try? await Task.sleep(nanoseconds: 10_000_000_000)
            guard let self, self.requestID == id, !self.presenting else { return }
            self.finish(.unavailable)
        }
    }

    private func load() {
        guard started, !loading, loadedAd == nil else { return }
        loading = true
        Task {
            do {
                let ad = try await RewardedAd.load(with: units.rewarded, request: Request())
                ad.fullScreenContentDelegate = self
                loadedAd = ad
                loadedAt = Date()
                loading = false
                if completion != nil { present() }
            } catch {
                print("Rewarded ad failed to load: \(error.localizedDescription)")
                loading = false
                finish(.unavailable)
            }
        }
    }

    private func present() {
        guard !presenting, let ad = loadedAd, let presenter,
              presenter.presentedViewController == nil else { finish(.unavailable); return }
        presenting = true
        ad.present(from: presenter) { [weak self] in
            self?.earned = true
        }
    }

    private func finish(_ outcome: Outcome) {
        presenting = false
        guard let done = completion else { return }
        completion = nil
        // Ads can change the audio session. Go back to respecting the silent switch.
        try? AVAudioSession.sharedInstance().setCategory(.ambient)
        done(outcome)
    }

    // MARK: Between games

    /// Shows a between-games ad only if one is already loaded, so players never wait for it.
    /// Always calls completion exactly once: true after an ad was shown and closed.
    func showBetweenGames(from controller: UIViewController, completion: @escaping (Bool) -> Void) {
        if Date().timeIntervalSince(betweenLoadedAt) > 55 * 60 { betweenAd = nil }
        guard started, self.completion == nil, betweenCompletion == nil,
              controller.presentedViewController == nil, let ad = betweenAd else {
            completion(false)
            loadBetween()
            return
        }
        betweenCompletion = completion
        ad.present(from: controller)
    }

    private func loadBetween() {
        guard started, !betweenLoading, betweenAd == nil else { return }
        betweenLoading = true
        Task {
            do {
                let ad = try await InterstitialAd.load(with: units.between, request: Request())
                ad.fullScreenContentDelegate = self
                betweenAd = ad
                betweenLoadedAt = Date()
            } catch {
                print("Between-games ad failed to load: \(error.localizedDescription)")
            }
            betweenLoading = false
        }
    }

    /// Returns false when the ad on screen was a rewarded one.
    private func finishBetween(shown: Bool) -> Bool {
        guard let done = betweenCompletion else { return false }
        betweenCompletion = nil
        betweenAd = nil
        try? AVAudioSession.sharedInstance().setCategory(.ambient)
        done(shown)
        loadBetween()
        return true
    }

    // MARK: FullScreenContentDelegate

    func adDidDismissFullScreenContent(_ ad: FullScreenPresentingAd) {
        if finishBetween(shown: true) { return }
        loadedAd = nil
        finish(earned ? .earned : .closed)
        load()
    }

    func ad(_ ad: FullScreenPresentingAd, didFailToPresentFullScreenContentWithError error: Error) {
        print("Ad failed to show: \(error.localizedDescription)")
        if finishBetween(shown: false) { return }
        loadedAd = nil
        finish(.unavailable)
        load()
    }
}
