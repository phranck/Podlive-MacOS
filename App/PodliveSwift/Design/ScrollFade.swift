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

     The fade grows with the scroll rather than being switched on by it. At the top of a list the edge
     is hard, which is what says there is nothing above; one point in, the fade is one point deep, and
     by the time the length below is reached it is at its full depth. Nothing is animated, so nothing
     can arrive late, and there is no moment where a fade appears all at once.
     */
    func fadingScrollEdges(length: CGFloat = AboutMetrics.scrollFadeLength) -> some View {
        modifier(FadingScrollEdges(length: length))
    }
}

/// How deep the fade is at each edge, in points.
private struct ScrollFadeDepth: Equatable {
    var above: CGFloat = 0
    var below: CGFloat = 0
}

private struct FadingScrollEdges: ViewModifier {
    let length: CGFloat

    @State private var depth = ScrollFadeDepth()

    func body(content: Content) -> some View {
        content
            .onScrollGeometryChange(for: ScrollFadeDepth.self) { geometry in
                ScrollFadeDepth(above: min(max(geometry.visibleRect.minY, 0), length),
                                below: min(max(geometry.contentSize.height - geometry.visibleRect.maxY, 0), length))
            } action: { _, newDepth in
                depth = newDepth
            }
            .mask {
                ScrollFadeMask(depth: depth)
            }
    }
}

/// Opaque through the middle and falling away at each end by however deep that end's fade has grown.
private struct ScrollFadeMask: View {
    let depth: ScrollFadeDepth

    var body: some View {
        VStack(spacing: 0) {
            LinearGradient(colors: [.clear, .black], startPoint: .top, endPoint: .bottom)
                .frame(height: depth.above)

            Color.black

            LinearGradient(colors: [.black, .clear], startPoint: .top, endPoint: .bottom)
                .frame(height: depth.below)
        }
    }
}
