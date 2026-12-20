import Foundation

/// The pages one X-Silo has open: up to five, each remembering where it was.
///
/// A tab is not part of what a X-Silo is — its phone, its store, its proxy and its
/// fingerprint belong to the X-Silo and every tab shares them, so a login made in
/// one tab is there in the next. Only the page differs, which is exactly what a
/// browser tab is. The list therefore lives beside the shelf rather than inside
/// the X-Silo record, and the account copy never carries it: the pages a phone had
/// open are that phone's business.
enum BrowserTabs {
    /// As many tabs as a hand can pick from one strip.
    static let limit = 5

    struct Tab: Codable, Hashable, Identifiable {
        /// The key the tab's web view is kept under, so a tab that comes back
        /// comes back in the same session, its scroll and history included.
        let id: UUID
        var url: String
    }

    /// A X-Silo's tabs, and which one was on screen when it was last left.
    struct Shelf: Codable {
        var tabs: [Tab]
        var active: Int
    }

    private static func key(_ siloID: UUID) -> String {
        "xsilo.tabs.\(siloID.uuidString)"
    }

    static func load(_ siloID: UUID) -> Shelf? {
        guard let data = UserDefaults.standard.data(forKey: key(siloID)),
              let shelf = try? JSONDecoder().decode(Shelf.self, from: data),
              !shelf.tabs.isEmpty else { return nil }
        let active = min(max(shelf.active, 0), shelf.tabs.count - 1)
        return Shelf(tabs: Array(shelf.tabs.prefix(limit)), active: active)
    }

    static func save(_ shelf: Shelf, for siloID: UUID) {
        guard let data = try? JSONEncoder().encode(shelf) else { return }
        UserDefaults.standard.set(data, forKey: key(siloID))
    }

    /// Forgets a X-Silo's tabs, for the day the X-Silo is deleted or its data is
    /// cleared: pages it was on are not something to hand to the next X-Silo.
    static func forget(_ siloID: UUID) {
        UserDefaults.standard.removeObject(forKey: key(siloID))
    }
}
