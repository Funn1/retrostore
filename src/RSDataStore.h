// RSDataStore.h
#import <Foundation/Foundation.h>

extern NSString *const RSCatalogUpdatedNotification;

@interface RSDataStore : NSObject

+ (instancetype)sharedStore;

// Асинхронная загрузка каталога
+ (void)loadCatalogWithCompletion:(void (^)(NSArray *apps, NSError *error))completion;

// --- Методы для Home VC ---
- (NSArray *)featuredApps;
- (void)setFeaturedApps:(NSArray *)apps;

- (NSArray *)allApps;
- (void)setAllApps:(NSArray *)apps;

// --- Методы для Categories VC (ИСПРАВЛЕНО: теперь они объявлены!) ---
- (NSArray *)categoryNames;
- (NSArray *)appsForCategory:(NSString *)category;

@end
