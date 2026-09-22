//
//  Created by Frank Gregor on 22.09.26.
//  Copyright © 2026 cocoa:naut. All rights reserved.
//

import SwiftUI

/// The line that names a block on either page, with the hairline that separates it from what came
/// before it.
struct AboutSectionHeading: View {
    let title: LocalizedStringKey

    var body: some View {
        VStack(alignment: .leading, spacing: AboutMetrics.gapTight) {
            Text(title)
                .font(.podliveBold(AboutMetrics.captionSize))
                .foregroundStyle(AboutPalette.secondaryText)

            Rectangle()
                .fill(AboutPalette.separator)
                .frame(height: AboutMetrics.separatorHeight)
        }
    }
}
