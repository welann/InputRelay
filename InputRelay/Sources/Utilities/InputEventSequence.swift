import CoreGraphics
import Foundation

/// Keep whole press/release sequences ordered off the input/UI thread.
/// A serial queue also prevents overlapping shortcuts from releasing each other's modifiers.
enum InputEventSequence {
    private static let queue = DispatchQueue(label: "InputRelay.event-sequences", qos: .userInteractive)

    static func finishBeforeTermination() {
        queue.sync {}
    }

    static func post(_ events: [CGEvent], pauseBefore: Int, delay: TimeInterval = 0.01,
                     emit: ((CGEvent) -> Void)? = nil) {
        let deliver = emit ?? EventDestination.current().send
        queue.async(execute: DispatchWorkItem {
            for (index, event) in events.enumerated() {
                if index == pauseBefore { Thread.sleep(forTimeInterval: delay) }
                deliver(event)
            }
        })
    }
}
