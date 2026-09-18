//
//  Created by Frank Gregor on 04/04/2017.
//  Copyright © 2017 cocoa:naut. All rights reserved.
//

@class LWPlayerVolumeSlider;

typedef void (^LWPlayerVolumeSliderAction)(LWPlayerVolumeSlider *slider);

@interface LWPlayerVolumeSlider : NSSlider

@property (nonatomic, copy) LWPlayerVolumeSliderAction actionHandler;

@property (nonatomic, strong) NSColor *trackColor;
@property (nonatomic, strong) NSColor *filledTrackColor;

@end

FOUNDATION_EXPORT NSString *const LWPlayerVolumeSliderActionNotification;                  // notification object is the LWPlayerVolumeSlider instance, userInfo dictionary is nil
