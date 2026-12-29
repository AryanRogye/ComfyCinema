//
//  UIImage+isImageMostlyBlack.swift
//  MoviesAPICore
//
//  Created by Aryan Rogye on 12/28/26.
//

#if os(macOS) || os(iOS)
import CoreGraphics

#if os(iOS)
import UIKit

extension UIImage {
    func isImageMostlyBlack() -> Bool {
        guard let cgImage else { return false }
        return cgImage.isMostlyBlack()
    }
}

#elseif os(macOS)
import AppKit

extension NSImage {
    func isImageMostlyBlack() -> Bool {
        guard let cgImage = cgImage(
            forProposedRect: nil,
            context: nil,
            hints: nil
        ) else { return false }

        return cgImage.isMostlyBlack()
    }
}
#endif

private extension CGImage {
    func isMostlyBlack(
        threshold: UInt8 = 5,
        requiredRatio: Double = 0.80
    ) -> Bool {
        let width = 64
        let height = 64
        let totalPixels = width * height

        guard let context = CGContext(
            data: nil,
            width: width,
            height: height,
            bitsPerComponent: 8,
            bytesPerRow: width * 4,
            space: CGColorSpaceCreateDeviceRGB(),
            bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
            | CGBitmapInfo.byteOrder32Big.rawValue
        ) else { return false }

        let rect = CGRect(x: 0, y: 0, width: width, height: height)

        // Prevent transparent pixels from counting as black.
        context.setFillColor(gray: 1, alpha: 1)
        context.fill(rect)

        context.interpolationQuality = .low
        context.draw(self, in: rect)

        guard let pixels = context.data?
            .assumingMemoryBound(to: UInt8.self)
                else { return false }

        var blackPixels = 0

        for i in stride(from: 0, to: totalPixels * 4, by: 4) {
            let r = pixels[i]
            let g = pixels[i + 1]
            let b = pixels[i + 2]

            if r <= threshold && g <= threshold && b <= threshold {
                blackPixels += 1
            }
        }

        return Double(blackPixels) / Double(totalPixels) >= requiredRatio
    }
}
#endif
