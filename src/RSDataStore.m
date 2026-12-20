//
//  RSDataStore.m
//  RetroStore
//
//  Каталог:
//    1. GitFlic  (основной)   — доступен из России
//    2. GitHub raw (запасной) — если GitFlic не ответил
//  Каталог кэшируется; при полном провале показывается кэш.
//

#import "RSDataStore.h"

// ---------------------------------------------------------- Константы URL ---

// Основной источник: GitFlic (raw по ветке)
#define CATALOG_URL \
    @"https://gitflic.ru/project/funn/retrostore-web/blob/raw?file=apps.json&branch=main"

// Запасной источник: GitHub raw
#define FALLBACK_CATALOG_URL \
    @"https://raw.githubusercontent.com/Funn1/retrostore-web/main/apps.json"

// База для достройки относительных путей (иконки/скриншоты без http)
#define ASSETS_BASE @"https://raw.githubusercontent.com/Funn1/retrostore-web/main/"

// Плейсхолдер иконки — полной ссылкой
#define PLACEHOLDER_URL \
    @"https://gitflic.ru/project/funn/retrostore-web/blob/raw?file=icons/placeholder.png&branch=main&inline=true"

// Кэш каталога на телефоне
#define CATALOG_DATA @"/var/mobile/Library/Caches/retrostore_catalog.json"

#define REQUEST_TIMEOUT 20.0

// ------------------------------------------------- Расширение класса (ivars) ---

@interface RSDataStore ()
{
    NSMutableArray *_apps;
    NSMutableArray *_featuredApps;
}

- (void)normalizeApps:(NSMutableArray *)apps;
- (NSString *)normalizedAssetURL:(NSString *)link;

- (void)fetchCatalogInternal:(void (^)(NSMutableArray *apps, NSString *message))completion;
- (void)fetchFromURL:(NSString *)urlString
          isFallback:(BOOL)isFallback
          completion:(void (^)(NSMutableArray *apps, NSString *message))completion;
- (void)handleFetchFailureWithFallback:(BOOL)isFallback
                            completion:(void (^)(NSMutableArray *apps, NSString *message))completion;
- (void)completeWithCache:(void (^)(NSMutableArray *apps, NSString *message))completion;

- (NSString *)cachePath;
- (BOOL)saveCache:(NSData *)data;
- (NSMutableArray *)loadCache;

- (void)postCatalogUpdated;

@end

// ------------------------------------------------------------ Реализация ---

// Уведомление «каталог обновился» — объявлено в RSDataStore.h через extern.
NSString *const RSCatalogUpdatedNotification = @"RSCatalogUpdatedNotification";

@implementation RSDataStore

+ (RSDataStore *)sharedStore {
    static RSDataStore *store = nil;
    static dispatch_once_t onceToken;
    dispatch_once(&onceToken, ^{
        store = [[RSDataStore alloc] init];
    });
    return store;
}

- (id)init {
    self = [super init];
    if (self) {
        _apps = [[NSMutableArray alloc] init];
        _featuredApps = [[NSMutableArray alloc] init];
    }
    return self;
}

#pragma mark - Публичный API (по RSDataStore.h)

+ (void)loadCatalogWithCompletion:(void (^)(NSArray *apps, NSError *error))completion {
    [[RSDataStore sharedStore] fetchCatalogInternal:^(NSMutableArray *loaded, NSString *message) {
        if (loaded) {
            completion(loaded, nil);
        } else {
            NSError *err = [NSError errorWithDomain:@"RetroStore" code:1001
                          userInfo:[NSDictionary dictionaryWithObject:
                              (message ?: @"Не удалось загрузить каталог")
                              forKey:NSLocalizedDescriptionKey]];
            completion(nil, err);
        }
    }];
}

- (NSArray *)allApps {
    return [NSArray arrayWithArray:_apps];
}

- (void)setAllApps:(NSArray *)apps {
    _apps = apps ? [NSMutableArray arrayWithArray:apps] : [[NSMutableArray alloc] init];
}

- (NSArray *)featuredApps {
    return [NSArray arrayWithArray:_featuredApps];
}

- (void)setFeaturedApps:(NSArray *)apps {
    _featuredApps = apps ? [NSMutableArray arrayWithArray:apps] : [[NSMutableArray alloc] init];
}

- (NSArray *)categoryNames {
    // Уникальные категории из каталога, в порядке появления
    NSMutableArray *names = [NSMutableArray array];
    for (NSDictionary *app in _apps) {
        NSString *cat = [app objectForKey:@"category"];
        if (cat && cat.length > 0 && ![names containsObject:cat]) {
            [names addObject:cat];
        }
    }
    return names;
}

- (NSArray *)appsForCategory:(NSString *)category {
    if (!category || category.length == 0) {
        return [NSArray arrayWithArray:_apps];
    }
    NSMutableArray *result = [NSMutableArray array];
    for (NSDictionary *app in _apps) {
        NSString *cat = [app objectForKey:@"category"];
        if (cat && [cat isEqualToString:category]) {
            [result addObject:app];
        }
    }
    return result;
}

#pragma mark - Нормализация ссылок

// Полные http(s)-ссылки не трогаем (fixlinks.py уже всё разложил по GitFlic).
// Относительные пути достраиваем на ASSETS_BASE (GitHub raw, запасной).
- (NSString *)normalizedAssetURL:(NSString *)link {
    if (!link || link.length == 0) return nil;

    NSString *trimmed = [link stringByTrimmingCharactersInSet:
                         [NSCharacterSet whitespaceCharacterSet]];

    if ([trimmed hasPrefix:@"http://"] || [trimmed hasPrefix:@"https://"]) {
        return trimmed;
    }

    NSString *clean = [trimmed stringByReplacingOccurrencesOfString:@"../" withString:@""];
    while ([clean hasPrefix:@"/"]) {
        clean = [clean substringFromIndex:1];
    }
    return [ASSETS_BASE stringByAppendingString:clean];
}

- (void)normalizeApps:(NSMutableArray *)apps {
    for (NSMutableDictionary *app in apps) {

        // Иконка: пустая -> плейсхолдер, относительная -> достраиваем
        NSString *icon = [app objectForKey:@"icon"];
        if (icon == nil || [icon stringByTrimmingCharactersInSet:
            [NSCharacterSet whitespaceCharacterSet]].length == 0) {
            [app setObject:PLACEHOLDER_URL forKey:@"icon"];
        } else {
            NSString *fixed = [self normalizedAssetURL:icon];
            if (fixed) [app setObject:fixed forKey:@"icon"];
        }

        // Скриншоты: достраиваем относительные, битые выкидываем
        NSMutableArray *shots = [NSMutableArray array];
        id rawShots = [app objectForKey:@"screenshots"];
        if ([rawShots isKindOfClass:[NSArray class]]) {
            for (NSString *s in rawShots) {
                if (![s isKindOfClass:[NSString class]]) continue;
                NSString *fixed = [self normalizedAssetURL:s];
                if (fixed) [shots addObject:fixed];
            }
        }
        if (shots.count > 0) {
            [app setObject:shots forKey:@"screenshots"];
        } else {
            [app removeObjectForKey:@"screenshots"];
        }

        // debUrl: прямые ссылки не трогаем, относительные достраиваем
        NSString *deb = [app objectForKey:@"debUrl"];
        if (deb && !([deb hasPrefix:@"http://"] || [deb hasPrefix:@"https://"])) {
            NSString *fixed = [self normalizedAssetURL:deb];
            if (fixed) [app setObject:fixed forKey:@"debUrl"];
        }
    }
}

#pragma mark - Кэш

- (NSString *)cachePath {
    return CATALOG_DATA;
}

- (BOOL)saveCache:(NSData *)data {
    NSError *err = nil;
    [[NSFileManager defaultManager] createDirectoryAtPath:
        [[self cachePath] stringByDeletingLastPathComponent]
        withIntermediateDirectories:YES attributes:nil error:&err];

    BOOL ok = [data writeToFile:[self cachePath] options:NSDataWritingAtomic error:&err];
    if (!ok) {
        NSLog(@"[RSDataStore] кэш не записан: %@", err);
    }
    return ok;
}

- (NSMutableArray *)loadCache {
    NSData *data = [NSData dataWithContentsOfFile:[self cachePath]];
    if (!data) return nil;

    NSError *err = nil;
    id obj = [NSJSONSerialization JSONObjectWithData:data options:0 error:&err];
    if ([obj isKindOfClass:[NSMutableArray class]]) return obj;
    if ([obj isKindOfClass:[NSArray class]]) {
        return [NSMutableArray arrayWithArray:(NSArray *)obj];
    }
    NSLog(@"[RSDataStore] кэш повреждён: %@", err);
    return nil;
}

#pragma mark - Уведомление контроллерам

- (void)postCatalogUpdated {
    [[NSNotificationCenter defaultCenter]
        postNotificationName:RSCatalogUpdatedNotification
                      object:nil];
}

#pragma mark - Загрузка каталога

- (void)fetchCatalogInternal:(void (^)(NSMutableArray *, NSString *))completion {
    [self fetchFromURL:CATALOG_URL isFallback:NO completion:completion];
}

- (void)fetchFromURL:(NSString *)urlString
          isFallback:(BOOL)isFallback
          completion:(void (^)(NSMutableArray *, NSString *))completion {

    NSURL *url = [NSURL URLWithString:urlString];
    if (!url) {
        NSLog(@"[RSDataStore] невалидный URL: %@", urlString);
        [self handleFetchFailureWithFallback:isFallback completion:completion];
        return;
    }

    NSMutableURLRequest *req = [NSMutableURLRequest requestWithURL:url];
    [req setHTTPMethod:@"GET"];
    [req setTimeoutInterval:REQUEST_TIMEOUT];
    [req setValue:@"RetroStore/1.0 (iOS 6)" forHTTPHeaderField:@"User-Agent"];

    NSLog(@"[RSDataStore] запрос: %@ (источник: %@)",
          urlString, isFallback ? @"GitHub (запасной)" : @"GitFlic (основной)");

    dispatch_async(dispatch_get_global_queue(DISPATCH_QUEUE_PRIORITY_DEFAULT, 0), ^{
        NSHTTPURLResponse *resp = nil;
        NSError *err = nil;
        NSData *data = [NSURLConnection sendSynchronousRequest:req
                                             returningResponse:&resp
                                                        error:&err];

        if (err || !data) {
            NSLog(@"[RSDataStore] ошибка запроса: %@",
                  err.localizedDescription ?: @"нет данных");
            [self handleFetchFailureWithFallback:isFallback completion:completion];
            return;
        }

        NSInteger status = [resp statusCode];
        NSLog(@"[RSDataStore] ответ: статус %ld, байт: %lu",
              (long)status, (unsigned long)data.length);

        if (status != 200) {
            [self handleFetchFailureWithFallback:isFallback completion:completion];
            return;
        }

        NSError *jsonErr = nil;
        id obj = [NSJSONSerialization JSONObjectWithData:data options:0 error:&jsonErr];
        if (!obj) {
            NSLog(@"[RSDataStore] JSON не разобран: %@", jsonErr);
            [self handleFetchFailureWithFallback:isFallback completion:completion];
            return;
        }

        NSMutableArray *apps = nil;
        if ([obj isKindOfClass:[NSMutableArray class]]) apps = obj;
        else if ([obj isKindOfClass:[NSArray class]])
            apps = [NSMutableArray arrayWithArray:(NSArray *)obj];

        if (apps.count == 0) {
            [self handleFetchFailureWithFallback:isFallback completion:completion];
            return;
        }

        [self normalizeApps:apps];
        [self saveCache:data];

        NSLog(@"[RSDataStore] каталог загружен: %lu приложений (источник: %@)",
              (unsigned long)apps.count,
              isFallback ? @"GitHub" : @"GitFlic");

        dispatch_async(dispatch_get_main_queue(), ^{
            [self postCatalogUpdated];
            completion(apps, nil);
        });
    });
}

- (void)handleFetchFailureWithFallback:(BOOL)isFallback
                            completion:(void (^)(NSMutableArray *, NSString *))completion {
    if (!isFallback) {
        NSLog(@"[RSDataStore] GitFlic не ответил — пробуем GitHub (запасной)");
        [self fetchFromURL:FALLBACK_CATALOG_URL isFallback:YES completion:completion];
    } else {
        NSLog(@"[RSDataStore] оба источника недоступны");
        [self completeWithCache:completion];
    }
}

- (void)completeWithCache:(void (^)(NSMutableArray *, NSString *))completion {
    NSMutableArray *cached = [self loadCache];
    if (cached && cached.count > 0) {
        [self normalizeApps:cached];
        NSLog(@"[RSDataStore] показан кэш: %lu приложений",
              (unsigned long)cached.count);
        dispatch_async(dispatch_get_main_queue(), ^{
            [self postCatalogUpdated];
            completion(cached, @"Нет связи — показан сохранённый каталог");
        });
    } else {
        dispatch_async(dispatch_get_main_queue(), ^{
            completion(nil, @"Нет связи и нет сохранённого каталога");
        });
    }
}

@end
