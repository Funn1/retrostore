// RSDataStore.h
#import <Foundation/Foundation.h>

extern NSString *const RSCatalogUpdatedNotification;

@interface RSDataStore : NSObject

+ (instancetype)sharedStore;

// Публичный API для загрузки каталога (асинхронный)
+ (void)loadCatalogWithCompletion:(void (^)(NSArray *apps, NSError *error))completion;

// Публичный API для RSHomeVC
- (NSArray *)featuredApps;
- (void)setFeaturedApps:(NSArray *)apps;

- (NSArray *)allApps;
- (void)setAllApps:(NSArray *)apps;

// Если нужны категории — добавь сюда, если нет — удали из старого .h
- (NSArray *)categories;

@end
