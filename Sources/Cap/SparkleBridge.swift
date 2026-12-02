#if canImport(Sparkle)
import AppKit
import Sparkle

/// Cap's link to Sparkle (the update library). Cap keeps its own schedule (once a day, and only if the user turned
/// checks on) and its own red dot and notification. Sparkle is used for three things only: to look for an update when
/// Cap asks (no window), to show its standard update window when the user chooses "Install update", and, if the user
/// turned it on, to download updates in the background.
@MainActor
final class SparkleBridge: NSObject, SPUUpdaterDelegate, SPUStandardUserDriverDelegate {
    private var controller: SPUStandardUpdaterController!
    private var pending: CheckedContinuation<UpdateChecker.Release, Error>?
    private var autoInstallObservation: NSKeyValueObservation?
    /// Sparkle's update window has its own "Automatically download and install updates" checkbox. When the user ticks it,
    /// this reports the new value so Cap's own switch in Settings always shows the same answer.
    var onAutoInstallChanged: ((Bool) -> Void)?

    override init() {
        super.init()
        controller = SPUStandardUpdaterController(startingUpdater: true, updaterDelegate: self, userDriverDelegate: self)
        autoInstallObservation = controller.updater.observe(\.automaticallyDownloadsUpdates, options: [.new]) { [weak self] _, change in
            guard let on = change.newValue else { return }
            Task { @MainActor in self?.onAutoInstallChanged?(on) }
        }
    }

    /// Looks for an update without showing anything. Resolves with the newest version Sparkle found, or with the current
    /// version when there is nothing newer.
    func probe() async throws -> UpdateChecker.Release {
        try await withCheckedThrowingContinuation { continuation in
            guard pending == nil else { continuation.resume(throwing: URLError(.cancelled)); return }
            pending = continuation
            controller.updater.checkForUpdateInformation()
            // Sparkle does nothing if it is already busy; never wait for it forever.
            Task { @MainActor [weak self] in
                try? await Task.sleep(nanoseconds: 25_000_000_000)
                self?.finish(throwing: URLError(.timedOut))
            }
        }
    }

    /// Shows Sparkle's standard update window (release notes, progress, "Install and Relaunch").
    func install() {
        NSApp.activate(ignoringOtherApps: true)
        controller.checkForUpdates(nil)
    }

    /// "Install updates automatically": Sparkle may download updates by itself.
    func setAutoInstall(_ on: Bool) {
        if controller.updater.automaticallyDownloadsUpdates != on { controller.updater.automaticallyDownloadsUpdates = on }
    }

    /// Lets Sparkle fetch the update in the background (only does so if automatic installing is on).
    func installInBackground() {
        guard controller.updater.automaticallyDownloadsUpdates else { return }
        controller.updater.checkForUpdatesInBackground()
    }

    private func finish(_ release: UpdateChecker.Release) {
        guard let pending else { return }
        self.pending = nil
        pending.resume(returning: release)
    }

    private func finish(throwing error: Error) {
        guard let pending else { return }
        self.pending = nil
        pending.resume(throwing: error)
    }

    // MARK: SPUUpdaterDelegate

    /// Cap asks for checks itself, so Sparkle must never show its own "may I check for updates?" box.
    nonisolated func updaterShouldPromptForPermissionToCheck(forUpdates updater: SPUUpdater) -> Bool { false }

    nonisolated func updater(_ updater: SPUUpdater, didFindValidUpdate item: SUAppcastItem) {
        let version = item.displayVersionString
        let notes = item.infoURL?.absoluteString ?? "https://github.com/bkelson/cap/releases"
        Task { @MainActor in self.finish(UpdateChecker.Release(version: version, releaseURL: notes, downloadURL: nil)) }
    }

    nonisolated func updaterDidNotFindUpdate(_ updater: SPUUpdater, error: any Error) {
        Task { @MainActor in self.finish(UpdateChecker.Release(version: UpdateChecker.currentVersion, releaseURL: "https://github.com/bkelson/cap/releases", downloadURL: nil)) }
    }

    nonisolated func updater(_ updater: SPUUpdater, didAbortWithError error: any Error) {
        Task { @MainActor in self.finish(throwing: error) }
    }

    // MARK: SPUStandardUserDriverDelegate

    /// A menu bar app: Sparkle must not pop its own window up on a schedule. Cap shows the red dot and the notification;
    /// the window opens when the user chooses "Install update".
    nonisolated var supportsGentleScheduledUpdateReminders: Bool { true }

    nonisolated func standardUserDriverShouldHandleShowingScheduledUpdate(_ update: SUAppcastItem, andInImmediateFocus immediateFocus: Bool) -> Bool { false }
}
#endif
