//
//  Created by Nacho Soto on 8/12/12.
//  Copyright (c) 2012 Nacho Soto. All rights reserved.
//

#import "NSBKeyframeAnimation+Animations.h"

@implementation NSBKeyframeAnimation (Animations)

+ (NSArray *)calculatePositionValuesForFunction:(NSBAnimationType)animationType startValue:(CGFloat)startValue endValue:(CGFloat)endValue withDuration:(CGFloat)duration {
    NSBKeyframeAnimationFunction function = [NSBKeyframeAnimation animationFunctionForType:animationType];
    return [NSBKeyframeAnimation valuesForFunction:function startValue:startValue endValue:endValue duration:duration];
}

+ (NSBKeyframeAnimationFunction)animationFunctionForType:(NSBAnimationType)animationType {
    switch (animationType) {
        case AnimationTypeEaseInQuad:
            return NSBKeyframeAnimationFunctionEaseInQuad;
        case AnimationTypeEaseOutQuad:
            return NSBKeyframeAnimationFunctionEaseOutQuad;
        case AnimationTypeEaseInOutQuad:
            return NSBKeyframeAnimationFunctionEaseInOutQuad;
        case AnimationTypeEaseInCubic:
            return NSBKeyframeAnimationFunctionEaseInCubic;
        case AnimationTypeEaseOutCubic:
            return NSBKeyframeAnimationFunctionEaseOutCubic;
        case AnimationTypeEaseInOutCubic:
            return NSBKeyframeAnimationFunctionEaseInOutCubic;
        case AnimationTypeEaseInQuart:
            return NSBKeyframeAnimationFunctionEaseInQuart;
        case AnimationTypeEaseOutQuart:
            return NSBKeyframeAnimationFunctionEaseOutQuart;
        case AnimationTypeEaseInOutQuart:
            return NSBKeyframeAnimationFunctionEaseInOutQuart;
        case AnimationTypeEaseInQuint:
            return NSBKeyframeAnimationFunctionEaseInQuint;
        case AnimationTypeEaseOutQuint:
            return NSBKeyframeAnimationFunctionEaseOutQuint;
        case AnimationTypeEaseInOutQuint:
            return NSBKeyframeAnimationFunctionEaseInOutQuint;
        case AnimationTypeEaseInSine:
            return NSBKeyframeAnimationFunctionEaseInSine;
        case AnimationTypeEaseOutSine:
            return NSBKeyframeAnimationFunctionEaseOutSine;
        case AnimationTypeEaseInOutSine:
            return NSBKeyframeAnimationFunctionEaseInOutSine;
        case AnimationTypeEaseInExpo:
            return NSBKeyframeAnimationFunctionEaseInExpo;
        case AnimationTypeEaseOutExpo:
            return NSBKeyframeAnimationFunctionEaseOutExpo;
        case AnimationTypeEaseInOutExpo:
            return NSBKeyframeAnimationFunctionEaseInOutExpo;
        case AnimationTypeEaseInCirc:
            return NSBKeyframeAnimationFunctionEaseInCirc;
        case AnimationTypeEaseOutCirc:
            return NSBKeyframeAnimationFunctionEaseOutCirc;
        case AnimationTypeEaseInOutCirc:
            return NSBKeyframeAnimationFunctionEaseInOutCirc;
        case AnimationTypeEaseInElastic:
            return NSBKeyframeAnimationFunctionEaseInElastic;
        case AnimationTypeEaseOutElastic:
            return NSBKeyframeAnimationFunctionEaseOutElastic;
        case AnimationTypeEaseInOutElastic:
            return NSBKeyframeAnimationFunctionEaseInOutElastic;
        case AnimationTypeEaseInBack:
            return NSBKeyframeAnimationFunctionEaseInBack;
        case AnimationTypeEaseOutBack:
            return NSBKeyframeAnimationFunctionEaseOutBack;
        case AnimationTypeEaseInOutBack:
            return NSBKeyframeAnimationFunctionEaseInOutBack;
        case AnimationTypeEaseInBounce:
            return NSBKeyframeAnimationFunctionEaseInBounce;
        case AnimationTypeEaseOutBounce:
            return NSBKeyframeAnimationFunctionEaseOutBounce;
        case AnimationTypeEaseInOutBounce:
            return NSBKeyframeAnimationFunctionEaseInOutBounce;
        default:
            return NULL;
    }
    
    return NULL;
}

@end
