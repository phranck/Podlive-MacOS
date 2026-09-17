//
//  Created by Nacho Soto on 8/6/12.
//  Copyright (c) 2012 Nacho Soto. All rights reserved.
//

#import "NSBKeyframeAnimation.h"

@interface NSBKeyframeAnimation () <CAAnimationDelegate>
@end

@implementation NSBKeyframeAnimation

- (id)initWithKeyPath:(NSString *)keypath
             duration:(NSTimeInterval)duration
           startValue:(double)startValue
             endValue:(double)endValue
             function:(NSBKeyframeAnimationFunction)function
{
    if ((self = [super init]))
    {
        self.keyPath = keypath;
        self.duration = duration;
        self.values = [NSBKeyframeAnimation valuesForFunction:function startValue:startValue endValue:endValue duration:duration];

        // we're already generating values at 60fps
        self.calculationMode = kCAAnimationLinear;
    }
    
    return self;
}

+ (id)animationWithKeyPath:(NSString *)keypath
                  duration:(NSTimeInterval)duration
                startValue:(double)startValue
                  endValue:(double)endValue
                  function:(NSBKeyframeAnimationFunction)function
{
    return [[self alloc] initWithKeyPath:keypath duration:duration startValue:startValue endValue:endValue function:function];
}

#pragma mark -

+ (NSArray *)valuesForFunction:(NSBKeyframeAnimationFunction)function
                    startValue:(double)startValue
                      endValue:(double)endValue
                      duration:(NSTimeInterval)duration
{
    NSUInteger steps = (NSUInteger)ceil(kNSBKeyframeAnimationFPS * duration) + 2;

    NSMutableArray *valueArray = [NSMutableArray arrayWithCapacity:steps];

    const double increment = 1.0 / (double)(steps - 1);

    double progress = 0.0,
           v = 0.0,
           value = 0.0;

    for (NSUInteger step = 0; step < steps; step++)
    {
        // The easing functions work in milliseconds and normalise to a 0 to 1 range, so the caller's
        // own start and end values are applied afterwards.
        v = function(duration * progress * 1000, 0, 1, duration * 1000);
        value = startValue + v * (endValue - startValue);

        [valueArray addObject:[NSNumber numberWithDouble:value]];

        progress += increment;
    }

    return [NSArray arrayWithArray:valueArray];
}

#pragma mark -

- (void)setCompletionBlock:(NSBKeyframeAnimationCompletionBlock)completionBlock
{
    if (_completionBlock != completionBlock)
    {
        _completionBlock = completionBlock;
        
        self.delegate = self;
    }
}

- (void)animationDidStop:(CAAnimation *)anim finished:(BOOL)finished
{
    if (self.completionBlock != nil)
    {
        self.completionBlock(finished);
        self.completionBlock = nil;
    }
}

@end
