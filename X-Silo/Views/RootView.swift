import SwiftUI

/// The app in two sections — the shelf of books and the notes. Settings decides
/// which one opens first; from either one, a button in the corner opens the
/// other. Work that has to happen at launch lives here rather than in the shelf,
/// because the shelf is not always the screen the app starts on.
///
/// X-Silo needs no account: both sections open at once, with no sign-in page
/// in front of them.
struct RootView: View {
    @EnvironmentObject private var store: SiloStore
    @State private var section: HomeSection
    /// A link handed to Silo by another app, waiting for the shelf to read it.
    @State private var incoming: String?

    init(initial: HomeSection) {
        _section = State(initialValue: initial)
    }

    var body: some View {
        Group {
            switch section {
            case .books:
                SiloListView(section: $section, incoming: $incoming)
            case .notes:
                NotesView(section: $section)
            }
        }
        .onOpenURL { url in
            // A link is browsed where the books are, so the shelf is the
            // section a handed-over link lands in.
            incoming = url.absoluteString
            section = .books
        }
        // The first frame is where the work that needs WebKit starts: a launch
        // must not be waiting on any of it, whichever section comes first.
        .onAppear {
            store.startPostLaunchWork()
        }
    }
}
