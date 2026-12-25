import SwiftUI
import UIKit

@main
struct SiloApp: App {
    @Environment(\.scenePhase) private var scenePhase
    @StateObject private var store = SiloStore()
    /// The clipboard's change count when X-Silo last came to the front. Nothing
    /// is cleared until the app has been in front once, so a launch that never
    /// showed a page leaves the box alone.
    @State private var clipboardCount: Int?

    var body: some Scene {
        WindowGroup {
            RootView(initial: store.homeSection)
                .environmentObject(store)
                .preferredColorScheme(.dark)
                .onChange(of: scenePhase) { _, phase in
                    // A note is written shortly after typing stops; leaving the
                    // app writes whatever is still waiting. The X-Silo shelf is
                    // written the same way: its own save is queued, and the
                    // system may stop the app before that queue runs.
                    if phase != .active {
                        store.flushNotes()
                        store.flushBooks()
                        // The clipboard is one box for the phone, so text copied
                        // in one X-Silo and pasted in another would link the two
                        // at the site. X-Silo has the screen until it goes away,
                        // so a changed box here was copied in X-Silo: empty it
                        // before the next app can paste it.
                        clipboardCount = ClipboardGuard.clearIfChanged(since: clipboardCount)
                    }
                    // Coming back to the app is the moment the phone's VPN may
                    // have been moved to another country, so where this
                    // connection exits is looked at again.
                    if phase == .active {
                        clipboardCount = UIPasteboard.general.changeCount
                        // Coming back is the moment the VPN may have moved to
                        // another country, so the direct exit is asked again
                        // without waiting for the trust window (build #77).
                        store.detectDirectRegion(foreground: true)
                    }
                }
        }
    }
}

/// Best effort only: the app cannot police the thumb, and a clipboard manager
/// may have read the copy before the clear runs.
enum ClipboardGuard {
    /// Empties the clipboard if it changed since `count`, and answers with the
    /// count to watch from now on.
    @discardableResult
    static func clearIfChanged(since count: Int?) -> Int {
        let board = UIPasteboard.general
        guard let count, board.changeCount != count else { return board.changeCount }
        board.items = []
        return board.changeCount
    }
}
