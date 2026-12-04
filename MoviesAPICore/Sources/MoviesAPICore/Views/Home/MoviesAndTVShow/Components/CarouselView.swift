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
                                subView
                                    .frame(width: size.width, height: size.height)
                                    .clipped()
                                    .backgroundExtensionEffect()
                                    .safeAreaPadding(.horizontal, movement + 10)
                                    .mask {
                                        Rectangle()
                                            .ignoresSafeArea()
                                    }
                            }
                            .id(index)
                            .frame(width: size.width, height: size.height)
                            .compositingGroup()
                            .visualEffect { [movement] content, proxy in
                                let minX = proxy.frame(
                                    in: .scrollView(axis: .horizontal)
                                ).minX

                                let movementProgress = max(
                                    min(minX / size.width, 1), -1
                                )

                                let fade = isLast ? 0 :
                                max(min(-minX / size.width, 1), 0)

                                return content
                                    .offset(x: -minX)
                                    .offset(x: movement * movementProgress)
                                    .opacity(1 - fade)
                            }
                            .zIndex(Double(-index))
                        }
                    }
                }
                .scrollTargetLayout()
            }
            .scrollPosition(id: $selectedIndex)
            .scrollTargetBehavior(.paging)
            .scrollIndicators(.hidden)
            .onScrollGeometryChange(for: CGFloat.self) {
                $0.contentOffset.x + $0.contentInsets.leading
            } action: { oldValue, newValue in
                guard size.width > 0 else { return }
                scrollProgress(max(newValue / size.width, 0))
            }
        }
    }
}
