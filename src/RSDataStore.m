#import "RSDataStore.h"
#import "RSInstalled.h"

NSString *const RSCatalogUpdatedNotification = @"RSCatalogUpdatedNotification";

// ОСНОВНОЙ источник — твой сайт на uCoz по HTTP. GitHub на устройстве
// недоступен в принципе: он требует TLS 1.2, а iOS 6 умеет только TLS 1.0.
#define CATALOG_URL @"http://funn-rom.my1.ru/apps/apps.json"
// Запасной — GitHub (сработает на Mac-сборке, на устройстве всегда мёртв)
#define CATALOG_URL_GITHUB @"https://raw.githubusercontent.com/Funn1/retrostore-web/main/apps.json"
// Локальный кэш каталога на телефоне
#define CATALOG_DATA @"/var/mobile/Library/Caches/retrostore_catalog.json"

// Сколько секунд ждём каждый источник, прежде чем переключаться на следующий
#define RS_NET_TIMEOUT 8.0


// --- Загрузка по URL (синхронная, вызывается только в фоне) ---
static NSData *RSFetchURL(NSString *urlString) {
    NSURL *url = [NSURL URLWithString:urlString];
    if (!url) {
        NSLog(@"RSDataStore: невалидный URL %@", urlString);
        return nil;
    }

    NSMutableURLRequest *req = [NSMutableURLRequest requestWithURL:url];
    [req setTimeoutInterval:RS_NET_TIMEOUT];
    [req setCachePolicy:NSURLRequestReloadIgnoringLocalCacheData];

    NSURLResponse *resp = nil;
    NSError *err = nil;
    NSData *data = [NSURLConnection sendSynchronousRequest:req returningResponse:&resp error:&err];

    if (!data) {
        NSLog(@"RSDataStore: запрос %@ провалился: %@", urlString, err.localizedDescription);
        RSLogLine([NSString stringWithFormat:@"RSDataStore: %@ провалился: %@", urlString, err.localizedDescription]);
    } else {
        NSInteger status = 0;
        if ([resp isKindOfClass:[NSHTTPURLResponse class]]) {
            status = [(NSHTTPURLResponse *)resp statusCode];
        }
        NSLog(@"RSDataStore: запрос %@ OK, байт: %u, статус: %d",
              urlString, (unsigned)data.length, (int)status);
        RSLogLine([NSString stringWithFormat:@"RSDataStore: %@ OK, байт: %u, статус: %d",
                   urlString, (unsigned)data.length, (int)status]);
    }
    return data;
}

@implementation RSDataStore {
    NSMutableArray *_featuredApps;
    NSMutableArray *_allApps;
}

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

#pragma mark - Заливка каталога в стор

// Заполняет данные и дёргает РОВНО ОДНО уведомление — раньше каждый из
// двух сеттеров дёргал своё, и экран перерисовывался дважды с пересборкой слайдера.
- (void)applyCatalog:(NSArray *)normalizedApps {
    NSArray *featured = nil;
    if (normalizedApps.count > 0) {
        NSUInteger n = normalizedApps.count < 5 ? normalizedApps.count : 5;
        featured = [normalizedApps subarrayWithRange:NSMakeRange(0, n)];
    } else {
        featured = [NSArray array];
    }

    [_allApps release];
    _allApps = [normalizedApps mutableCopy];
    if (!_allApps) _allApps = [[NSMutableArray alloc] init];

    [_featuredApps release];
    _featuredApps = [featured mutableCopy];
    if (!_featuredApps) _featuredApps = [[NSMutableArray alloc] init];

    NSLog(@"RSDataStore: каталог применён, всего: %u, в слайдере: %u",
          (unsigned)normalizedApps.count, (unsigned)featured.count);
    RSLogLine([NSString stringWithFormat:@"RSDataStore: каталог применён, всего: %u, в слайдере: %u",
               (unsigned)normalizedApps.count, (unsigned)featured.count]);

    [[NSNotificationCenter defaultCenter] postNotificationName:RSCatalogUpdatedNotification object:self];
}

#pragma mark - Сеттеры

- (void)setFeaturedApps:(NSArray *)apps {
    if (_featuredApps != apps) {
        [_featuredApps release];
        _featuredApps = [apps mutableCopy];
        if (!_featuredApps) {
            _featuredApps = [[NSMutableArray alloc] init];
        }
    }
}

- (void)setAllApps:(NSArray *)apps {
    if (_allApps != apps) {
        [_allApps release];
        _allApps = [apps mutableCopy];
        if (!_allApps) {
            _allApps = [[NSMutableArray alloc] init];
        }
    }
}

#pragma mark - Геттеры

- (NSArray *)featuredApps {
    return _featuredApps;
}

- (NSArray *)allApps {
    return _allApps;
}

#pragma mark - Категории

- (NSArray *)categoryNames {
    NSMutableSet *uniqueCategories = [NSMutableSet set];
    for (NSDictionary *app in _allApps) {
        if (![app isKindOfClass:[NSDictionary class]]) continue;
        NSString *cat = [app objectForKey:@"category"];
        if (cat && cat.length > 0) {
            [uniqueCategories addObject:cat];
        }
    }
    return [[uniqueCategories allObjects] sortedArrayUsingSelector:@selector(localizedCaseInsensitiveCompare:)];
}

- (NSArray *)appsForCategory:(NSString *)category {
    NSMutableArray *result = [[NSMutableArray alloc] init];
    for (NSDictionary *app in _allApps) {
        if (![app isKindOfClass:[NSDictionary class]]) continue;
        NSString *appCat = [app objectForKey:@"category"];
        if ([appCat isEqualToString:category]) {
            [result addObject:app];
        }
    }
    return [result autorelease];
}

#pragma mark - Нормализация

+ (NSArray *)RSNormalizeApps:(NSArray *)raw {
    if (!raw || ![raw isKindOfClass:[NSArray class]]) {
        return [NSArray array];
    }

    NSMutableArray *res = [[NSMutableArray alloc] initWithCapacity:raw.count];

    for (NSDictionary *item in raw) {
        if (![item isKindOfClass:[NSDictionary class]]) continue;

        NSMutableDictionary *app = [item mutableCopy];

        NSString *name = [app objectForKey:@"name"];
        if (!name || name.length == 0) name = @"Без названия";
        [app setObject:name forKey:@"name"];

        NSString *cat = [app objectForKey:@"category"];
        if (!cat || cat.length == 0) cat = @"Разное";
        [app setObject:cat forKey:@"category"];

        NSString *size = [app objectForKey:@"size"];
        if (!size || size.length == 0) size = @"54 МБ";
        [app setObject:size forKey:@"size"];

        // Относительные пути картинок ведём на uCoz (HTTP): GitHub на iOS 6
        // недоступен из-за TLS. Полные ссылки оставляем как есть — их
        // RSImageForIcon сам перезеркалит на uCoz при неудаче.
        NSString *icon = [app objectForKey:@"icon"];
        if (icon && icon.length > 0) {
            if (![icon hasPrefix:@"http"]) {
                if ([icon hasPrefix:@"/"]) icon = [icon substringFromIndex:1];
                icon = [@"http://funn-rom.my1.ru/" stringByAppendingString:icon];
            }
            [app setObject:icon forKey:@"icon"];
        } else {
            [app setObject:@"http://funn-rom.my1.ru/placeholder.png" forKey:@"icon"];
        }

        // Скриншоты — та же история, что с иконкой: относительные пути
        // приводим к uCoz, иначе на устройстве они не загрузятся
        NSArray *shots = [app objectForKey:@"screenshots"];
        if ([shots isKindOfClass:[NSArray class]] && shots.count > 0) {
            NSMutableArray *fixed = [NSMutableArray array];
            for (NSString *s in shots) {
                if (![s isKindOfClass:[NSString class]] || s.length == 0) continue;
                if (![s hasPrefix:@"http"]) {
                    NSString *t = [s hasPrefix:@"/"] ? [s substringFromIndex:1] : s;
                    s = [@"http://funn-rom.my1.ru/" stringByAppendingString:t];
                }
                [fixed addObject:s];
            }
            [app setObject:fixed forKey:@"screenshots"];
        }

        NSString *desc = [app objectForKey:@"desc"];
        if (!desc) desc = @"";
        [app setObject:desc forKey:@"desc"];

        [res addObject:[app copy]];
        [app release];
    }

    return [res autorelease];
}

#pragma mark - Загрузка каталога

+ (void)loadCatalogWithCompletion:(void (^)(NSArray *apps, NSError *error))completion {
    // Сначала кэш с прошлого запуска — мгновенный старт
    NSData *local = [NSData dataWithContentsOfFile:CATALOG_DATA];
    if (local && local.length > 0) {
        NSError *err = nil;
        NSArray *apps = [NSJSONSerialization JSONObjectWithData:local options:0 error:&err];
        if (apps && [apps isKindOfClass:[NSArray class]]) {
            NSLog(@"RSDataStore: показ из кэша (%u записей)", (unsigned)apps.count);
            NSArray *normalized = [self RSNormalizeApps:apps];
            [[self sharedStore] applyCatalog:normalized];
            if (completion) completion(normalized, nil);

            // В фоне тихо обновляем с сервера
            dispatch_async(dispatch_get_global_queue(DISPATCH_QUEUE_PRIORITY_DEFAULT, 0), ^{
                [self fetchRemoteCatalog];
            });
            return;
        } else {
            NSLog(@"RSDataStore: кэш битый, идём в сеть: %@", err);
        }
    } else {
        NSLog(@"RSDataStore: кэша нет, идём в сеть");
    }

    // Кэша нет — грузим с сервера
    dispatch_async(dispatch_get_global_queue(DISPATCH_QUEUE_PRIORITY_DEFAULT, 0), ^{
        [self fetchRemoteCatalogWithCompletion:completion];
    });
}

+ (void)fetchRemoteCatalogWithCompletion:(void (^)(NSArray *apps, NSError *error))completion {
    // Порядок: сначала uCoz (HTTP — единственное, что открывается на iOS 6),
    // потом GitHub (для Mac-сборки)
    NSData *data = RSFetchURL(CATALOG_URL);
    if (!data) {
        NSLog(@"RSDataStore: uCoz не сработал, пробуем GitHub");
        RSLogLine(@"RSDataStore: uCoz не сработал, пробуем GitHub");
        data = RSFetchURL(CATALOG_URL_GITHUB);
    }

    if (data) {
        // Показываем начало ответа — сразу видно, JSON это или HTML-страница
        NSString *head = [[NSString alloc] initWithData:[data subdataWithRange:NSMakeRange(0, MIN(120, data.length))] encoding:NSUTF8StringEncoding];
        NSLog(@"RSDataStore: начало ответа: %@", head);
        RSLogLine([NSString stringWithFormat:@"RSDataStore: начало ответа: %@", head]);
        [head release];

        NSError *err = nil;
        NSArray *apps = [NSJSONSerialization JSONObjectWithData:data options:0 error:&err];

        if (apps && [apps isKindOfClass:[NSArray class]]) {
            NSArray *normalized = [self RSNormalizeApps:apps];

            // Кэшируем для следующего запуска
            [data writeToFile:CATALOG_DATA atomically:YES];
            NSLog(@"RSDataStore: каталог с сервера сохранён в кэш");

            dispatch_async(dispatch_get_main_queue(), ^{
                [[self sharedStore] applyCatalog:normalized];
                if (completion) completion(normalized, nil);
            });
            return;
        } else {
            NSLog(@"RSDataStore: JSON не разобрался: %@ (скорее всего, сервер отдал HTML)", err);
            RSLogLine([NSString stringWithFormat:@"RSDataStore: JSON не разобрался: %@ (сервер отдал HTML?)", err]);
        }
    }

    if (completion) {
        NSError *failError = [NSError errorWithDomain:@"RSDataStore" code:-1
                                             userInfo:[NSDictionary dictionaryWithObject:@"Не удалось загрузить каталог приложений"
                                                                                  forKey:NSLocalizedDescriptionKey]];
        completion(nil, failError);
    }
}

+ (void)fetchRemoteCatalog {
    [self fetchRemoteCatalogWithCompletion:nil];
}

@end
