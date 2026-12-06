//
//  SwipeAction.swift
//  MoviesAPICore
//
//  Created by Aryan Rogye on 12/5/26.
//

#if os(watchOS)

import SwiftUI

struct SwipeAction: View {

    let label: String
    let timeToHold: Double
    let onFinish: () -> Void

    init(
        label: String,
        timeToHold: Double,
        onFinish: @escaping () -> Void,
    ) {
        self.label = label
        self.timeToHold = timeToHold
        self.onFinish = onFinish
        self._holdProgress = .init(initialValue: timeToHold)
    }

    let size: CGFloat = 50
    @State private var offset: CGFloat = 0

    @State private var holdTask: Task<Void, Never>?
    @State private var holdProgress: CGFloat = 0

    var body: some View {
        GeometryReader { geo in

            let minValue = -geo.size.width / 2 + size / 2
            let maxValue = geo.size.width / 2 - size / 2
            let rawProgress = offset / (maxValue - minValue)
            let progress = min(max(rawProgress / 0.4, 0), 1)
            let progressForHoldText = min(max((rawProgress - 0.6) / 0.4, 0), 1)

            ZStack {
                RoundedRectangle(cornerRadius: 32)
                    .fill(.white.opacity(0.2))
                    .frame(height: size)

                Text(label)
                    .font(
                        .system(
                            size: 13,
                            weight: .semibold,
                            design: .rounded
                        )
                    )
                    .foregroundColor(.white.opacity(0.5))
                    .frame(maxWidth: .infinity, alignment: .trailing)
                    .padding(.trailing)
                    .opacity(1 - progress)

                Text("\(Int(ceil(holdProgress))) Seconds Left")
                    .font(
                        .system(
                            size: 13,
                            weight: .semibold,
                            design: .rounded
                        )
                    )
                    .foregroundColor(.white.opacity(0.5))
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(.leading)
                    .opacity(progressForHoldText)


                Circle()
                    .fill(.yellow)
                    .frame(
                        width: size,
                        height: size
                    )
                    .offset(x: minValue + offset)
                    .gesture(
                        DragGesture()
                            .onChanged { value in
                                offset = min(
                                    max(value.translation.width, 0),
                                    maxValue - minValue
                                )
                                checkForEnd(
                                    current: minValue + offset,
                                    max: maxValue
                                )
                            }
                            .onEnded { value in
                                withAnimation(.spring) {
                                    offset = 0
                                }
                                checkForEnd(
                                    current: minValue + offset,
                                    max: maxValue
                                )
                            }
                    )
            }
        }
        .frame(height: size + 8)
    }

    private func checkForEnd(current: CGFloat, max: CGFloat) {
        if current >= max - 10 {
            startTimer()
        } else {
            holdProgress = timeToHold
            holdTask?.cancel()
            holdTask = nil
        }
    }

    private func startTimer() {
        guard holdTask == nil else { return }

        WKInterfaceDevice.current().play(.click)
        holdProgress = timeToHold

        holdTask = Task {
            let start = Date.now

            while !Task.isCancelled {
                let elapsed = Date.now.timeIntervalSince(start)

                holdProgress = max(timeToHold - elapsed, 0)

                if holdProgress <= 0 {
                    WKInterfaceDevice.current().play(.success)
                    onFinish()
                    break
                }

                try? await Task.sleep(for: .milliseconds(16))
            }
        }
    }
}

#endif
