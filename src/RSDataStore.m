//
//  RSDataStore.m
//  RetroStore
//
//  Источники каталога (от свежего к гарантированному):
//    1. GitFlic      (основной)
//    2. GitHub raw   (запасной)
//    3. Google Drive (третья копия)
//    4. Кэш на диске (последняя удачная загрузка)
//    5. Бандл        (вшитая копия apps.json — есть всегда)
//  Приложение никогда не остаётся без каталога.
//

#import "RSDataStore.h"

// ---------------------------------------------------------- Константы URL ---

#define CATALOG_URL \
    @"https://gitflic.ru/project/funn/retrostore-web/blob/raw?file=apps.json&branch=main"

#define FALLBACK_CATALOG_URL \
    @"https://raw.githubusercontent.com/Funn1/retrostore-web/main/apps.json"

// Google Drive — третья копия каталога
#define DRIVE_CATALOG_URL \
    @"https://drive.google.com/uc?export=download&confirm=t&id=11nO6zHnFh7sOt-JNoIFYiMmVsBhXReNu"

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

- (void)trySources:(NSArray *)sources
             index:(NSUInteger)index
        completion:(void (^)(NSArray *apps, NSString *message))completion;

- (NSString *)cachePath;
- (BOOL)saveCache:(NSData *)data;
- (NSMutableArray *)loadCache;
- (NSMutableArray *)loadBundledCatalog;
- (NSMutableArray *)loadLocalCatalog;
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
        if (loaded && loaded.count > 0) {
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

// Строит НОВЫЙ массив с НОВЫМИ мутабельными словарями.
- (NSMutableArray *)normalizeApps:(NSArray *)apps {
    NSMutableArray *result = [NSMutableArray array];
    if (![apps isKindOfClass:[NSArray class]]) return result;

    for (id obj in apps) {
        if (![obj isKindOfClass:[NSDictionary class]]) continue;

        NSMutableDictionary *app = [NSMutableDictionary dictionaryWithDictionary:(NSDictionary *)obj];

        NSString *icon = app[@"icon"];
        if (![icon isKindOfClass:[NSString class]] || icon.length == 0) {
            app[@"icon"] = PLACEHOLDER_URL;
        } else {
            NSString *fixed = [self normalizedAssetURL:icon];
            if (fixed) app[@"icon"] = fixed;
        }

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

#pragma mark - Локальные источники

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

- (NSMutableArray *)loadBundledCatalog {
    NSString *path = [[NSBundle mainBundle] pathForResource:@"apps" ofType:@"json"];
    if (!path) {
        NSLog(@"[RSDataStore] бандл-копии apps.json нет");
        return nil;
    }
    NSData *data = [NSData dataWithContentsOfFile:path];
    if (!data) return nil;

    NSError *err = nil;
    id obj = [NSJSONSerialization JSONObjectWithData:data
                                             options:NSJSONReadingMutableContainers
                                               error:&err];
    if ([obj isKindOfClass:[NSArray class]]) {
        NSLog(@"[RSDataStore] прочитан бандл-каталог: %lu записей",
              (unsigned long)[obj count]);
        return [NSMutableArray arrayWithArray:(NSArray *)obj];
    }
    NSLog(@"[RSDataStore] бандл-JSON не разобран: %@", err);
    return nil;
}

- (NSMutableArray *)loadCache {
    NSData *data = [NSData dataWithContentsOfFile:[self cachePath]];
    if (!data) return nil;

    NSError *err = nil;
    id obj = [NSJSONSerialization JSONObjectWithData:data
                                             options:NSJSONReadingMutableContainers
                                               error:&err];
    if ([obj isKindOfClass:[NSArray class]]) {
        NSLog(@"[RSDataStore] прочитан кэш: %lu записей",
              (unsigned long)[obj count]);
        return [NSMutableArray arrayWithArray:(NSArray *)obj];
    }
    NSLog(@"[RSDataStore] кэш повреждён: %@", err);
    return nil;
}

// Кэш, затем бандл
- (NSMutableArray *)loadLocalCatalog {
    NSMutableArray *cached = [self loadCache];
    if (cached.count > 0) return cached;
    return [self loadBundledCatalog];
}

#pragma mark - Уведомление контроллерам

- (void)postCatalogUpdated {
    [[NSNotificationCenter defaultCenter]
        postNotificationName:RSCatalogUpdatedNotification
                      object:nil];
}

#pragma mark - Загрузка каталога: цепочка источников

- (void)fetchCatalogInternal:(void (^)(NSArray *, NSString *))completion {
    NSArray *sources = @[ CATALOG_URL, FALLBACK_CATALOG_URL, DRIVE_CATALOG_URL ];
    [self trySources:sources index:0 completion:completion];
}

// Перебирает источники по порядку. На успех — отдаёт каталог и кэширует.
// Когда все источники исчерпаны — берёт кэш, затем бандл.
// Completion вызывается ровно один раз.
- (void)trySources:(NSArray *)sources
             index:(NSUInteger)index
        completion:(void (^)(NSArray *, NSString *))completion {

    // Все сетевые источники исчерпаны — локальные
    if (index >= sources.count) {
        NSLog(@"[RSDataStore] сетевые источники исчерпаны — беру локальные");
        NSMutableArray *local = [self loadLocalCatalog];
        NSMutableArray *apps = [self normalizeApps:local];

        dispatch_async(dispatch_get_main_queue(), ^{
            if (apps.count > 0) {
                [self postCatalogUpdated];
                if (completion) completion(apps, @"Нет связи — показан сохранённый каталог");
            } else {
                if (completion) completion(nil, @"Каталог пуст и не удалось обновиться");
            }
        });
        return;
    }

    NSString *urlString = [sources objectAtIndex:index];
    NSURL *url = [NSURL URLWithString:urlString];
    if (!url) {
        NSLog(@"[RSDataStore] невалидный URL: %@", urlString);
        [self trySources:sources index:index + 1 completion:completion];
        return;
    }

    NSMutableURLRequest *req = [NSMutableURLRequest requestWithURL:url];
    [req setHTTPMethod:@"GET"];
    [req setTimeoutInterval:REQUEST_TIMEOUT];
    [req setValue:@"RetroStore/1.0 (iOS 6)" forHTTPHeaderField:@"User-Agent"];

    NSString *sourceName = @"?"; // для лога
    if ([urlString rangeOfString:@"gitflic.ru"].location != NSNotFound) sourceName = @"GitFlic";
    else if ([urlString rangeOfString:@"github"].location != NSNotFound) sourceName = @"GitHub";
    else if ([urlString rangeOfString:@"google"].location != NSNotFound) sourceName = @"Google Drive";

    NSLog(@"[RSDataStore] запрос [%lu/%lu] %@: %@",
          (unsigned long)(index + 1), (unsigned long)sources.count,
          sourceName, urlString);

    dispatch_async(dispatch_get_global_queue(DISPATCH_QUEUE_PRIORITY_DEFAULT, 0), ^{
        NSHTTPURLResponse *resp = nil;
        NSError *err = nil;
        NSData *data = [NSURLConnection sendSynchronousRequest:req
                                             returningResponse:&resp
                                                        error:&err];

        if (err || !data) {
            NSLog(@"[RSDataStore] %@: ошибка запроса: %@ (домен %@, код %ld)",
                  sourceName,
                  err.localizedDescription ?: @"нет данных",
                  err.domain ?: @"-", (long)err.code);
            [self trySources:sources index:index + 1 completion:completion];
            return;
        }

        NSInteger status = [resp statusCode];
        NSLog(@"[RSDataStore] %@: статус %ld, байт: %lu",
              sourceName, (long)status, (unsigned long)data.length);

        if (status != 200) {
            [self trySources:sources index:index + 1 completion:completion];
            return;
        }

        NSError *jsonErr = nil;
        id obj = [NSJSONSerialization JSONObjectWithData:data
                                                 options:NSJSONReadingMutableContainers
                                                   error:&jsonErr];
        if (!obj || ![obj isKindOfClass:[NSArray class]]) {
            NSLog(@"[RSDataStore] %@: JSON не разобран: %@", sourceName, jsonErr);
            [self trySources:sources index:index + 1 completion:completion];
            return;
        }

        NSMutableArray *apps = [self normalizeApps:(NSArray *)obj];
        if (apps.count == 0) {
            NSLog(@"[RSDataStore] %@: каталог пуст или не распознан", sourceName);
            [self trySources:sources index:index + 1 completion:completion];
            return;
        }

        [self saveCache:data];

        NSLog(@"[RSDataStore] каталог загружен: %lu приложений (источник: %@)",
              (unsigned long)apps.count, sourceName);

        dispatch_async(dispatch_get_main_queue(), ^{
            [self postCatalogUpdated];
            if (completion) completion(apps, nil);
        });
    });
}

@end
