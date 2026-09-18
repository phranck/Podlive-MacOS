//
//  Created by Frank Gregor on 18/09/2026.
//  Copyright © 2026 cocoa:naut. All rights reserved.
//

#import "CCNSpectrumView.h"

// The gap between two bars, as a share of what one bar gets. A tenth reads as a row of bars rather than
// as a solid block, without any of them becoming a hair.
static const CGFloat kBarSpacingShare = 0.1;

// The narrowest room a bar is given before the row starts showing fewer of them. Sixteen bands in the
// width the player bar has come to six points each; in the strip beside the mini player they would come
// to three, which reads as a texture rather than as a row of bars.
static const CGFloat kMinimumBarSlot = 6.0;

// What a silent band still shows, in points, so the row stays a row rather than disappearing between
// two beats.
static const CGFloat kRestingHeight = 2.0;

// How far a peak mark sinks per second once nothing holds it up, as a share of the height. Slow enough
// that the mark still hangs over the beat that put it there when the eye goes looking for it.
static const CGFloat kPeakFallPerSecond = 0.5;

// How thick a peak mark is. The same as a bar at rest, so the two read as the same kind of thing.
static const CGFloat kPeakMarkHeight = 2.0;

// How far a mark has to stand clear of its own bar before it is drawn at all. Without this it rides on
// the bar whilst the band is rising and reads as a thickened top edge.
static const CGFloat kPeakMarkClearance = 1.5;

// The bars carry the reading and the marks sit above them, so the marks are the firmer of the two.
static const CGFloat kBarOpacity = 0.7;
static const CGFloat kPeakMarkOpacity = 0.95;

@interface CCNSpectrumView ()
@property (nonatomic, strong) NSMutableArray<NSNumber *> *peaks;
@property (nonatomic, assign) NSTimeInterval lastPeakUpdate;
@end

@implementation CCNSpectrumView

- (void)setTintColor:(NSColor *)tintColor {
    _tintColor = tintColor;

    [self setNeedsDisplay:YES];
}

- (void)setBarWidth:(CGFloat)barWidth {
    _barWidth = barWidth;

    [self setNeedsDisplay:YES];
}

- (void)setBands:(NSArray<NSNumber *> *)bands {
    _bands = [bands copy];

    [self updatePeaks];
    [self setNeedsDisplay:YES];
}

// MARK: - NSView

// Decoration, so a click goes to whatever lies under it.
- (NSView *)hitTest:(NSPoint)point {
    return nil;
}

- (void)drawRect:(NSRect)dirtyRect {
    let bands = [self bandsThatFit];
    let count = bands.count;
    if (count == 0) {
        return;
    }

    let slot = NSWidth(self.bounds) / count;

    // A bar of its own width stands in the middle of its slot, so the row keeps its spread whilst the
    // bars themselves are as thin as they were asked to be.
    let width = (self.barWidth > 0.0 ? MIN(self.barWidth, slot) : slot * (1.0 - kBarSpacingShare));
    let radius = width / 2;
    let height = NSHeight(self.bounds);

    let ink = (self.tintColor ?: NSColor.controlTextColor);
    let barColor = [ink colorWithAlphaComponent:kBarOpacity];
    let markColor = [ink colorWithAlphaComponent:kPeakMarkOpacity];

    for (NSUInteger index = 0; index < count; index++) {
        let left = NSMinX(self.bounds) + (index * slot) + ((slot - width) / 2);
        let level = MIN(MAX(bands[index].doubleValue, 0.0), 1.0);
        let barHeight = MAX(level * height, kRestingHeight);

        // Rounded by half its width, so a bar at rest is a dot rather than a sliver.
        [barColor setFill];
        let bar = NSMakeRect(left, NSMinY(self.bounds), width, barHeight);
        [[NSBezierPath bezierPathWithRoundedRect:bar xRadius:radius yRadius:MIN(radius, barHeight / 2)] fill];

        let peak = (index < self.peaks.count ? self.peaks[index].doubleValue : 0.0);
        let markBottom = MIN(peak * height, height - kPeakMarkHeight);
        if (markBottom < barHeight + kPeakMarkClearance) {
            continue;
        }

        [markColor setFill];
        let mark = NSMakeRect(left, NSMinY(self.bounds) + markBottom, width, kPeakMarkHeight);
        [[NSBezierPath bezierPathWithRoundedRect:mark xRadius:radius yRadius:kPeakMarkHeight / 2] fill];
    }
}

// MARK: - Private

/**
 The readings this row has room to draw, which is all of them wherever there is room.

 Where there is not, neighbouring bands are taken together and the loudest of each group is drawn. The
 loudest rather than their average, because a beat that stands in one band is exactly what the row is
 watched for and averaging is what would flatten it away.

 @return One figure per bar, from low to high.
 */
- (NSArray<NSNumber *> *)bandsThatFit {
    let room = (NSUInteger)floor(NSWidth(self.bounds) / kMinimumBarSlot);
    if (room == 0 || self.bands.count <= room) {
        return self.bands;
    }

    let drawn = [NSMutableArray arrayWithCapacity:room];
    for (NSUInteger index = 0; index < room; index++) {
        let from = (index * self.bands.count) / room;
        let upTo = MAX(((index + 1) * self.bands.count) / room, from + 1);

        var loudest = 0.0;
        for (NSUInteger band = from; band < upTo && band < self.bands.count; band++) {
            loudest = MAX(loudest, self.bands[band].doubleValue);
        }

        [drawn addObject:@(loudest)];
    }

    return drawn;
}

// How long a mark hangs is a matter of what reads well rather than of what the sound is doing, so it is
// worked out here and not where the levels are measured. The fall goes by the clock rather than by the
// reading, because how often readings arrive follows from the size of the buffer the audio engine hands
// over, which is nothing to do with how a falling mark should look.
- (void)updatePeaks {
    let now = NSDate.timeIntervalSinceReferenceDate;
    let elapsed = (self.lastPeakUpdate > 0.0 ? now - self.lastPeakUpdate : 0.0);
    self.lastPeakUpdate = now;

    // Held against what is drawn rather than against what arrives, because a row showing eight bars of
    // sixteen readings has eight marks to let fall.
    let bands = [self bandsThatFit];

    if (self.peaks.count != bands.count) {
        self.peaks = [NSMutableArray arrayWithCapacity:bands.count];
        for (NSUInteger index = 0; index < bands.count; index++) {
            [self.peaks addObject:@(0.0)];
        }
    }

    let fall = kPeakFallPerSecond * elapsed;
    for (NSUInteger index = 0; index < bands.count; index++) {
        let level = MIN(MAX(bands[index].doubleValue, 0.0), 1.0);
        self.peaks[index] = @(MAX(level, self.peaks[index].doubleValue - fall));
    }
}

@end
