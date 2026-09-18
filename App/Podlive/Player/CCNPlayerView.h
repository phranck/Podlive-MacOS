//
//  Created by Frank Gregor on 15/03/2017.
//  Copyright © 2017 cocoa:naut. All rights reserved.
//

@class CCNPlayerPlayPauseButton;
@class CCNPlayerStopButton;
@class CCNPlayerVolumeControl;

@class CCNSpectrumView;

@interface CCNPlayerView : NSView

@property (nonatomic, readonly) CCNSpectrumView *spectrumView;
@property (nonatomic, readonly) CCNPlayerPlayPauseButton *playPauseButton;
@property (nonatomic, readonly) CCNPlayerStopButton *stopButton;
@property (nonatomic, readonly) CCNPlayerVolumeControl *volumeControl;
@property (nonatomic, readonly) NSTextField *timeTextField;
@property (nonatomic, readonly) NSTextField *listenerTextField;

/**
 Shows or hides the analyser, and gives the title the room that leaves.

 Asked for here rather than by hiding the view, because how much room the title has follows from it.

 @param visible Whether the analyser is being shown.
 */
- (void)setSpectrumVisible:(BOOL)visible;

@end
