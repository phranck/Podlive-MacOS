//
//  Created by Frank Gregor on 21.09.26.
//  Copyright © 2026 cocoa:naut. All rights reserved.
//

#import "LWPlayerAirPlayControl.h"
#import "LWPlayerAirPlayPopoverController.h"
#import "LWAirPlayReceiver.h"

// A circle symbol, like the buttons beside it. Filled whilst the audio is at a speaker, so the row
// says that it has gone somewhere without the popover being open. Which speaker is the popover's
// business, and a name in the row would be a second answer to keep in step.
static NSString *const kLWPlayerAirPlaySymbolName = @"airplay.audio.circle";
static NSString *const kLWPlayerAirPlayPlayingSymbolName = @"airplay.audio.circle.fill";

@interface LWPlayerAirPlayControl ()
// Built when it is first asked for. A popover that is never opened costs nothing, and this one costs
// a browse of the network whilst it is open.
@property (nonatomic, strong) NSPopover *popover;
@property (nonatomic, strong) LWPlayerAirPlayPopoverController *popoverController;
@end

@implementation LWPlayerAirPlayControl

+ (instancetype)buttonWithSize:(NSSize)buttonSize actionHandler:(LWButtonAction)actionHandler {
    let button = (LWPlayerAirPlayControl *)[super buttonWithSize:buttonSize actionHandler:nil];
    button.style = LWBaseButtonStyleRound;

    // The click always does the same thing, so the button brings its own action rather than taking
    // one. Weakly held, because the button owns the block that would otherwise own it back.
    @weakify(button);
    button.actionHandler = ^(__kindof LWBaseButton *sender) {
        @strongify(button);
        [button togglePopover];
    };

    return button;
}

// MARK: - Custom Accessors

- (void)setChosenReceiver:(LWAirPlayReceiver *)chosenReceiver {
    _chosenReceiver = chosenReceiver;

    self.popoverController.chosenReceiver = chosenReceiver;
    self.needsDisplay = YES;
}

// MARK: - Popover

- (void)togglePopover {
    if (self.popover.isShown) {
        [self.popover close];
        return;
    }

    [self showPopover];
}

- (void)showPopover {
    if (!self.popover) {
        _popoverController = LWPlayerAirPlayPopoverController.new;

        @weakify(self);
        _popoverController.receiverChangeHandler = ^(LWAirPlayReceiver *receiver) {
            @strongify(self);
            self->_chosenReceiver = receiver;
            self.needsDisplay = YES;

            if (self.receiverChangeHandler) {
                self.receiverChangeHandler(receiver);
            }
        };

        _popover = NSPopover.new;
        _popover.contentViewController = _popoverController;
        // Transient, so it closes the way a popover closes: by clicking elsewhere or pressing escape.
        _popover.behavior = NSPopoverBehaviorTransient;
    }

    self.popoverController.chosenReceiver = self.chosenReceiver;

    // Above the button. AppKit's coordinate system is not flipped, so the maximum-y edge is the top
    // one, and NSPopover moves itself to another edge when there is not enough room on this one.
    [self.popover showRelativeToRect:self.bounds ofView:self preferredEdge:NSMaxYEdge];
}

// MARK: - Drawing

- (void)drawRect:(NSRect)dirtyRect {
    let symbolName = self.chosenReceiver ? kLWPlayerAirPlayPlayingSymbolName : kLWPlayerAirPlaySymbolName;

    [self drawSymbolNamed:symbolName description:NSLocalizedString(@"AirPlay", @"Player button")];
}

@end
