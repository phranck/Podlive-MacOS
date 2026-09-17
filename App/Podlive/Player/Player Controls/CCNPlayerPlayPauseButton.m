//
//  Created by Frank Gregor on 28/03/2017.
//  Copyright © 2017 cocoa:naut. All rights reserved.
//

#import "CCNPlayerPlayPauseButton.h"

@implementation CCNPlayerPlayPauseButton

+ (instancetype)buttonWithSize:(NSSize)buttonSize actionHandler:(CCNButtonAction)actionHandler {
    let _button = [super buttonWithSize:buttonSize actionHandler:actionHandler];
    _button.style = CCNBaseButtonStyleRound;

    return _button;
}

// The button offers what pressing it will do, so a playing stream shows a pause mark.
- (void)drawRect:(NSRect)dirtyRect {
    let playing = (self.state == NSControlStateValueOn);

    [self drawSymbolNamed:(playing ? @"pause.circle" : @"play.circle")
              description:(playing
                           ? NSLocalizedString(@"Pause", @"Player button")
                           : NSLocalizedString(@"Play", @"Player button"))];
}

@end
