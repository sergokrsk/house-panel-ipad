#import <Foundation/Foundation.h>

@interface KeychainStore : NSObject
+ (void)save:(NSString *)value forAccount:(NSString *)account;
+ (NSString *)loadAccount:(NSString *)account;
+ (void)deleteAccount:(NSString *)account;
@end
