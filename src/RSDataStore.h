#import <Foundation/Foundation.h>

extern NSString * const RSCatalogUpdatedNotification;

@interface RSDataStore : NSObject
+ (RSDataStore *)sharedStore;
- (void)loadCatalog;
- (NSArray *)allApps;
- (NSArray *)featuredApps;
- (NSArray *)categories;
- (NSArray *)appsForCategory:(NSString *)category;
- (NSArray *)categoryNames;
@end
