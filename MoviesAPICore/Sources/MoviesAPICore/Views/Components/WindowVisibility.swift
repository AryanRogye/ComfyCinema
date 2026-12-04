//
//  WindowVisibility.swift
//  MoviesAPICore
//

#if os(macOS)

import AppKit
import SwiftUI

extension View {
    /// Reports whether this view is actually on screen at the AppKit level.
    ///
    /// On macOS, `NavigationStack` detaches the root view from its window when
    /// something is pushed but does not call `onDisappear` for it, so
    /// `onAppear`/`onDisappear` can't tell whether the root is visible. This
    /// checks the backing view instead: it counts as visible only while it is in
    /// a window, is not hidden, and the window is not fully covered.
    func onWindowVisibilityChange(_ action: @escaping (Bool) -> Void) -> some View {
        background(WindowVisibilityProbe(onChange: action))
    }
}

private struct WindowVisibilityProbe: NSViewRepresentable {
    let onChange: (Bool) -> Void

    func makeNSView(context: Context) -> ProbeView {
        let view = ProbeView()
        view.onChange = onChange
        return view
    }

    func updateNSView(_ view: ProbeView, context: Context) {
        view.onChange = onChange
    }

    static func dismantleNSView(_ view: ProbeView, coordinator: ()) {
        view.stopObserving()
        view.onChange?(false)
    }

    final class ProbeView: NSView {
        var onChange: ((Bool) -> Void)?
        private var lastReported: Bool?
        private var occlusionObserver: NSObjectProtocol?

        override func hitTest(_ point: NSPoint) -> NSView? { nil }

        override func viewDidMoveToWindow() {
            super.viewDidMoveToWindow()
            stopObserving()
            if let window {
                occlusionObserver = NotificationCenter.default.addObserver(
                    forName: NSWindow.didChangeOcclusionStateNotification,
                    object: window,
                    queue: .main
                ) { [weak self] _ in
                    MainActor.assumeIsolated { self?.reportIfChanged() }
                }
            }
            reportIfChanged()
        }

        override func viewDidHide() {
            super.viewDidHide()
            reportIfChanged()
        }

        override func viewDidUnhide() {
            super.viewDidUnhide()
            reportIfChanged()
        }

        func stopObserving() {
            if let occlusionObserver {
                NotificationCenter.default.removeObserver(occlusionObserver)
            }
            occlusionObserver = nil
        }

        private func reportIfChanged() {
            let visible = window.map {
                $0.occlusionState.contains(.visible) && !isHiddenOrHasHiddenAncestor
            } ?? false

            guard visible != lastReported else { return }
            lastReported = visible

            // These callbacks can arrive mid SwiftUI update; defer the state change.
            DispatchQueue.main.async { [weak self] in
                self?.onChange?(visible)
            }
        }

        deinit {
            if let occlusionObserver {
                NotificationCenter.default.removeObserver(occlusionObserver)
            }
        }
    }
}

#endif
