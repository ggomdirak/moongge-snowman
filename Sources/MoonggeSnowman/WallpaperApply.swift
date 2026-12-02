import AppKit

/// Puts one of our winter wallpapers (Wallpaper.swift) on every screen, and
/// puts the old one back. Uses NSWorkspace.setDesktopImageURL, which asks
/// for no permission. The picture is drawn on this Mac at each screen's
/// real pixel size and kept in this app's Application Support folder.
/// Before the first change we remember each screen's old picture (path
/// only, in this app's settings) so "원래 배경화면으로" can bring it back.
/// macOS changes the picture of the Space you are on (per screen).
enum WallpaperApply {
    private static let keyPrefix = "wallpaperOriginal."
    private static let currentKey = "wallpaperCurrent"

    static var folder: URL? {
        guard let base = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask).first else { return nil }
        let id = Bundle.main.bundleIdentifier ?? "io.github.ggomdirak.moonggesnowman"
        return base.appendingPathComponent(id, isDirectory: true).appendingPathComponent("Wallpapers", isDirectory: true)
    }

    /// The one we put on last (nil: the user's own).
    static var current: WinterWallpaper? {
        UserDefaults.standard.string(forKey: currentKey).flatMap(WinterWallpaper.init(rawValue:))
    }

    static var hasOriginal: Bool {
        UserDefaults.standard.dictionaryRepresentation().keys.contains { $0.hasPrefix(keyPrefix) }
    }

    private static func key(_ s: NSScreen) -> String { keyPrefix + String(ScreenStage.displayID(of: s)) }

    /// Returns false if something did not work (the menu says so).
    @discardableResult
    static func apply(_ w: WinterWallpaper) -> Bool {
        guard let dir = folder else { return false }
        try? FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        let ws = NSWorkspace.shared, d = UserDefaults.standard
        var ok = true
        for s in NSScreen.screens {
            let pw = Int((s.frame.width * s.backingScaleFactor).rounded())
            let ph = Int((s.frame.height * s.backingScaleFactor).rounded())
            let url = dir.appendingPathComponent("\(w.rawValue)-\(pw)x\(ph).png")
            if !FileManager.default.fileExists(atPath: url.path) {
                guard let img = w.render(pixelWidth: pw, pixelHeight: ph), Offscreen.writePNG(img, to: url) else { ok = false; continue }
            }
            // remember the user's own picture once (not one of ours)
            if d.string(forKey: key(s)) == nil, let old = ws.desktopImageURL(for: s), !old.path.hasPrefix(dir.path) {
                d.set(old.path, forKey: key(s))
            }
            do {
                try ws.setDesktopImageURL(url, for: s, options: [.imageScaling: NSNumber(value: NSImageScaling.scaleProportionallyUpOrDown.rawValue),
                                                                 .allowClipping: true])
            } catch { ok = false }
        }
        if ok { d.set(w.rawValue, forKey: currentKey) }
        return ok
    }

    /// Put back each screen's own picture (if we remembered it).
    @discardableResult
    static func restore() -> Bool {
        let ws = NSWorkspace.shared, d = UserDefaults.standard
        var ok = true
        for s in NSScreen.screens {
            guard let path = d.string(forKey: key(s)) else { continue }
            let url = URL(fileURLWithPath: path)
            if FileManager.default.fileExists(atPath: path) {
                do { try ws.setDesktopImageURL(url, for: s, options: [:]) } catch { ok = false; continue }
            }
            d.removeObject(forKey: key(s))
        }
        d.removeObject(forKey: currentKey)
        return ok
    }
}
