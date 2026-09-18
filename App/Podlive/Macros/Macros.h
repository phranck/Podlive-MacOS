//
//  Created by Frank Gregor on 25.12.14.
//  Copyright (c) 2014 cocoa:naut. All rights reserved.
//

#ifndef Podlive_Macros_h
#define Podlive_Macros_h

#import <Foundation/Foundation.h>
#import <Availability.h>

// MARK: - Console Logging

// paste this: CONFIGURATION_$(CONFIGURATION)
// over      : "Apple LLVM - Preprocessing" section on project "Build Settings"
#if defined (CONFIGURATION_Debug)
    #define LWLog(aParam, ...)         NSLog(@"%s(%d): " aParam, ((strrchr(__FILE__, '/') ? : __FILE__- 1) + 1), __LINE__, ##__VA_ARGS__)
    #define LWLogInfo(aParam, ...)     LWLog(@"[INFO] %@", [NSString stringWithFormat:aParam, ##__VA_ARGS__])
    #define LWLogError(aParam, ...)    LWLog(@"[ERROR] %@", [NSString stringWithFormat:aParam, ##__VA_ARGS__])
    #define LWLogRect(aRect)           LWLog(@"[%s] x: %f, y: %f, width: %f, height: %f", #aRect, aRect.origin.x, aRect.origin.y, aRect.size.width, aRect.size.height)
    #define LWLogSize(aSize)           LWLog(@"[%s] width: %f, height: %f", #aSize, aSize.width, aSize.height)
    #define LWLogRange(aRange)         LWLog(@"[%s] location: %lu; length: %lu", #aRange, aRange.location, aRange.length)
    #define LWLogPoint(aPoint)         LWLog(@"[%s] x: %fu; y: %fu", #aPoint, aPoint.x, aPoint.y)
    #define LWBoolToString(boolValue)  LWLog(@"[%s] %@", #boolValue, (boolValue ? @"YES" : @"NO"))
#else
    #define LWLog(xx, ...)             ((void)0)
    #define LWLogInfo(aParam, ...)     ((void)0)
    #define LWLogError(aParam, ...)    ((void)0)
    #define LWLogRect(aRect)           ((void)0)
    #define LWLogSize(aSize)           ((void)0)
    #define LWLogRange(aRange)         ((void)0)
    #define LWLogPoint(aPoint)         ((void)0)
    #define LWBoolToString(boolValue)  ((void)0)
#endif


// MARK: - String Constants

// This #define simplifies the definition of external string constants.
#define NSSTRING_CONSTANT(var) NSString *const var = @#var

// This #define simplfies the definition of static observation contexts.
#define NSSTRING_CONTEXT(var) static NSString *var = @#var


// MARK: - Singletons

NS_INLINE NSException *LWSingletonInitException(Class singletonClass, NSString *accessorName) {
    NSString *reason = [NSString stringWithFormat:@"'%@' is a Singleton, and you must NOT init manually! Use +%@ instead.",
                        NSStringFromClass(singletonClass), accessorName];
    return [NSException exceptionWithName:NSInternalInconsistencyException reason:reason userInfo:nil];
}

/**
 Writes the shared accessor named `accessorName` plus the two initialisers that turn a manual init
 into an exception. Place it inside the `@implementation` and supply `-initSingleton`, which is where
 the class does its own setup.
 */
#define LW_SINGLETON(accessorName)                                             \
+ (instancetype)accessorName {                                                  \
    static dispatch_once_t _onceToken;                                          \
    static id _sharedInstance;                                                  \
    dispatch_once(&_onceToken, ^{                                               \
        _sharedInstance = [[self alloc] initSingleton];                         \
    });                                                                         \
    return _sharedInstance;                                                     \
}                                                                               \
                                                                                \
- (instancetype)init {                                                          \
    @throw LWSingletonInitException(self.class, @#accessorName);               \
}                                                                               \
                                                                                \
- (instancetype)initWithCoder:(NSCoder *)coder {                                \
    @throw LWSingletonInitException(self.class, @#accessorName);               \
}


// MARK: - Type Inference

#define var __auto_type
#define let const __auto_type

#endif /* Podlive_Macros_h */
