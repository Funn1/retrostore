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

#define CATALOG_URL \
    @"https://gitflic.ru/project/funn/retrostore-web/blob/raw?file=apps.json&branch=main"

#define FALLBACK_CATALOG_URL \
    @"https://raw.githubusercontent.com/Funn1/retrostore-web/main/apps.json"

#define ASSETS_BASE @"https://raw.githubusercontent.com/Funn1/retrostore-web/main/"

#define PLACEHOLDER_URL \
    @"https://gitflic.ru/project/funn/retrostore-web/blob/raw?file=icons/placeholder.png&branch=main&inline=true"

#define CATALOG_DATA @"/var/mobile/Library/Caches/retrostore_catalog.json"

#define REQUEST_TIMEOUT 20.0

// ------------------------------------------------- Расширение класса (ivars) ---

@interface RSDataStore ()
{
    NSMutableArray *_apps;
    NSMutableArray *_featuredApps;
}

- (NSMutableArray *)normalizeApps:(NSArray *)apps;
- (NSString *)normalizedAssetURL:(NSString *)link;

- (void)fetchCatalogInternal:(void (^)(NSArray *apps, NSString *message))completion;
- (void)fetchFromURL:(NSString *)urlString
          isFallback:(BOOL)isFallback
          completion:(void (^)(NSArray *apps, NSString *message))completion;
- (void)handleFetchFailureWithFallback:(BOOL)isFallback
                            completion:(void (^)(NSArray *apps, NSString *message))completion;
- (void)completeWithCache:(void (^)(NSArray *apps, NSString *message))completion;

- (NSString *)cachePath;
- (BOOL)saveCache:(NSData *)data;
- (NSMutableArray *)loadCache;

- (void)postCatalogUpdated;

@end

// ------------------------------------------------------------ Реализация ---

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
    if (!completion) return;

    [[RSDataStore sharedStore] fetchCatalogInternal:^(NSArray *loaded, NSString *message) {
        if (loaded) {
            completion(loaded, nil);
        } else {
            NSString *msg = message ?: @"Не удалось загрузить каталог";
            NSError *err = [NSError errorWithDomain:@"RetroStore" code:1001
                          userInfo:[NSDictionary dictionaryWithObject:msg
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
    NSMutableArray *names = [NSMutableArray array];
    for (NSDictionary *app in _apps) {
        NSString *cat = [app objectForKey:@"category"];
        if ([cat isKindOfClass:[NSString class]] && cat.length > 0
            && ![names containsObject:cat]) {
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
        if ([cat isKindOfClass:[NSString class]] && [cat isEqualToString:category]) {
            [result addObject:app];
        }
    }
    return result;
}

#pragma mark - Нормализация ссылок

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

// Готовит НОВЫЙ массив с НОВЫМИ мутабельными словарями.
// Ничего не мутируем в исходных объектах — они могут быть неизменяемыми.
- (NSMutableArray *)normalizeApps:(NSArray *)apps {
    NSMutableArray *result = [NSMutableArray array];
    if (![apps isKindOfClass:[NSArray class]]) return result;

    for (id obj in apps) {
        if (![obj isKindOfClass:[NSDictionary class]]) continue;

        NSMutableDictionary *app = [NSMutableDictionary dictionaryWithDictionary:(NSDictionary *)obj];

        // Иконка: пустая -> плейсхолдер, относительная -> достраиваем
        NSString *icon = app[@"icon"];
        if (![icon isKindOfClass:[NSString class]] || icon.length == 0) {
            app[@"icon"] = PLACEHOLDER_URL;
        } else {
            NSString *fixed = [self normalizedAssetURL:icon];
            if (fixed) app[@"icon"] = fixed;
        }

        // Скриншоты: достраиваем относительные, битые выкидываем
        NSMutableArray *shots = [NSMutableArray array];
        id rawShots = app[@"screenshots"];
        if ([rawShots isKindOfClass:[NSArray class]]) {
            for (id s in (NSArray *)rawShots) {
                if (![s isKindOfClass:[NSString class]]) continue;
                NSString *fixed = [self normalizedAssetURL:s];
                if (fixed) [shots addObject:fixed];
            }
        }
        if (shots.count > 0) {
            app[@"screenshots"] = shots;
        }

        // debUrl: прямые ссылки не трогаем, относительные достраиваем
        NSString *deb = app[@"debUrl"];
        if ([deb isKindOfClass:[NSString class]]
            && !([deb hasPrefix:@"http://"] || [deb hasPrefix:@"https://"])) {
            NSString *fixed = [self normalizedAssetURL:deb];
            if (fixed) app[@"debUrl"] = fixed;
        }

        [result addObject:app];
    }
    return result;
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
    // MutableContainers: элементы гарантированно мутабельные
    id obj = [NSJSONSerialization JSONObjectWithData:data
                                             options:NSJSONReadingMutableContainers
                                               error:&err];
    if (!obj) {
        NSLog(@"[RSDataStore] кэш повреждён: %@", err);
        return nil;
    }
    if ([obj isKindOfClass:[NSMutableArray class]]) return obj;
    if ([obj isKindOfClass:[NSArray class]]) {
        return [NSMutableArray arrayWithArray:(NSArray *)obj];
    }
    return nil;
}

#pragma mark - Уведомление контроллерам

- (void)postCatalogUpdated {
    NSLog(@"[RSDataStore] рассылаю уведомление о каталоге");
    [[NSNotificationCenter defaultCenter]
        postNotificationName:RSCatalogUpdatedNotification
                      object:nil];
    NSLog(@"[RSDataStore] уведомление разослано");
}

#pragma mark - Загрузка каталога

- (void)fetchCatalogInternal:(void (^)(NSArray *, NSString *))completion {
    [self fetchFromURL:CATALOG_URL isFallback:NO completion:completion];
}

- (void)fetchFromURL:(NSString *)urlString
          isFallback:(BOOL)isFallback
          completion:(void (^)(NSArray *, NSString *))completion {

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
            NSLog(@"[RSDataStore] ошибка запроса: %@ (домен %@, код %ld)",
                  err.localizedDescription ?: @"нет данных",
                  err.domain ?: @"-",
                  (long)err.code);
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
        id obj = [NSJSONSerialization JSONObjectWithData:data
                                                 options:NSJSONReadingMutableContainers
                                                   error:&jsonErr];
        if (!obj) {
            NSLog(@"[RSDataStore] JSON не разобран: %@", jsonErr);
            [self handleFetchFailureWithFallback:isFallback completion:completion];
            return;
        }

        NSMutableArray *raw = nil;
        if ([obj isKindOfClass:[NSMutableArray class]]) raw = obj;
        else if ([obj isKindOfClass:[NSArray class]])
            raw = [NSMutableArray arrayWithArray:(NSArray *)obj];

        NSMutableArray *apps = [self normalizeApps:raw];
        if (apps.count == 0) {
            NSLog(@"[RSDataStore] каталог пуст или не распознан");
            [self handleFetchFailureWithFallback:isFallback completion:completion];
            return;
        }

        [self saveCache:data];

        NSLog(@"[RSDataStore] каталог загружен: %lu приложений (источник: %@)",
              (unsigned long)apps.count,
              isFallback ? @"GitHub" : @"GitFlic");

        dispatch_async(dispatch_get_main_queue(), ^{
            NSLog(@"[RSDataStore] main-queue: вызываю контроллер");
            [self postCatalogUpdated];
            if (completion) completion(apps, nil);
            NSLog(@"[RSDataStore] main-queue: контроллер отработал");
        });
    });
}

- (void)handleFetchFailureWithFallback:(BOOL)isFallback
                            completion:(void (^)(NSArray *, NSString *))completion {
    if (!isFallback) {
        NSLog(@"[RSDataStore] GitFlic не ответил — пробуем GitHub (запасной)");
        [self fetchFromURL:FALLBACK_CATALOG_URL isFallback:YES completion:completion];
    } else {
        NSLog(@"[RSDataStore] оба источника недоступны");
        [self completeWithCache:completion];
    }
}

- (void)completeWithCache:(void (^)(NSArray *, NSString *))completion {
    NSMutableArray *cached = [self loadCache];
    NSMutableArray *apps = [self normalizeApps:cached];

    if (apps.count > 0) {
        NSLog(@"[RSDataStore] показан кэш: %lu приложений",
              (unsigned long)apps.count);
        dispatch_async(dispatch_get_main_queue(), ^{
            NSLog(@"[RSDataStore] main-queue: показываю кэш");
            [self postCatalogUpdated];
            if (completion) completion(apps, @"Нет связи — показан сохранённый каталог");
            NSLog(@"[RSDataStore] main-queue: кэш показан, контроллер отработал");
        });
    } else {
        NSLog(@"[RSDataStore] кэша нет — отдаю пустой каталог");
        dispatch_async(dispatch_get_main_queue(), ^{
            NSLog(@"[RSDataStore] main-queue: вызываю контроллер с пустым каталогом");
            if (completion) completion([NSMutableArray array], @"Нет связи");
            NSLog(@"[RSDataStore] main-queue: контроллер отработал");
        });
    }
}

@end
