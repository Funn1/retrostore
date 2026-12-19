// RSDataStore.m
#import "RSDataStore.h"
#import "RSTheme.h"

// Заглушки для URL и путей
#ifndef CATALOG_URL
#define CATALOG_URL @"https://raw.githubusercontent.com/Funn1/retrostore-web/main/apps.json"
#endif
#ifndef CATALOG_URL_MIRROR
#define CATALOG_URL_MIRROR @"https://drive.google.com/uc?export=download&id=1h_JpbGvUIjVpjsH-w-SsF14IXcD0-CC5"
#endif
#ifndef CATALOG_DATA
#define CATALOG_DATA [[NSSearchPathForDirectoriesInDomains(NSCachesDirectory, NSUserDomainMask, YES) lastObject] stringByAppendingPathComponent:@"catalog.json"]
#endif

// Вспомогательная функция для загрузки данных по URL (синхронно, в фоне)
static NSData *RSFetchURL(NSString *urlString) {
    NSURL *url = [NSURL URLWithString:urlString];
    if (!url) {
        NSLog(@"RSFetchURL error: invalid URL %@", urlString);
        return nil;
    }
    NSError *err = nil;
    NSData *data = [NSData dataWithContentsOfURL:url options:0 error:&err];
    if (err) {
        NSLog(@"RSFetchURL error: %@", err);
    }
    return data;
}

@interface RSDataStore ()
// Приватные переменные экземпляра
@property (nonatomic, retain) NSMutableArray *featuredApps;
@property (nonatomic, retain) NSMutableArray *allApps;
@end

@implementation RSDataStore

@synthesize featuredApps = _featuredApps;
@synthesize allApps = _allApps;

+ (instancetype)sharedStore {
    static RSDataStore *instance = nil;
    static dispatch_once_t onceToken;
    dispatch_once(&onceToken, ^{
        instance = [[self alloc] init];
    });
    return instance;
}

- (id)init {
    self = [super init];
    if (self) {
        _featuredApps = [[NSMutableArray alloc] init];
        _allApps = [[NSMutableArray alloc] init];
    }
    return self;
}

- (void)dealloc {
    [_featuredApps release];
    [_allApps release];
    [super dealloc];
}

+ (NSArray *)RSNormalizeApps:(NSArray *)raw {
    if (!raw || ![raw isKindOfClass:[NSArray class]]) {
        return [NSArray array];
    }

    NSMutableArray *res = [[NSMutableArray alloc] initWithCapacity:raw.count];

    for (NSDictionary *item in raw) {
        if (![item isKindOfClass:[NSDictionary class]]) continue;

        NSMutableDictionary *app = [item mutableCopy];

        NSString *name = [app objectForKey:@"name"];
        if (!name || name.length == 0) {
            name = @"Без названия";
        }
        app[@"name"] = name;

        NSString *cat = [app objectForKey:@"category"];
        if (!cat || cat.length == 0) {
            cat = @"Разное";
        }
        app[@"category"] = cat;

        NSString *size = [app objectForKey:@"size"];
        if (!size || size.length == 0) {
            size = @"54 МБ";
        }
        app[@"size"] = size;

        NSString *icon = [app objectForKey:@"icon"];
        if (icon && icon.length > 0) {
            if (![icon hasPrefix:@"http"]) {
                NSString *base = @"https://example.com/images/";
                icon = [base stringByAppendingString:icon];
            }
            app[@"icon"] = icon;
        } else {
            app[@"icon"] = @"https://example.com/images/placeholder.png";
        }

        NSString *desc = [app objectForKey:@"desc"];
        if (!desc) {
            desc = @"";
        }
        app[@"desc"] = desc;

        [res addObject:[app copy]];
        [app release];
    }

    return [res autorelease];
}

+ (void)loadCatalogWithCompletion:(void (^)(NSArray *apps, NSError *error))completion {
    NSData *local = [NSData dataWithContentsOfFile:CATALOG_DATA];
    if (local) {
        NSError *err = nil;
        NSArray *apps = [NSJSONSerialization JSONObjectWithData:local options:0 error:&err];
        if (apps && [apps isKindOfClass:[NSArray class]]) {
            if (completion) completion([self RSNormalizeApps:apps], nil);

            dispatch_async(dispatch_get_global_queue(DISPATCH_QUEUE_PRIORITY_DEFAULT, 0), ^{
                [self fetchRemoteCatalog];
            });
            return;
        } else {
            NSLog(@"catalog: local JSON is invalid, error: %@", err);
        }
    }

    dispatch_async(dispatch_get_global_queue(DISPATCH_QUEUE_PRIORITY_DEFAULT, 0), ^{
        [self fetchRemoteCatalogWithCompletion:completion];
    });
}

+ (void)fetchRemoteCatalogWithCompletion:(void (^)(NSArray *apps, NSError *error))completion {
    NSData *data = RSFetchURL(CATALOG_URL);
    if (!data) {
        NSLog(@"catalog: основной URL не сработал, пробуем зеркало");
        data = RSFetchURL(CATALOG_URL_MIRROR);
    }

    if (data) {
        NSError *err = nil;
        NSArray *apps = [NSJSONSerialization JSONObjectWithData:data options:0 error:&err];
        if (apps && [apps isKindOfClass:[NSArray class]]) {
            apps = [self RSNormalizeApps:apps];

            NSString *cachePath = [NSSearchPathForDirectoriesInDomains(NSCachesDirectory, NSUserDomainMask, YES) lastObject];
            if (![[NSFileManager defaultManager] fileExistsAtPath:cachePath]) {
                [[NSFileManager defaultManager] createDirectoryAtPath:cachePath withIntermediateDirectories:YES attributes:nil error:NULL];
            }
            if ([data writeToFile:CATALOG_DATA atomically:YES]) {
                NSLog(@"catalog: JSON saved to %@", CATALOG_DATA);
            } else {
                NSLog(@"catalog: failed to write JSON to disk");
            }

            if (completion) completion(apps, nil);
            return;
        } else {
            NSLog(@"catalog: JSON распарсился неверно, error: %@", err);
        }
    }

    if (completion) completion(nil, [NSError errorWithDomain:@"RSDataStore" code:-1 userInfo:@{NSLocalizedDescriptionKey: @"Не удалось загрузить каталог приложений"}]);
}

+ (void)fetchRemoteCatalog {
    [self fetchRemoteCatalogWithCompletion:nil];
}

#pragma mark - Public API для RSHomeVC

- (NSArray *)featuredApps {
    return _featuredApps;
}

- (void)setFeaturedApps:(NSArray *)apps {
    [_featuredApps release];
    _featuredApps = [apps mutableCopy];
    [[NSNotificationCenter defaultCenter] postNotificationName:RSCatalogUpdatedNotification object:self];
}

- (NSArray *)allApps {
    return _allApps;
}

- (void)setAllApps:(NSArray *)apps {
    [_allApps release];
    _allApps = [apps mutableCopy];
    [[NSNotificationCenter defaultCenter] postNotificationName:RSCatalogUpdatedNotification object:self];
}

- (NSArray *)categories {
    // Если нужна реальная логика — добавь её здесь.
    // Пока возвращаем пустой массив или заглушку.
    return [NSArray array];
}

@end
