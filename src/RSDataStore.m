#import "RSDataStore.h"
#import "RSInstalled.h"

NSString * const RSCatalogUpdatedNotification = @"RSCatalogUpdated";

// ССЫЛКА НА КАТАЛОГ: сначала raw, при неудаче — зеркало jsDelivr
#define CATALOG_URL        @"https://raw.githubusercontent.com/Funn1/retrostore-web/main/apps.json"
#define CATALOG_URL_MIRROR @"https://cdn.jsdelivr.net/gh/Funn1/retrostore-web@main/apps.json"

// Локальная копия каталога: показываем её мгновенно при запуске
#define CATALOG_CACHE @"/var/mobile/Library/RetroStore/catalog.json"

@implementation RSDataStore {
    NSArray *_apps;
}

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
        _apps = [[NSArray array] retain];
        [self loadFallback];
        [self loadCache];
        [self loadCatalog];
    }
    return self;
}

- (void)dealloc {
    [_apps release];
    [super dealloc];
}

- (void)loadFallback {
    [_apps release];
    _apps = [[NSArray arrayWithObjects:
              [NSDictionary dictionaryWithObjectsAndKeys:
               @"Doodle Jump", @"name", @"1.6", @"version",
               @"12 МБ", @"size", @"Игры", @"category",
               @"", @"icon", @"", @"url", @"", @"desc", nil],
              [NSDictionary dictionaryWithObjectsAndKeys:
               @"Angry Birds", @"name", @"3.1", @"version",
               @"25 МБ", @"size", @"Игры", @"category",
               @"", @"icon", @"", @"url", @"", @"desc", nil],
              [NSDictionary dictionaryWithObjectsAndKeys:
               @"Converter", @"name", @"2.0", @"version",
               @"3 МБ", @"size", @"Утилиты", @"category",
               @"", @"icon", @"", @"url", @"", @"desc", nil],
              nil] retain];
}

// Мгновенный старт: каталог с прошлого запуска с диска
- (void)loadCache {
    NSDictionary *cache = [NSDictionary dictionaryWithContentsOfFile:CATALOG_CACHE];
    if (!cache) return;

    NSData *data = [NSData dataWithContentsOfFile:[cache objectForKey:@"data"]];
    if (!data) return;

    NSArray *parsed = [NSJSONSerialization JSONObjectWithData:data options:0 error:NULL];
    if ([parsed isKindOfClass:[NSArray class]] && parsed.count > 0) {
        [_apps release];
        _apps = [parsed retain];
    }
}

// Проверка обновлений: сравниваем версии установленных приложений с каталогом
- (void)checkUpdates {
    NSMutableArray *lines = [NSMutableArray array];

    for (NSDictionary *a in _apps) {
        NSString *catVer = [a objectForKey:@"version"];
        if (!catVer || catVer.length == 0) continue;

        NSString *instVer = RSInstalledVersionForApp(a);
        if (!instVer) continue;

        // Версии различаются — есть обновление
        if ([instVer caseInsensitiveCompare:catVer] != NSOrderedSame) {
            [lines addObject:[NSString stringWithFormat:@"%@ — новая версия %@ (у вас %@)",
                              [a objectForKey:@"name"], catVer, instVer]];
        }
    }

    if (lines.count == 0) return;

    NSString *msg = [lines componentsJoinedByString:@"\n"];

    // Показываем чуть позже, чтобы алерт не встретил пользователя на первом кадре
    dispatch_after(dispatch_time(DISPATCH_TIME_NOW, 0.8 * NSEC_PER_SEC),
                   dispatch_get_main_queue(), ^{
        UIAlertView *al = [[UIAlertView alloc] initWithTitle:@"Доступны обновления"
                                                     message:msg
                                                    delegate:nil
                                           cancelButtonTitle:@"Ок"
                                           otherButtonTitles:nil];
        [al show];
        [al release];
    });
}

// Свежий каталог из сети + сохранение кэша на диск
- (void)loadCatalog {
    dispatch_async(dispatch_get_global_queue(DISPATCH_QUEUE_PRIORITY_DEFAULT, 0), ^{
        NSData *data = [NSData dataWithContentsOfURL:[NSURL URLWithString:CATALOG_URL]];
        if (!data) data = [NSData dataWithContentsOfURL:[NSURL URLWithString:CATALOG_URL_MIRROR]];

        if (data) {
            NSArray *parsed = [NSJSONSerialization JSONObjectWithData:data options:0 error:NULL];
            if ([parsed isKindOfClass:[NSArray class]] && parsed.count > 0) {
                // Сохраняем копию для мгновенного старта в следующий раз
                system("mkdir -p /var/mobile/Library/RetroStore");
                [data writeToFile:CATALOG_CACHE atomically:YES];

                dispatch_async(dispatch_get_main_queue(), ^{
                    [self->_apps release];
                    self->_apps = [parsed retain];
                    [[NSNotificationCenter defaultCenter] postNotificationName:RSCatalogUpdatedNotification object:nil];
                    [self checkUpdates];
                });
            }
        }
    });
}

- (NSArray *)allApps {
    return _apps;
}

- (NSArray *)featuredApps {
    return _apps.count > 4 ? [_apps subarrayWithRange:NSMakeRange(0, 4)] : _apps;
}

- (NSArray *)categoryNames {
    // Базовый список + все категории, которые реально встречаются в каталоге
    NSArray *fixed = [NSArray arrayWithObjects:
                      @"Игры", @"Приложения", @"Утилиты", @"Твики", @"Обои", nil];
    NSMutableArray *res = [NSMutableArray arrayWithArray:fixed];
    for (NSDictionary *a in _apps) {
        NSString *c = [a objectForKey:@"category"];
        if (c && c.length > 0 && ![res containsObject:c]) [res addObject:c];
    }
    return res;
}

- (NSArray *)categories {
    NSMutableArray *cats = [NSMutableArray array];
    for (NSDictionary *a in _apps) {
        NSString *c = [a objectForKey:@"category"];
        if (c && ![cats containsObject:c]) [cats addObject:c];
    }
    return cats;
}

- (NSArray *)appsForCategory:(NSString *)category {
    if (!category || [category isEqualToString:@"Все"]) return _apps;
    NSMutableArray *res = [NSMutableArray array];
    for (NSDictionary *a in _apps) {
        if ([[a objectForKey:@"category"] isEqualToString:category]) [res addObject:a];
    }
    return res;
}

@end
