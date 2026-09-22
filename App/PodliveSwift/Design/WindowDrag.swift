//
//  Created by Frank Gregor on 23.09.26.
//  Copyright © 2026 cocoa:naut. All rights reserved.
//

import AppKit
import SwiftUI

extension View {
    /**
     Lets a drag anywhere on this view pick the window up.

     `NSWindow.isMovableByWindowBackground` is the ordinary way to do this and it does not reach here.
     It asks the view under the pointer whether it gives the mouse up, and inside a scroll view the
     answer is no whatever sits behind the content, so a panel made of scrolling columns could only be
     moved by the strips between them.

     So the window is moved here instead. The gesture is simultaneous, which leaves clicks and scrolls
     to whatever is under it, and it starts only after a couple of points of movement, so a click on a
     link stays a click.

     The window is followed by the pointer's position on screen rather than by the gesture's own
     translation. Translation is measured inside the window, and a window that is moving underneath the
     pointer makes that measurement chase itself.
     */
    func movesWindowOnDrag() -> some View {
        modifier(WindowDragging())
    }
}

private struct WindowDragging: ViewModifier {
    /// Where the pointer was on screen when the drag began, and where the window was.
    @State private var start: (pointer: CGPoint, origin: CGPoint)?

    @State private var window: NSWindow?

    func body(content: Content) -> some View {
        content
            .background(WindowReader { window = $0 })
            .simultaneousGesture(
                DragGesture(minimumDistance: WindowDragging.slack)
                    .onChanged { _ in followThePointer() }
                    .onEnded { _ in start = nil }
            )
    }
}

private extension WindowDragging {
    /// Far enough that a click on a link is still a click.
    static let slack: CGFloat = 3

    func followThePointer() {
        guard let window else { return }

        let pointer = NSEvent.mouseLocation
        let begin = start ?? (pointer, window.frame.origin)
        if start == nil {
            start = begin
        }

        window.setFrameOrigin(CGPoint(x: begin.origin.x + (pointer.x - begin.pointer.x),
                                      y: begin.origin.y + (pointer.y - begin.pointer.y)))
    }
}

/// Hands back the window this view lands in, which is the only way a SwiftUI view reaches one.
private struct WindowReader: NSViewRepresentable {
    let found: (NSWindow?) -> Void

    func makeNSView(context: Context) -> NSView {
        NSView()
    }

    func updateNSView(_ nsView: NSView, context: Context) {
        // On the next turn of the run loop, because a view has no window whilst it is being made.
        DispatchQueue.main.async {
            found(nsView.window)
        }
    }
}
