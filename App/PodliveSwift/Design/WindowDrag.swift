//
//  Created by Frank Gregor on 23.09.26.
//  Copyright © 2026 cocoa:naut. All rights reserved.
//

import AppKit
import SwiftUI

extension View {
    /**
     Lets a drag anywhere on this view pick the window up.

     `NSWindow.isMovableByWindowBackground` asks the view under the pointer whether it minds, and a
     scroll view minds: it takes the mouse down itself and the window never hears about it. So a panel
     made of scrolling columns can only be moved by the strips between them, which is not what a window
     without a title bar to take hold of needs.

     This puts a view behind the content that does not mind. Anything on top that wants the mouse, a
     link or a button, still gets it first.
     */
    func allowsWindowDrag() -> some View {
        background(WindowDragCatcher())
    }
}

/// The view that does not mind. It draws nothing and exists for the one property below.
private struct WindowDragCatcher: NSViewRepresentable {
    func makeNSView(context: Context) -> NSView {
        DraggableBackgroundView()
    }

    func updateNSView(_ nsView: NSView, context: Context) {}
}

private final class DraggableBackgroundView: NSView {
    override var mouseDownCanMoveWindow: Bool { true }
}
