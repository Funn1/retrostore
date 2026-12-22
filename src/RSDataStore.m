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
#import "RSLang.h"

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
    BOOL _loading;                        // идёт ли загрузка прямо сейчас
    NSMutableArray *_pendingCompletions;  // очередь ожидающих вызовов
}

- (NSMutableArray *)normalizeApps:(NSArray *)apps;
- (NSString *)normalizedAssetURL:(NSString *)link;
- (void)storeApps:(NSArray *)apps;
- (void)startOrJoinLoad:(void (^)(NSArray *apps, NSError *error))completion;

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
        _pendingCompletions = [[NSMutableArray alloc] init];
    }
    return self;
}

- (void)dealloc {
    [_apps release];
    [_featuredApps release];
    [_pendingCompletions release];
    [super dealloc];
}

#pragma mark - Публичный API (по RSDataStore.h)

// Один поток загрузки на весь процесс: повторные вызовы встают в очередь
// и получают тот же результат. Раньше два параллельных вызова гоняли сеть
// и постинг уведомлений дважды.
+ (void)loadCatalogWithCompletion:(void (^)(NSArray *apps, NSError *error))completion {
    [[RSDataStore sharedStore] startOrJoinLoad:completion];
}

- (void)startOrJoinLoad:(void (^)(NSArray *apps, NSError *error))completion {
    // ВАЖНО: блок, пришедший аргументом, живёт на СТЕКЕ вызывающего метода.
    // addObject: делает retain, но для стекового блока это пустой жест —
    // когда кадр стека умирает (viewDidLoad вернулся), память блока
    // перезаписывается. Вызов такого блока позже = SIGSEGV в libobjc
    // (это и был краш билда 9b7ebe1). Поэтому только [copy] — на кучу.
    if (_loading) {
        if (completion) [_pendingCompletions addObject:[completion copy]];
        return;
    }

    _loading = YES;
    [_pendingCompletions release];
    _pendingCompletions = [[NSMutableArray alloc] init];
    if (completion) [_pendingCompletions addObject:[completion copy]];

    [self fetchCatalogInternal:^(NSArray *loaded, NSString *message) {
        NSArray *waiting = [[_pendingCompletions copy] autorelease];
        [_pendingCompletions release];
        _pendingCompletions = nil;
        _loading = NO;

        if (loaded && loaded.count > 0) {
            for (void (^block)(NSArray *, NSError *) in waiting) block(loaded, nil);
        } else {
            NSString *msg = message ?: @"Не удалось загрузить каталог";
            NSError *err = [NSError errorWithDomain:@"RetroStore" code:1001
                          userInfo:[NSDictionary dictionaryWithObject:msg
                                                              forKey:NSLocalizedDescriptionKey]];
            for (void (^block)(NSArray *, NSError *) in waiting) block(nil, err);
        }
    }];
}

// ГЕТТЕРЫ С ЗАЩИТОЙ: если ivar повреждён (over-release где-то выше),
// вместо краша — строка в лог с классом повреждения.
- (NSArray *)allApps {
    if (![_apps isKindOfClass:[NSArray class]]) {
        NSLog(@"[RSDataStore] ПОВРЕЖДЕНИЕ: _apps имеет класс %@ вместо массива",
              NSStringFromClass([_apps class]));
        return [NSArray array];
    }
    return [NSArray arrayWithArray:_apps];
}

// ВАЖНО: ivar обязан ВЛАДЕТЬ своим массивом. Раньше здесь был
// [NSMutableArray arrayWithArray:] без retain — автозащищённый объект
// умирал в конце runloop-цикла, _apps указывал на мёртвую память,
// и первый же for-in падал с unrecognized selector.
- (void)setAllApps:(NSArray *)apps {
    if (![apps isKindOfClass:[NSArray class]]) {
        NSLog(@"[RSDataStore] ПОВРЕЖДЕНИЕ: в setAllApps передан %@ вместо массива",
              NSStringFromClass([apps class]));
        apps = [NSArray array];
    }
    [_apps release];
    _apps = [[NSMutableArray alloc] initWithArray:apps];
}

- (NSArray *)featuredApps {
    if (![_featuredApps isKindOfClass:[NSArray class]]) {
        NSLog(@"[RSDataStore] ПОВРЕЖДЕНИЕ: _featuredApps имеет класс %@ вместо массива",
              NSStringFromClass([_featuredApps class]));
        return [NSArray array];
    }
    return [NSArray arrayWithArray:_featuredApps];
}

- (void)setFeaturedApps:(NSArray *)apps {
    if (![apps isKindOfClass:[NSArray class]]) {
        NSLog(@"[RSDataStore] ПОВРЕЖДЕНИЕ: в setFeaturedApps передан %@ вместо массива",
              NSStringFromClass([apps class]));
        apps = [NSArray array];
    }
    [_featuredApps release];
    _featuredApps = [[NSMutableArray alloc] initWithArray:apps];
}

- (NSArray *)categoryNames {
    NSMutableArray *names = [NSMutableArray array];
    if (![_apps isKindOfClass:[NSArray class]]) {
        NSLog(@"[RSDataStore] ПОВРЕЖДЕНИЕ: _apps имеет класс %@ вместо массива",
              NSStringFromClass([_apps class]));
        return names;
    }
    for (id obj in _apps) {
        if (![obj isKindOfClass:[NSDictionary class]]) {
            NSLog(@"[RSDataStore] ПОВРЕЖДЕНИЕ: элемент каталога имеет класс %@ вместо NSDictionary",
                  NSStringFromClass([obj class]));
            continue;
        }
        NSString *cat = [obj objectForKey:@"category"];
        if ([cat isKindOfClass:[NSString class]] && cat.length > 0
            && ![names containsObject:cat]) {
            [names addObject:cat];
        }
    }
    return names;
}

- (NSArray *)appsForCategory:(NSString *)category {
    NSMutableArray *result = [NSMutableArray array];
    if (!category || category.length == 0) {
        return [NSArray arrayWithArray:[self allApps]];
    }
    if (![_apps isKindOfClass:[NSArray class]]) {
        NSLog(@"[RSDataStore] ПОВРЕЖДЕНИЕ: _apps имеет класс %@ вместо массива (запрошена категория %@)",
              NSStringFromClass([_apps class]), category);
        return result;
    }
    for (id obj in _apps) {
        if (![obj isKindOfClass:[NSDictionary class]]) {
            NSLog(@"[RSDataStore] ПОВРЕЖДЕНИЕ: элемент каталога имеет класс %@ вместо NSDictionary",
                  NSStringFromClass([obj class]));
            continue;
        }
        NSString *cat = [obj objectForKey:@"category"];
        if ([cat isKindOfClass:[NSString class]] && [cat isEqualToString:category]) {
            [result addObject:obj];
        }
    }
    return result;
}

#pragma mark - Запись каталога в стор

- (void)storeApps:(NSArray *)apps {
    if (![apps isKindOfClass:[NSArray class]]) {
        NSLog(@"[RSDataStore] ПОВРЕЖДЕНИЕ: в storeApps передан %@ вместо массива",
              NSStringFromClass([apps class]));
        return;
    }

    [self setAllApps:apps];

    NSMutableArray *featured = [NSMutableArray array];
    for (id obj in apps) {
        if (![obj isKindOfClass:[NSDictionary class]]) continue;
        id flag = [obj objectForKey:@"featured"];
        BOOL want = NO;
        if ([flag isKindOfClass:[NSNumber class]]) {
            want = [flag boolValue];
        } else if ([flag isKindOfClass:[NSString class]]) {
            want = [(NSString *)flag boolValue]
                || [(NSString *)flag isEqualToString:@"true"];
        }
        if (want) [featured addObject:obj];
    }
    if (featured.count == 0 && apps.count > 0) {
        // Если в каталоге нет поля featured — берём первые пять для слайдера
        for (NSUInteger i = 0; i < apps.count && i < 5; i++) {
            [featured addObject:[apps objectAtIndex:i]];
        }
    }
    [self setFeaturedApps:featured];

    NSLog(@"[RSDataStore] в сторе: %lu приложений, %lu избранных",
          (unsigned long)apps.count, (unsigned long)featured.count);
}

#pragma mark - Нормализация ссылок

// Относительные ссылки из apps.json достраиваются до ASSETS_BASE.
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

// Строит НОВЫЙ массив с НОВЫМИ мутабельными словарями. Здесь же делается
// локализация каталога: если у записи есть name_en / desc_en, в копию
// подставляется текст нужного языка. Все пути загрузки (сеть, кэш,
// dev-файл, бандл) проходят через этот метод, поэтому экраны править
// не нужно — они как читали name/desc, так и читают, но получают
// уже выбранный язык. Смена языка у приложения идёт перезапуском,
// значит язык на момент загрузки каталога фиксирован — инъекция корректна.
- (NSMutableArray *)normalizeApps:(NSArray *)apps {
    NSMutableArray *result = [NSMutableArray array];
    if (![apps isKindOfClass:[NSArray class]]) return result;

    for (id obj in apps) {
        if (![obj isKindOfClass:[NSDictionary class]]) continue;

        NSMutableDictionary *app = [NSMutableDictionary dictionaryWithDictionary:(NSDictionary *)obj];

        // Локализация имени и описания. Категорию НЕ трогаем: фильтры,
        // группы и счётчики работают по русским ключам из JSON, а на экране
        // её переводит RSDisplayCategory. Если *_en нет или пустой —
        // остаётся русский текст, ничего не ломается.
        NSString *nameRu = app[@"name"];
        NSString *nameEn = app[@"name_en"];
        if ([nameRu isKindOfClass:[NSString class]]
            && [nameEn isKindOfClass:[NSString class]] && nameEn.length > 0) {
            app[@"name"] = RSSTR(nameRu, nameEn);
        }

        NSString *descRu = app[@"desc"];
        NSString *descEn = app[@"desc_en"];
        if ([descRu isKindOfClass:[NSString class]]
            && [descEn isKindOfClass:[NSString class]] && descEn.length > 0) {
            app[@"desc"] = RSSTR(descRu, descEn);
        }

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

// Попытка 1 — sendSynchronousRequest (на этом телефоне падает молча),
// попытка 2 — dataWithContentsOfURL (другой путь в CFNetwork, выручает).
// У dataWithContentsOfURL нет таймаута: при мёртвой сети висит до 60 секунд.
// Это дешевле, чем потеря каталога, поэтому оставлено.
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
