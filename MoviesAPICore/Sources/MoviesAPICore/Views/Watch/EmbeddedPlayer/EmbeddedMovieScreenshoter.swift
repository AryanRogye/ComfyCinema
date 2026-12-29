//
//  EmbeddedMovieScreenshoter.swift
//  MoviesAPICore
//
//  Created by Aryan Rogye on 11/6/26.
//

#if os(macOS) || os(iOS)

import WebKit

final class EmbeddedMovieScreenshoter {

    var screenshotTask: Task<Void, Never>?

    public func stop() {
        screenshotTask?.cancel()
        screenshotTask = nil
    }

    public func scheduleWebViewScreenshot(webView: WKWebView, for result: KTSearchResult) {
        screenshotTask?.cancel()
        let currentWKWebView = webView
        screenshotTask = Task.detached(priority: .userInitiated) { [weak self] in
            while !Task.isCancelled {
                guard let self else { return }
                try? await Task.sleep(for: .seconds(10))
                if Task.isCancelled { return }

                Task { @MainActor in
                    await self.takeScreenshot(currentWKWebView: currentWKWebView, for: result)
                }
            }
        }
    }

    @MainActor
    private func takeScreenshot(currentWKWebView: WKWebView, for result: KTSearchResult) async {
        do {
            let value = try await currentWKWebView.callAsyncJavaScript(
                "return await window.comfyCaptureVideoFrame()",
                arguments: [:],
                in: nil,
                contentWorld: .page
            )
            guard !Task.isCancelled, let response = value as? [String: Any] else { return }

            guard response["success"] as? Bool == true,
                  let base64 = response["image"] as? String,
                  let data = Data(base64Encoded: base64),
                  let image = SystemImage(data: data) else {
                print("CAPTURE FAILED:", response["code"] ?? "unknown", response["error"] ?? "")
                return
            }

            // Never replace a good screenshot with a black one.
            guard !image.isImageMostlyBlack() else { return }

            try ContentImageStore.store(
                data: data,
                forID: result.id,
                mediaType: result.mediaType
            )
        } catch {
            print("CAPTURE ERROR:", error)
        }
    }
}

#endif
