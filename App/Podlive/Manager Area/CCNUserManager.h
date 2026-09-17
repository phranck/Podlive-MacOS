//
//  Created by Frank Gregor on 01/03/2017.
//  Copyright © 2017 cocoa:naut. All rights reserved.
//

typedef void (^CCNSignUpSuccessHandler)(PFUser *user);
typedef void (^CCNSignUpFailureHandler)(NSError *error);
typedef void (^CCNLoginSuccessHandler)(PFUser *user);
typedef void (^CCNLoginFailureHandler)(NSError *error);
typedef void (^CCNDeleteAccountResultHandler)(Boolean deleteExecuted);
typedef void (^CCNLogoutHandler)(NSError *error);
typedef void (^CCNResetPasswordSuccessHandler)(void);
typedef void (^CCNResetPasswordFailureHandler)(NSError *error);
typedef void (^CCNAvatarImageHandler)(NSImage *fetchedImage);

@interface CCNUserManager : NSObject

+ (instancetype)sharedManager;
- (void)startListening;
- (void)stopListening;

// MARK: - User Authentication

- (void)updateUserWithCompletion:(CCNEmptyHandler)completion;
- (void)saveAnonymousUser;
- (void)signupInBackgroundWithUsername:(NSString *)username password:(NSString *)password email:(NSString *)email success:(CCNSignUpSuccessHandler)success failure:(CCNSignUpFailureHandler)failure;
- (void)loginInBackgroundWithUsername:(NSString *)username password:(NSString *)password success:(CCNLoginSuccessHandler)success failure:(CCNLoginFailureHandler)failure;
- (void)logOutInBackgroundWithCompletion:(CCNLogoutHandler)completion;
- (void)resetPasswordForEmail:(NSString *)email success:(CCNResetPasswordSuccessHandler)success failure:(CCNResetPasswordFailureHandler)failure;
- (void)deleteAccountWithCompletion:(CCNDeleteAccountResultHandler)completion;

/**
 Throws away the stored session when the server has stopped accepting it, and starts a fresh anonymous
 one in its place.

 A session the server rejects fails every single request, so without this the app sits there with no
 podcasts and no way back. It happens after the account is deleted elsewhere, after the session is
 revoked, and after the app is pointed at a different server from the one that issued it.

 Only the first caller does the work; the rest are told it is under way, because a rejected session
 makes every request in flight fail at once.

 @param error The error a Parse request came back with, or nil.
 @return YES when this was a rejected session, so the caller knows not to treat it as an ordinary
         failure and to expect CCNUserSessionRecoveredNotification.
 */
- (BOOL)recoverFromInvalidSessionError:(NSError *)error;

// MARK: - User Content

- (void)avatarImageForUser:(PFUser *)inUser withPlaceholderImage:(NSImage *)placeholderImage completion:(CCNAvatarImageHandler)completion;

@property (nonatomic, readonly) BOOL userIsAuthenticated;
@property (nonatomic, readonly) NSString *userEmail;

@end
