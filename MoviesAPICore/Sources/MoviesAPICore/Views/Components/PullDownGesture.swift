//
//  PullDownGesture.swift
//  MoviesAPICore
//
//  Created by Aryan Rogye on 12/9/26.
//

#if os(iOS)

import SwiftUI

extension View {
    @ContentBuilder
    func pullDownGesture(
        allowOverScroll: Bool = true,
        result: @escaping (_ state: UIGestureRecognizer.State, _ translation: CGPoint, _ velocity: CGPoint) -> ()
    ) -> some View {
        self
            .gesture(
                CustomGesture(allowsOverScroll: allowOverScroll) { gesture in
                    let translation = gesture.translation(in: gesture.view)
                    let velocity = gesture.velocity(in: gesture.view)
                    let state = gesture.state
                    result(state, translation, velocity)
                }
            )
    }
}

fileprivate struct CustomGesture: UIGestureRecognizerRepresentable {

    var allowsOverScroll: Bool
    var handle: (UIPanGestureRecognizer) -> ()

    func makeUIGestureRecognizer(context: Context) -> UIPanGestureRecognizer {
        let gesture = UIPanGestureRecognizer()
        gesture.delegate = context.coordinator
        gesture.maximumNumberOfTouches = 1
        return gesture
    }

    func updateUIGestureRecognizer(_ recognizer: UIPanGestureRecognizer, context: Context) {

    }

    func handleUIGestureRecognizerAction(_ recognizer: UIPanGestureRecognizer, context: Context) {
        handle(recognizer)
    }

    func makeCoordinator(converter: CoordinateSpaceConverter) -> Coordinator {
        Coordinator(parent: self)
    }

    class Coordinator: NSObject, UIGestureRecognizerDelegate {
        var parent: CustomGesture

        init(parent: CustomGesture) {
            self.parent = parent
        }

        func gestureRecognizerShouldBegin(_ gestureRecognizer: UIGestureRecognizer) -> Bool {
            if let panGesture = gestureRecognizer as? UIPanGestureRecognizer {
                let velocity = panGesture.velocity(in: panGesture.view)
                let isVerticalSwipe = abs(velocity.y) > abs(velocity.x)
                return isVerticalSwipe && velocity.y > 0
            }
            return false
        }

        func gestureRecognizer(_ gestureRecognizer: UIGestureRecognizer, shouldBeRequiredToFailBy otherGestureRecognizer: UIGestureRecognizer) -> Bool {
            if parent.allowsOverScroll { return false }

            if let scrollView = otherGestureRecognizer.view as? UIScrollView {
                return atTop(scrollView)
            }

            return false
        }

        func gestureRecognizer(_ gestureRecognizer: UIGestureRecognizer, shouldRecognizeSimultaneouslyWith otherGestureRecognizer: UIGestureRecognizer) -> Bool {
            guard parent.allowsOverScroll, let scrollView = otherGestureRecognizer.view as? UIScrollView,
                  otherGestureRecognizer == scrollView.panGestureRecognizer
            else { return false }

            return atTop(scrollView)
        }

        private func atTop(_ scrollView: UIScrollView) -> Bool {
            scrollView.contentOffset.y + scrollView.adjustedContentInset.top <= 0
        }
    }
}

#endif
