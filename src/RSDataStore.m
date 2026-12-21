//
//  RSDataStore.m
//  RetroStore
//
//  Источники каталога (от свежего к гарантированному):
//    1. GitHub raw    (единственный сетевой источник)
//    2. Dev-файл      /var/mobile/Documents/retrostore/apps.json (если есть)
//    3. Кэш на диске  (последняя удачная загрузка)
//    4. Бандл         (вшитая копия apps.json — есть всегда)
//

#import "RSDataStore.h"

// ---------------------------------------------------------- Константы URL ---

#define CATALOG_URL \
    @"https://raw.githubusercontent.com/Funn1/retrostore-web/main/apps.json"

#define ASSETS_BASE @"https://raw.githubusercontent.com/Funn1/retrostore-web/main/"

#define PLACEHOLDER_URL \
    @"https://raw.githubusercontent.com/Funn1/retrostore-web/main/icons/placeholder.png"

#define DEV_CATALOG_PATH @"/var/mobile/Documents/retrostore/apps.json"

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
- (void)storeApps:(NSArray *)apps;

- (NSData *)fetchData:(NSString *)urlString sourceName:(NSString *)name;

- (void)trySources:(NSArray *)sources
             index:(NSUInteger)index
        completion:(void (^)(NSArray *apps, NSString *message))completion;

- (NSString *)cachePath;
- (BOOL)saveCache:(NSData *)data;
- (NSMutableArray *)loadCache;
- (NSMutableArray *)loadBundledCatalog;
- (NSMutableArray *)loadDevCatalog;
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

// ВАЖНО: раньше здесь был ранний return при completion == nil —
// и вызов loadCatalogWithCompletion:nil вообще не запускал загрузку.
// Теперь загрузка идёт всегда, а блок вызывается только если он есть.
+ (void)loadCatalogWithCompletion:(void (^)(NSArray *apps, NSError *error))completion {
    [[RSDataStore sharedStore] fetchCatalogInternal:^(NSArray *loaded, NSString *message) {
        if (loaded && loaded.count > 0) {
            if (completion) completion(loaded, nil);
        } else {
            if (completion) {
                NSString *msg = message ?: @"Не удалось загрузить каталог";
                NSError *err = [NSError errorWithDomain:@"RetroStore" code:1001
                              userInfo:[NSDictionary dictionaryWithObject:msg
                                                                  forKey:NSLocalizedDescriptionKey]];
                completion(nil, err);
            }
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

#pragma mark - Запись каталога в стор

// ГЛАВНАЯ ПРАВКА: раньше разобранные приложения уходили только в completion,
// а _apps оставался пустым навсегда — отсюда «разобрано 9 записей» и 0 строк.
// Теперь каталог оседает в сторе ДО постинга уведомления, чтобы подписчики
// (refresh) уже видели данные.
- (void)storeApps:(NSArray *)apps {
    [self setAllApps:apps];

    NSMutableArray *featured = [NSMutableArray array];
    for (NSDictionary *app in apps) {
        id flag = [app objectForKey:@"featured"];
        BOOL want = NO;
        if ([flag isKindOfClass:[NSNumber class]]) {
            want = [flag boolValue];
        } else if ([flag isKindOfClass:[NSString class]]) {
            want = [(NSString *)flag boolValue]
                || [(NSString *)flag isEqualToString:@"true"];
        }
        if (want) [featured addObject:app];
    }
    if (featured.count == 0 && apps.count > 0) {
        // Если в каталоге нет поля featured — показываем первые три,
        // чтобы вкладка «Обзор» не пустовала. Убери фолбэк, если не нужен.
        for (NSUInteger i = 0; i < apps.count && i < 3; i++) {
            [featured addObject:[apps objectAtIndex:i]];
        }
    }
    [self setFeaturedApps:featured];

    NSLog(@"[RSDataStore] в сторе: %lu приложений, %lu избранных",
          (unsigned long)apps.count, (unsigned long)featured.count);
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

- (NSMutableArray *)parseArrayData:(NSData *)data tag:(NSString *)tag {
    if (!data || data.length == 0) return nil;

    NSError *err = nil;
    id obj = [NSJSONSerialization JSONObjectWithData:data
                                             options:NSJSONReadingMutableContainers
                                               error:&err];
    if ([obj isKindOfClass:[NSArray class]] && [obj count] > 0) {
        NSLog(@"[RSDataStore] %@: разобрано %lu записей",
              tag, (unsigned long)[obj count]);
        return [NSMutableArray arrayWithArray:(NSArray *)obj];
    }
    NSLog(@"[RSDataStore] %@: JSON не разобран: %@", tag, err);
    return nil;
}

- (NSMutableArray *)loadBundledCatalog {
    NSString *path = [[NSBundle mainBundle] pathForResource:@"apps" ofType:@"json"];
    if (!path) {
        NSLog(@"[RSDataStore] бандл-копии apps.json нет");
        return nil;
    }
    NSData *data = [NSData dataWithContentsOfFile:path];
    return [self parseArrayData:data tag:@"бандл-каталог"];
}

- (NSMutableArray *)loadCache {
    NSData *data = [NSData dataWithContentsOfFile:[self cachePath]];
    if (!data) return nil;
    return [self parseArrayData:data tag:@"кэш"];
}

// Dev-файл: кладёшь apps.json в /var/mobile/Documents/retrostore/ —
// приложение берёт его в приоритете над кэшем. Правки каталога
// тестируются без пересборки и без push.
- (NSMutableArray *)loadDevCatalog {
    if (![[NSFileManager defaultManager] fileExistsAtPath:DEV_CATALOG_PATH]) return nil;
    NSData *data = [NSData dataWithContentsOfFile:DEV_CATALOG_PATH];
    if (!data) return nil;
    return [self parseArrayData:data tag:@"dev-файл"];
}

// Dev-файл → кэш → бандл
- (NSMutableArray *)loadLocalCatalog {
    NSMutableArray *dev = [self loadDevCatalog];
    if (dev.count > 0) return dev;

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

#pragma mark - Сетевая загрузка: два метода на пробу

// Скачивает данные двумя способами. Первый — sendSynchronousRequest.
// Если он вернул nil БЕЗ ошибки (наблюдали на практике) — второй шанс
// через dataWithContentsOfURL, у него другой внутренний путь в CFNetwork.
// ВАЖНО: у dataWithContentsOfURL нет таймаута — при мёртвой сети она
// висит до 60 секунд. Это видно в логе (попытка 2 держалась минуту).
- (NSData *)fetchData:(NSString *)urlString sourceName:(NSString *)name {
    NSURL *url = [NSURL URLWithString:urlString];
    if (!url) {
        NSLog(@"[RSDataStore] %@: невалидный URL %@", name, urlString);
        return nil;
    }

    NSMutableURLRequest *req = [NSMutableURLRequest requestWithURL:url];
    [req setHTTPMethod:@"GET"];
    [req setTimeoutInterval:REQUEST_TIMEOUT];
    [req setValue:@"RetroStore/1.0 (iOS 6)" forHTTPHeaderField:@"User-Agent"];

    // Попытка 1: классический синхронный запрос
    NSHTTPURLResponse *resp = nil;
    NSError *err = nil;
    NSData *data = [NSURLConnection sendSynchronousRequest:req
                                         returningResponse:&resp
                                                    error:&err];

    if (data && resp && resp.statusCode == 200) {
        NSLog(@"[RSDataStore] %@: ОК статус %ld, байт %lu",
              name, (long)resp.statusCode, (unsigned long)data.length);
        return data;
    }

    NSLog(@"[RSDataStore] %@: попытка 1 не удалась — статус %@, байт %lu, ошибка %@ (%ld)",
          name,
          resp ? [NSString stringWithFormat:@"%ld", (long)resp.statusCode] : @"нет",
          data ? (unsigned long)data.length : 0UL,
          err ? err.domain : @"-",
          err ? (long)err.code : 0L);

    // Попытка 2: резервный путь — важно при err==nil && data==nil
    NSData *data2 = [NSData dataWithContentsOfURL:url];
    if (data2 && data2.length > 0) {
        NSLog(@"[RSDataStore] %@: попытка 2 (dataWithContentsOfURL) ОК, байт %lu",
              name, (unsigned long)data2.length);
        return data2;
    }

    NSLog(@"[RSDataStore] %@: попытка 2 тоже не удалась", name);
    return nil;
}

#pragma mark - Загрузка каталога: цепочка источников

- (void)fetchCatalogInternal:(void (^)(NSArray *, NSString *))completion {
    NSArray *sources = @[ CATALOG_URL ];
    [self trySources:sources index:0 completion:completion];
}

// Перебирает источники. На успех — записывает каталог в стор, кэширует,
// постит уведомление на main-потоке и отдаёт в completion ровно один раз.
- (void)trySources:(NSArray *)sources
             index:(NSUInteger)index
        completion:(void (^)(NSArray *, NSString *))completion {

    // Сетевые источники исчерпаны — локальные
    if (index >= sources.count) {
        NSLog(@"[RSDataStore] сетевые источники исчерпаны — беру локальные");
        NSMutableArray *local = [self loadLocalCatalog];
        NSMutableArray *apps = [self normalizeApps:local];

        dispatch_async(dispatch_get_main_queue(), ^{
            if (apps.count > 0) {
                [self storeApps:apps];
                [self postCatalogUpdated];
                if (completion) completion(apps, @"Нет связи — показан сохранённый каталог");
            } else {
                if (completion) completion(nil, @"Каталог пуст и не удалось обновиться");
            }
        });
        return;
    }

    NSString *urlString = [sources objectAtIndex:index];
    NSString *sourceName = @"GitHub";

    NSLog(@"[RSDataStore] запрос [%lu/%lu] %@: %@",
          (unsigned long)(index + 1), (unsigned long)sources.count,
          sourceName, urlString);

    dispatch_async(dispatch_get_global_queue(DISPATCH_QUEUE_PRIORITY_DEFAULT, 0), ^{
        NSData *data = [self fetchData:urlString sourceName:sourceName];

        if (!data) {
            [self trySources:sources index:index + 1 completion:completion];
            return;
        }

        id obj = [NSJSONSerialization JSONObjectWithData:data
                                                 options:NSJSONReadingMutableContainers
                                                   error:nil];
        if (!obj || ![obj isKindOfClass:[NSArray class]]) {
            NSLog(@"[RSDataStore] %@: ответ не json (возможно, HTML-страница)", sourceName);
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
            [self storeApps:apps];
            [self postCatalogUpdated];
            if (completion) completion(apps, nil);
        });
    });
}

@end
