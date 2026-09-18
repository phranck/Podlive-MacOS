//
//  Created by Frank Gregor on 21/02/2017.
//  Copyright © 2017 cocoa:naut. All rights reserved.
//

#import "CCNChannel.h"
#import "CCNChannel+Convenience.h"
#import "NSString+Tools.h"

NSString *const kCCNChannelClassName                = @"Channel";
NSString *const kCCNChannelObjectIdKey              = @"objectId";

NSString *const CCNChannelFieldCoverartThumbnail200 = @"coverartThumbnail200";
NSString *const CCNChannelFieldCreator              = @"creator";
NSString *const CCNChannelFieldName                 = @"name";
NSString *const CCNChannelFieldEmail                = @"email";
NSString *const CCNChannelFieldDescription          = @"description";
NSString *const CCNChannelFieldStreamUrl            = @"streamUrl";
NSString *const CCNChannelFieldState                = @"state";
NSString *const CCNChannelFieldStreamingBackend     = @"streamingBackend";
NSString *const CCNChannelFieldWebsiteUrl           = @"websiteUrl";
NSString *const CCNChannelFieldChatUrl              = @"chatUrl";
NSString *const CCNChannelFieldListenerCount        = @"listenerCount";
NSString *const CCNChannelFieldFollowerCount        = @"followerCount";
NSString *const CCNChannelFieldTwitterUsername      = @"twitterUsername";
NSString *const CCNChannelFieldIsEnabled            = @"isEnabled";


@interface PFFileObject (URL)
@property (nonatomic, readonly) NSURL *tlsURL;
@end


// MARK: - PFFileObject+URL

@implementation PFFileObject (URL)
- (NSURL *)tlsURL {
    return [NSURL URLWithString:[self.url stringByReplacingOccurrencesOfString:@"http://" withString:@"https://"]];
}
@end



// MARK: - CCNChannel

@interface CCNChannel ()
@property (nonatomic) PFObject *parseObject;
@end

@implementation CCNChannel

// MARK: - Channel Initialization

+ (nullable instancetype)channelWithObject:(__kindof PFObject*_Nullable)inParseObject {
    return [[[self class] alloc] initWithObject:inParseObject];
}

- (instancetype)initWithObject:(__kindof PFObject*_Nullable)inParseObject {
    self = [super init];
    if (!self) return nil;

    self.parseObject = inParseObject;
    
    return self;
}

- (instancetype)init {
    return [self initWithObject:nil];
}

- (BOOL)isEqual:(id)object {
    if ([object isKindOfClass:[CCNChannel class]]) {
        let otherChannel = (CCNChannel *)object;
        if ([otherChannel.channelId isEqual:self.channelId]) {
            return YES;
        }
    }
    else if ([object isKindOfClass:[NSString class]]) {
        let otherChannelId = (NSString *)object;
        if ([otherChannelId isEqual:self.channelId]) {
            return YES;
        }
    }
    return NO;
}

// MARK: - Field Access

// A Parse field is absent, NSNull, or a string that the backend may have left blank, so every URL
// property goes through here rather than trusting the value it gets back.
- (NSURL *)urlForField:(NSString *)field {
    id value = self.parseObject[field];
    if (![value isKindOfClass:NSString.class]) {
        return nil;
    }

    let trimmedValue = [(NSString *)value stringByTrimmingCharactersInSet:NSCharacterSet.whitespaceAndNewlineCharacterSet];
    if (![trimmedValue isNotEmptyString]) {
        return nil;
    }

    return [NSURL URLWithString:trimmedValue];
}

// Coverart fields hold a PFFileObject rather than a string, and its own url is plain http.
- (NSURL *)fileURLForField:(NSString *)field {
    id value = self.parseObject[field];
    if (![value isKindOfClass:PFFileObject.class]) {
        return nil;
    }

    return ((PFFileObject *)value).tlsURL;
}

// MARK: - Channel Properties

- (NSString *)channelId {
    return self.parseObject.objectId;
}

- (NSURL *)coverartThumbnail200URL {
    return [self fileURLForField:CCNChannelFieldCoverartThumbnail200];
}

- (NSString *)creator {
    return self.parseObject[CCNChannelFieldCreator];
}

- (NSString *)name {
    return self.parseObject[CCNChannelFieldName];
}

- (NSString *)email {
    return self.parseObject[CCNChannelFieldEmail];
}

- (NSString *)channelDescription {
    return self.parseObject[CCNChannelFieldDescription];
}

- (NSURL *)streamURL {
    return [self urlForField:CCNChannelFieldStreamUrl];
}

- (CCNChannelState)state {
    return [CCNChannel channelStateForStateString:self.parseObject[CCNChannelFieldState]];
}

- (CCNStreamingBackend)streamingBackend {
    return [CCNChannel streamingBackendForBackendString:self.parseObject[CCNChannelFieldStreamingBackend]];
}

- (NSURL *)websiteURL {
    return [self urlForField:CCNChannelFieldWebsiteUrl];
}

- (NSURL *)chatURL {
    return [self urlForField:CCNChannelFieldChatUrl];
}

- (NSString *)twitterUsername {
    return self.parseObject[CCNChannelFieldTwitterUsername];
}

- (NSInteger)listenerCount {
    return [self.parseObject[CCNChannelFieldListenerCount] integerValue];
}

// A count that arrives over the live connection is written back into the object it was read from, so
// everything asking the channel afterwards gets the new figure rather than the one it was fetched with.
// The object is never saved from here, so nothing of this reaches the backend.
- (void)setListenerCount:(NSInteger)listenerCount {
    self.parseObject[CCNChannelFieldListenerCount] = @(listenerCount);
}

- (NSInteger)followerCount {
    return [self.parseObject[CCNChannelFieldFollowerCount] integerValue];
}

- (void)setFollowerCount:(NSInteger)followerCount {
    self.parseObject[CCNChannelFieldFollowerCount] = @(followerCount);
}

- (BOOL)isEnabled {
    return [self.parseObject[CCNChannelFieldIsEnabled] boolValue];
}


// MARK: - Computed Properties

- (NSURL *)twitterURL {
    if (self.twitterUsername && self.twitterUsername != (id)NSNull.null) {
        if (self.twitterUsername.isNotEmptyString) {
            let twitterURL = [NSURL URLWithString:[NSString stringWithFormat:@"https://twitter.com/%@", self.twitterUsername]];
            return twitterURL;
        }
    }
    return nil;
}

- (BOOL)isLive {
    return (self.state != CCNChannelStateUndefined && self.state != CCNChannelStateOffline && self.state != CCNChannelStateOnline);
}

// MARK: - Debugging

- (NSString *)description {
    let desc = NSMutableString.new;
    [desc appendFormat:@"channelID: %@", self.channelId];
    if (self.creator) {
        [desc appendFormat:@", creator: %@", self.creator];
    }
    if (self.name) {
        [desc appendFormat:@", name: %@", self.name];
    }
    if (self.followerCount) {
        [desc appendFormat:@", name: %li", self.followerCount];
    }
    if (self.email) {
        [desc appendFormat:@", email: %@", self.email];
    }
    if (self.websiteURL) {
        [desc appendFormat:@", website: %@", self.websiteURL.absoluteString];
    }
    if (self.twitterURL) {
        [desc appendFormat:@", twitter: %@", self.twitterURL.absoluteString];
    }
    if (self.chatURL) {
        [desc appendFormat:@", chat: %@", self.chatURL.absoluteString];
    }
    if (self.streamURL) {
        [desc appendFormat:@", stream: %@", self.streamURL.absoluteString];
    }

    return desc;
}

// MARK: - NSCopying

- (id)copyWithZone:(NSZone *)zone {
    return [[[self class] alloc] initWithObject:self.parseObject];
}

@end
