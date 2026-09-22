//
//  Created by Frank Gregor on 23.09.26.
//  Copyright © 2026 cocoa:naut. All rights reserved.
//

import SwiftUI

extension View {
    /**
     Fades this scrolling view out at whichever edge has more content beyond it.

     Apply to the `ScrollView` itself rather than to its content, because what is faded is the window
     onto the content and not the content itself.

     The fade appears only where there is something to scroll to. At the top of a list the top edge is
     hard, which is what says there is nothing above; the moment it moves, the edge softens. A fade at
     both ends at all times would say the opposite and would dim the first line for no reason.
     */
    func fadingScrollEdges(length: CGFloat = AboutMetrics.scrollFadeLength) -> some View {
        modifier(FadingScrollEdges(length: length))
    }
}

/// Which edges of a scrolling view have content beyond them.
private struct ScrollOverflow: Equatable {
    let above: Bool
    let below: Bool

    init(_ geometry: ScrollGeometry) {
        // A hair of slack, because a view scrolled to its end lands on the boundary rather than
        // exactly at it and would otherwise flicker its fade on and off.
        let slack: CGFloat = 1

        above = geometry.visibleRect.minY > slack
        below = geometry.visibleRect.maxY < geometry.contentSize.height - slack
    }
}

private struct FadingScrollEdges: ViewModifier {
    let length: CGFloat

    @State private var overflow = ScrollOverflow(above: false, below: false)

    func body(content: Content) -> some View {
        content
            .onScrollGeometryChange(for: ScrollOverflow.self) { geometry in
                ScrollOverflow(geometry)
            } action: { _, newOverflow in
                overflow = newOverflow
            }
            .mask {
                ScrollFadeMask(length: length, overflow: overflow)
            }
            .animation(.easeOut(duration: AboutMetrics.scrollFadeDuration), value: overflow)
    }
}

/// Opaque through the middle and falling away at whichever end has more to show.
private struct ScrollFadeMask: View {
    let length: CGFloat
    let overflow: ScrollOverflow

    var body: some View {
        VStack(spacing: 0) {
            LinearGradient(colors: [.clear, .black], startPoint: .top, endPoint: .bottom)
                .frame(height: overflow.above ? length : 0)

            Color.black

            LinearGradient(colors: [.black, .clear], startPoint: .top, endPoint: .bottom)
                .frame(height: overflow.below ? length : 0)
        }
    }
}

private extension ScrollOverflow {
    init(above: Bool, below: Bool) {
        self.above = above
        self.below = below
    }
}
