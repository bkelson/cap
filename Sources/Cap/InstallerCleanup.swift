import AppKit

/// Two small installer courtesies for the Cap disk image:
///  1. If Cap is started from inside the mounted disk image (not yet dragged to Applications),
///     say so and quit, instead of running from a read-only disk that vanishes on eject.
///  2. Once Cap is installed and running from Applications while the installer disk is still
///     mounted, offer to eject it and move the downloaded .dmg to the Trash (recoverable). The Trash move can make
///     macOS ask "Cap would like to access your Downloads folder"; the user chose that trade on 2 Dec 2026.
@MainActor
enum InstallerCleanup {
    /// The hidden file the disk image carries so Cap can recognise its own installer disk.
    static let markerName = ".CapInstaller"
    private static let declinedKey = "installerCleanupDeclined"

    static var isRunningFromDiskImage: Bool {
        Bundle.main.bundlePath.hasPrefix("/Volumes/")
    }

    private static var isInstalledInApplications: Bool {
        let path = Bundle.main.bundlePath
        return path.hasPrefix("/Applications/") || path.hasPrefix(NSHomeDirectory() + "/Applications/")
    }

    // MARK: 1. Running from the disk image

    static func warnAndQuit() {
        NSApp.activate(ignoringOtherApps: true)
        let alert = NSAlert()
        alert.messageText = "Drag Cap to your Applications folder first"
        alert.informativeText = "Cap is running from the installer disk. Drag the Cap icon onto the Applications folder in the installer window, then open it from Applications."
        alert.addButton(withTitle: "OK")
        alert.runModal()
        NSApp.terminate(nil)
    }

    // MARK: 2. Eject the installer

    /// Finds a mounted Cap installer disk (by its marker file).
    static func findMountedInstaller() -> String? {
        let volumes = (try? FileManager.default.contentsOfDirectory(atPath: "/Volumes")) ?? []
        return volumes.map { "/Volumes/\($0)" }.first(where: {
            FileManager.default.fileExists(atPath: "\($0)/\(markerName)")
        })
    }

    /// Shows the offer once per installer, only when Cap is installed and the installer disk is still mounted.
    static func offerEjectAndDelete() {
        guard isInstalledInApplications, !UserDefaults.standard.bool(forKey: declinedKey),
              let mountPoint = findMountedInstaller() else { return }

        NSApp.activate(ignoringOtherApps: true)
        let alert = NSAlert()
        alert.messageText = "Eject the Cap installer?"
        alert.informativeText = "Cap is installed. I can eject the installer disk and move the file you downloaded to the Trash. You can put it back from the Trash if you change your mind."
        alert.addButton(withTitle: "Eject and Move to Trash")
        alert.addButton(withTitle: "Not Now")
        guard alert.runModal() == .alertFirstButtonReturn else {
            UserDefaults.standard.set(true, forKey: declinedKey)
            return
        }
        eject(mountPoint, imagePath: downloadedImagePath(forMountPoint: mountPoint))
    }

    /// The .dmg file behind a mounted disk, read from `hdiutil info -plist`. Nil when it can't be found.
    nonisolated static func imagePath(forMountPoint mountPoint: String, inHdiutilInfo plist: Data) -> String? {
        guard let root = try? PropertyListSerialization.propertyList(from: plist, format: nil) as? [String: Any],
              let images = root["images"] as? [[String: Any]] else { return nil }
        for image in images {
            let entities = image["system-entities"] as? [[String: Any]] ?? []
            guard entities.contains(where: { $0["mount-point"] as? String == mountPoint }),
                  let path = image["image-path"] as? String else { continue }
            return path
        }
        return nil
    }

    /// Only a real, ordinary .dmg file is ever moved to the Trash.
    nonisolated static func isSafeToTrash(_ path: String) -> Bool {
        var isDirectory: ObjCBool = false
        return path.lowercased().hasSuffix(".dmg") && FileManager.default.fileExists(atPath: path, isDirectory: &isDirectory) && !isDirectory.boolValue
    }

    private static func downloadedImagePath(forMountPoint mountPoint: String) -> String? {
        let info = Process()
        info.executableURL = URL(fileURLWithPath: "/usr/bin/hdiutil")
        info.arguments = ["info", "-plist"]
        let pipe = Pipe()
        info.standardOutput = pipe
        info.standardError = FileHandle.nullDevice
        guard (try? info.run()) != nil else { return nil }
        let data = pipe.fileHandleForReading.readDataToEndOfFile()
        info.waitUntilExit()
        return imagePath(forMountPoint: mountPoint, inHdiutilInfo: data)
    }

    /// Ejects on a background thread: `hdiutil detach` can take many seconds (it waits for Finder and Spotlight to let go),
    /// and doing it on the main thread froze Cap and held the welcome window back (seen 12 Oct: ~30 s after pressing Eject).
    /// The welcome window now appears straight away; only a failure is reported, afterwards.
    private static func eject(_ mountPoint: String, imagePath: String?) {
        Task.detached {
            let detach = Process()
            detach.executableURL = URL(fileURLWithPath: "/usr/bin/hdiutil")
            detach.arguments = ["detach", mountPoint]
            detach.standardOutput = FileHandle.nullDevice
            detach.standardError = FileHandle.nullDevice
            try? detach.run()
            detach.waitUntilExit()
            if detach.terminationStatus == 0 {
                // Ejected. Now the downloaded file, to the Trash (never deleted outright).
                guard let imagePath, isSafeToTrash(imagePath) else { return }
                do { try FileManager.default.trashItem(at: URL(fileURLWithPath: imagePath), resultingItemURL: nil) }
                catch {
                    await MainActor.run {
                        let note = NSAlert()
                        note.messageText = "The installer is ejected, but I couldn't move the file to the Trash"
                        note.informativeText = "You can delete \((imagePath as NSString).lastPathComponent) yourself. It is in the folder you downloaded it to."
                        note.runModal()
                    }
                }
                return
            }
            await MainActor.run {
                let failure = NSAlert()
                failure.messageText = "I couldn't eject the installer"
                failure.informativeText = "Something is still using it. Close any windows showing the installer disk, then eject it from Finder."
                failure.runModal()
            }
        }
    }
}
