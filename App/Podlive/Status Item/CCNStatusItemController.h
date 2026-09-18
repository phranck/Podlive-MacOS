//
//  Created by Frank Gregor on 18/09/2026.
//  Copyright © 2026 cocoa:naut. All rights reserved.
//

/**
 Podlive's place in the menu bar: the symbol, the number of podcasts on air beside it, and the panel
 that opens underneath.

 One of these is made at launch and kept for as long as the app runs, which is what puts the item in the
 bar. Nothing has to reach it afterwards, because everything the panel offers belongs either to the
 player, which is shared, or to the application delegate.
 */
@interface CCNStatusItemController : NSObject
@end
