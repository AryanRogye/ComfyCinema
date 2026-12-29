//
//  CaptureVideoFrame.js
//  MoviesAPICore
//
//  Inject into EVERY frame (forMainFrameOnly: false), in the .page world.
//  Call from the main frame: `return await window.comfyCaptureVideoFrame()`
//
//  Success: { success: true, image, width, height, paused, ended, currentTime, duration }
//           `image` is a base64 JPEG without the "data:" prefix.
//  Failure: { success: false, code, error }
//           `code` is "noVideo", "notReady", "blocked" or "failed".
//

(() => {
    if (window.comfyCaptureVideoFrame) return;

    const REQUEST = "__comfyCaptureRequest";
    const REPLY = "__comfyCaptureReply";
    const noVideo = { success: false, code: "noVideo", error: "No video found in any frame" };

    function findVideo() {
        const length = video => Number.isFinite(video.duration) ? video.duration : 0;

        // Prefer a playing video, then the longest one, so ads and previews lose.
        return [...document.querySelectorAll("video")].sort((a, b) =>
            Number(a.paused) - Number(b.paused) || length(b) - length(a)
        )[0];
    }

    function captureLocal(maxWidth, quality) {
        const video = findVideo();
        if (!video) return noVideo;

        if (video.readyState < HTMLMediaElement.HAVE_CURRENT_DATA || !video.videoWidth) {
            return { success: false, code: "notReady", error: "Video has no frame to capture yet" };
        }

        try {
            const scale = Math.min(1, maxWidth / video.videoWidth);
            const canvas = document.createElement("canvas");
            canvas.width = Math.max(1, Math.round(video.videoWidth * scale));
            canvas.height = Math.max(1, Math.round(video.videoHeight * scale));
            canvas.getContext("2d").drawImage(video, 0, 0, canvas.width, canvas.height);

            return {
                success: true,
                // Throws SecurityError when the video comes from another origin without CORS.
                image: canvas.toDataURL("image/jpeg", quality).split(",")[1],
                width: canvas.width,
                height: canvas.height,
                paused: video.paused,
                ended: video.ended,
                currentTime: video.currentTime,
                duration: Number.isFinite(video.duration) ? video.duration : null
            };
        } catch (error) {
            return {
                success: false,
                code: error?.name === "SecurityError" ? "blocked" : "failed",
                error: String(error?.message || error)
            };
        }
    }

    // A playing capture wins, then the longest video, then the most useful error.
    function rank(result) {
        if (!result.success) return result.code === "noVideo" ? 0 : 1;
        return (result.paused ? 2 : 3) + (result.duration ?? 0) / 1e9;
    }

    // The player usually lives in a cross-origin iframe, so ask nested frames too.
    function capture(maxWidth, quality, timeout) {
        return new Promise(resolve => {
            const id = `${Date.now()}-${Math.random()}`;
            const waiting = new Set(
                [...document.querySelectorAll("iframe")]
                    .map(frame => frame.contentWindow)
                    .filter(Boolean)
            );
            let best = captureLocal(maxWidth, quality);

            const finish = () => {
                clearTimeout(timer);
                window.removeEventListener("message", onReply);
                resolve(best);
            };

            const onReply = event => {
                const data = event.data;
                if (!data?.[REPLY] || data.id !== id || !data.result) return;
                if (!waiting.delete(event.source)) return;

                if (rank(data.result) > rank(best)) best = data.result;
                if (waiting.size === 0) finish();
            };

            // Frames without this script never reply, so do not wait forever.
            const timer = setTimeout(finish, timeout);
            window.addEventListener("message", onReply);

            for (const frame of waiting) {
                frame.postMessage(
                    // Nested frames get less time so they answer before we give up.
                    { [REQUEST]: true, id, maxWidth, quality, timeout: timeout * 0.8 },
                    "*"
                );
            }

            if (waiting.size === 0) finish();
        });
    }

    window.addEventListener("message", async event => {
        const data = event.data;
        // Only the frame that embeds us may ask for a capture.
        if (!data?.[REQUEST] || window === window.top || event.source !== window.parent) return;

        const result = await capture(data.maxWidth, data.quality, data.timeout);
        window.parent.postMessage({ [REPLY]: true, id: data.id, result }, "*");
    });

    window.comfyCaptureVideoFrame = function (maxWidth = 1280, quality = 0.85) {
        return capture(maxWidth, quality, 2000);
    };
})();
