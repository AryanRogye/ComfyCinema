//
//  MediaSectionCollectionView.swift
//  MoviesAPICore
//
//  Created by Aryan Rogye on 12/29/26.
//

#if os(iOS)

import SwiftUI

struct MediaSectionCollectionSection: Equatable {
    let title: String
    let contents: [any MediaListItem]

    static func == (lhs: Self, rhs: Self) -> Bool {
        lhs.title == rhs.title &&
        lhs.contents.map(AnyMediaListItem.init) ==
        rhs.contents.map(AnyMediaListItem.init)
    }
}

private struct PosterID: Hashable {
    let section: String
    let media: MediaListItemID
}

struct MediaSectionCollectionView: UIViewRepresentable {

    @Environment(TMDBManager.self) private var tmdbManager
    @Environment(PlaybackSession.self) private var playbackSession

    let sections: [MediaSectionCollectionSection]
    @Binding var error: String?
    @Binding var showError: Bool
    @Binding var showCreateCollection: Bool
    @Binding var collectionName: String
    @Binding var collectionResultToAdd: AnyMediaListItem?

    let onSelectMediaItem: (KTSearchResult) -> Void
    let onViewAll: (([any MediaListItem]) -> Void)

    private let topInset            : CGFloat = 10
    private let bottomInset         : CGFloat = 10
    private let leadingInset        : CGFloat = 16
    private let trailingInset       : CGFloat = 100
    private let imageHeight         : CGFloat = 165
    private let rowCount            : Int = 2
    private let interItemSpacing    : CGFloat = 12
    private let headerHeight        : CGFloat = 35

    @State private var isResolving: Bool = false
    @State private var resolveTask: Task<Void, Never>?
}

extension MediaSectionCollectionView {
    private func resolve(_ result: any MediaListItem, completionHandler: @escaping () -> Void) {
        playbackSession.stop()
        if isResolving {
            completionHandler()
            return
        }
        resolveTask = Task {

            isResolving = true
            defer {
                isResolving = false
                completionHandler()
            }

            do {
                try await tmdbManager.search(result.displayName)
                if !tmdbManager.searchResults.isEmpty {
                    if let result = tmdbManager.searchResults.first(where: { $0.id == result.id }) {
                        self.onSelectMediaItem(result)
                    }
                    /// Clear once we finish
                    tmdbManager.clearSearchResults()
                }
            } catch {
                self.error = error.localizedDescription
                self.showError = true
            }
        }
    }
}

extension MediaSectionCollectionView {

    func makeUIView(context: Context) -> UICollectionView {
        let layout = makeLayout()
        let collectionView = UICollectionView(
            frame: .zero,
            collectionViewLayout: layout
        )
        collectionView.register(
            MediaPosterCell.self,
            forCellWithReuseIdentifier: MediaPosterCell.reuseIdentifier
        )
        collectionView.register(
            MediaSectionHeader.self,
            forSupplementaryViewOfKind: UICollectionView.elementKindSectionHeader,
            withReuseIdentifier: MediaSectionHeader.reuseIdentifier
        )
        collectionView.delegate = context.coordinator
        collectionView.isScrollEnabled = false
        /// helps with the safearea inset on the right
        collectionView.contentInsetAdjustmentBehavior = .never
        context.coordinator.setUp(collectionView)
        return collectionView
    }

    func updateUIView(_ uiView: UICollectionView, context: Context) {
        guard context.coordinator.sections != sections else {
            return
        }

        context.coordinator.apply(sections)
    }

    func makeCoordinator() -> Coordinator {
        Coordinator(
            sections: sections,
            showCreateCollection: $showCreateCollection,
            collectionName: $collectionName,
            collectionResultToAdd: $collectionResultToAdd,
            onResolve: resolve,
            onViewAll: onViewAll
        )
    }

    func sizeThatFits(_ proposal: ProposedViewSize, uiView: UICollectionView, context: Context) -> CGSize? {
        guard let width = proposal.width else {
            return nil
        }

        let visibleSections = sections.filter { !$0.contents.isEmpty }.count
        return CGSize(
            width: width,
            height: CGFloat(visibleSections) * (
//               image height   count per row     spacing between rows  header        top space  bottom space
                (imageHeight * CGFloat(rowCount)) + interItemSpacing + headerHeight + topInset + bottomInset
            )
        )
    }
}

extension MediaSectionCollectionView {
    private func makeLayout() -> UICollectionViewCompositionalLayout {

        /// Items are whats inside of a group
        let itemSize = NSCollectionLayoutSize(
            widthDimension: .fractionalWidth(1),
            heightDimension: .fractionalHeight(0.5)
        )
        let item = NSCollectionLayoutItem(layoutSize: itemSize)

        /// Group is each Poster That Shows Up
        let groupSize = NSCollectionLayoutSize(
            widthDimension: .absolute(110),
            heightDimension: .absolute(imageHeight * CGFloat(rowCount))
        )
        let group = NSCollectionLayoutGroup.vertical(
            layoutSize: groupSize,
            repeatingSubitem: item,
            count: rowCount
        )
        group.interItemSpacing = .fixed(interItemSpacing)

        /// Header of a section
        let headerSize = NSCollectionLayoutSize(
            widthDimension: .fractionalWidth(1),
            heightDimension: .absolute(headerHeight)
        )
        let header = NSCollectionLayoutBoundarySupplementaryItem(
            layoutSize: headerSize,
            elementKind: UICollectionView.elementKindSectionHeader,
            alignment: .top
        )

        let section = NSCollectionLayoutSection(group: group)
        section.boundarySupplementaryItems = [header]
        section.orthogonalScrollingBehavior = .continuous
        section.interGroupSpacing = 12
        section.contentInsets = .init(top: topInset, leading: leadingInset, bottom: bottomInset, trailing: trailingInset)
        section.contentInsetsReference = .none
        return UICollectionViewCompositionalLayout(section: section)
    }
}

extension MediaSectionCollectionView {
    class Coordinator: NSObject, UICollectionViewDelegate {

        private var dataSource: UICollectionViewDiffableDataSource<String, PosterID>?

        var sections: [MediaSectionCollectionSection]
        var showCreateCollection: Binding<Bool>
        var collectionName: Binding<String>
        var collectionResultToAdd: Binding<AnyMediaListItem?>

        let onResolve: (any MediaListItem, @escaping () -> Void) -> Void
        let onViewAll: (([any MediaListItem]) -> Void)

        init(
            sections: [MediaSectionCollectionSection],
            showCreateCollection: Binding<Bool>,
            collectionName: Binding<String>,
            collectionResultToAdd: Binding<AnyMediaListItem?>,
            onResolve: @escaping (any MediaListItem, @escaping () -> Void) -> Void,
            onViewAll: @escaping (([any MediaListItem]) -> Void)
        ) {
            self.sections = sections
            self.showCreateCollection = showCreateCollection
            self.collectionName = collectionName
            self.collectionResultToAdd = collectionResultToAdd
            self.onResolve = onResolve
            self.onViewAll = onViewAll
        }

        func setUp(_ collectionView: UICollectionView) {

            let dataSource = UICollectionViewDiffableDataSource<String, PosterID>(
                collectionView: collectionView
            ) { [weak self] collectionView, indexPath, _ in

                /// Creating a cell
                let cell = collectionView.dequeueReusableCell(
                    withReuseIdentifier: MediaPosterCell.reuseIdentifier,
                    for: indexPath
                ) as! MediaPosterCell

                guard let self else { return cell }

                /// Configure the cell
                cell.configure(
                    with: sections[indexPath.section].contents[indexPath.item],
                    showCreateCollection: showCreateCollection,
                    collectionName: collectionName,
                    collectionResultToAdd: collectionResultToAdd
                )

                /// Return cell
                return cell
            }

            dataSource.supplementaryViewProvider = { [weak self] collectionView, kind, indexPath in
                let header = collectionView.dequeueReusableSupplementaryView(
                    ofKind: kind,
                    withReuseIdentifier: MediaSectionHeader.reuseIdentifier,
                    for: indexPath
                ) as! MediaSectionHeader
                guard let self else { return header }

                let title = sections[indexPath.section].title
                header.configure(with: title) { [weak self] in
                    guard let self,
                          let section = sections.first(where: { $0.title == title }) else { return }
                    onViewAll(section.contents)
                }
                return header
            }

            self.dataSource = dataSource
            apply(sections)
        }

        func apply(_ newSections: [MediaSectionCollectionSection]) {
            sections = newSections

            var snapshot = NSDiffableDataSourceSnapshot<String, PosterID>()
            for section in newSections {
                snapshot.appendSections([section.title])
                snapshot.appendItems(
                    section.contents.map { PosterID(section: section.title, media: $0.mediaListItemID) },
                    toSection: section.title
                )
            }
            dataSource?.apply(snapshot, animatingDifferences: false)
        }

        func collectionView(_ collectionView: UICollectionView, didSelectItemAt indexPath: IndexPath) {
            let sectionIndex = indexPath.section
            let itemIndex = indexPath.item

            let item = self.sections[sectionIndex].contents[itemIndex]

            guard let cell = collectionView.cellForItem(at: indexPath)
                    as? MediaPosterCell else {
                return
            }

            guard !cell.vm.showingSpinner else { return }

            let vm = cell.vm

            vm.showingSpinner = true

            self.onResolve(item) {
                vm.showingSpinner = false
            }
        }
    }

}

@Observable
@MainActor
final class MediaPosterCellViewModel {
    var showingSpinner = false
}

private struct PosterSpinner: View {
    let vm: MediaPosterCellViewModel

    var body: some View {
        if vm.showingSpinner {
            ProgressView()
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .background(.black.opacity(0.1))
        }
    }
}

private final class MediaPosterCell: UICollectionViewCell {

    static let reuseIdentifier = "MediaPosterCell"
    public var vm = MediaPosterCellViewModel()

    override func prepareForReuse() {
        super.prepareForReuse()
        vm = MediaPosterCellViewModel()
    }

    func configure(
        with item: any MediaListItem,
        showCreateCollection: Binding<Bool>,
        collectionName: Binding<String>,
        collectionResultToAdd: Binding<AnyMediaListItem?>
    ) {
        // Configure the UI using the movie data
        contentConfiguration = UIHostingConfiguration {
            HomeImageView(imagePath: item.posterPath ?? item.backdropPath)
                .clipShape(.rect(cornerRadius: 10))
                .contextMenu {
                    MediaContextMenu(
                        result: AnyMediaListItem(item),
                        showCreateCollection: showCreateCollection,
                        collectionName: collectionName,
                        collectionResultToAdd: collectionResultToAdd
                    )
                }
                .overlay {
                    PosterSpinner(vm: vm)
                }

        }
        .margins(.all, 0)
    }
}

private final class MediaSectionHeader: UICollectionViewCell {
    static let reuseIdentifier = "MediaSectionHeader"

    func configure(with title: String, onViewAll: @escaping () -> Void) {
        contentConfiguration = UIHostingConfiguration {
            HStack {
                Text(title)
                    .font(.title2.bold())
                    .foregroundStyle(.yellow)

                Image(systemName: "chevron.right")
                    .foregroundStyle(.yellow.opacity(0.7))
                    .onTapGesture {
                        onViewAll()
                    }

                Spacer()
            }
        }
        .margins(.all, 0)
    }
}

#endif
