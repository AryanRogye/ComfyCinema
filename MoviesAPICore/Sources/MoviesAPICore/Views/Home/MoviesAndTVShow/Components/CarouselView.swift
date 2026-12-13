//
//  CarouselView.swift
//  MoviesAPICore
//
//  Created by Aryan Rogye on 11/4/26.
//

import SwiftUI

struct CarouselView<Content: View>: View {

    @Binding var selectedIndex: Int?
    @ViewBuilder var content: Content
    var scrollProgress: (CGFloat) -> ()

    var movement: CGFloat = 60

    var body: some View {
        GeometryReader { geometry in
            let size = geometry.size
            ScrollView(.horizontal) {
                LazyHStack(spacing: 0) {
                    Group(subviews: content) { collection in
                        ForEach(collection.indices, id: \.self) { index in
                            let subView = collection[index]
                            let isLast = index == collection.count - 1

                            ZStack {
                                /// Render the page wider than the screen by `movement` on
                                /// each side, and do the parallax shift *inside* the clip.
                                /// The page always fills edge to edge; nothing is inset or
                                /// left for a mirrored blur to fill (that's what made the
                                /// image look like a faded strip on narrow screens).
                                subView
                                    .frame(width: size.width + movement * 2, height: size.height)
                                    .visualEffect { [movement] content, proxy in
                                        /// Layout frame of the oversized view starts `movement` left of the page.
                                        let pageMinX = proxy.frame(
                                            in: .scrollView(axis: .horizontal)
                                        ).minX + movement

                                        let movementProgress = max(
                                            min(pageMinX / size.width, 1), -1
                                        )

                                        return content
                                            .offset(x: movement * movementProgress)
                                    }
                            }
                            .frame(width: size.width, height: size.height)
                            .clipped()
                            /// Only fills real safe areas now (status bar, Duo sidebar).
                            .backgroundExtensionEffect()
                            .mask {
                                Rectangle()
                                    .ignoresSafeArea()
                            }
                            .id(index)
                            .compositingGroup()
                            .visualEffect { content, proxy in
                                let minX = proxy.frame(
                                    in: .scrollView(axis: .horizontal)
                                ).minX

                                let fade = isLast ? 0 :
                                max(min(-minX / size.width, 1), 0)

                                return content
                                    .offset(x: -minX)
                                    .opacity(1 - fade)
                            }
                            .zIndex(Double(-index))
                        }
                    }
                }
                .scrollTargetLayout()
            }
            .scrollPosition(id: $selectedIndex)
            /// Snap to the real page frames, not to multiples of the width.
            /// After a width change (Duo hinge, sidebar appearing) the LazyHStack
            /// keeps stale size estimates, so `.paging` lands a few points off a
            /// page and the fade lets the neighbouring image bleed through.
            .scrollTargetBehavior(.viewAligned(limitBehavior: .always))
            .scrollIndicators(.hidden)
            .onScrollGeometryChange(for: CGFloat.self) {
                $0.contentOffset.x + $0.contentInsets.leading
            } action: { oldValue, newValue in
                guard size.width > 0 else { return }
                scrollProgress(max(newValue / size.width, 0))
            }
        }
        /// Let the pages run under the Duo / iPad sidebar instead of stopping at it.
        /// (The scroll view clips to its own bounds, so nothing drawn past them shows.)
        .ignoresSafeArea(edges: .horizontal)
    }
}
