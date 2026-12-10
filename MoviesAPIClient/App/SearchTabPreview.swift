#if os(iOS) && DEBUG
import SwiftUI
import SwiftData
import MoviesAPICore
import MoviesAPIData

#Preview("Search Tab") {
    let defaultsManager = DefaultsManager()
    let tmdbManager = try! TMDBManager(
        tmdbClient: TMDBClientPreview(),
        defaultsManager: defaultsManager,
        token: "preview"
    )

    NavigationStack {
        SearchTab()
    }
    .environment(tmdbManager)
    .environment(defaultsManager)
    .environment(PlaybackSession())
    .environment(BlockingService())
    .modelContainer(
        for: [MoviesAPIData.SearchQuery.self, Favorite.self, History.self, MoviesAPIData.Collection.self],
        inMemory: true
    )
}
#endif
