// RSDataStore.m
#import "RSDataStore.h"
#import "RSTheme.h"

// --- КОНФИГУРАЦИЯ URL ---
#ifndef CATALOG_URL
#define CATALOG_URL @"https://raw.githubusercontent.com/Funn1/retrostore-web/main/apps.json"
#endif
#ifndef CATALOG_URL_MIRROR
#define CATALOG_URL_MIRROR @"https://drive.google.com/uc?export=download&id=1h_JpbGvUIjVpjsH-w-SsF14IXcD0-CC5"
#endif
#ifndef CATALOG_DATA
#define CATALOG_DATA [[NSSearchPathForDirectoriesInDomains(NSCachesDirectory, NSUserDomainMask, YES) lastObject] stringByAppendingPathComponent:@"catalog.json"]
#endif

// --- ВСПОМОГАТЕЛЬНАЯ ФУНКЦИЯ ЗАГРУЗКИ (Синхронная, но вызывается в фоне) ---
static NSData *RSFetchURL(NSString *urlString) {
    NSURL *url = [NSURL URLWithString:urlString];
    if (!url) {
        NSLog(@"RSDataStore: Invalid URL %@", urlString);
        return nil;
    }
    NSError *err = nil;
    // options:0 означает, что мы читаем сразу в память. Для больших файлов лучше потоково, но для каталога ок.
    NSData *data = [NSData dataWithContentsOfURL:url options:0 error:&err];
    if (err) {
        NSLog(@"RSDataStore: Fetch error %@", err);
    }
    return data;
}

@interface RSDataStore ()
// ВНУТРЕННЕЕ ХРАНИЛИЩЕ: всегда изменяемые массивы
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
        // Инициализируем пустыми изменяемыми массивами
        _featuredApps = [[NSMutableArray alloc] init];
        _allApps = [[NSMutableArray alloc] init];
    }
    return self;
}

- (void)dealloc {
    // MRC: освобождаем память
    [_featuredApps release];
    [_allApps release];
    [super dealloc];
}

#pragma mark - Сеттеры (MRC Safe)

- (void)setFeaturedApps:(NSArray *)apps {
    if (_featuredApps != apps) {
        [_featuredApps release];
        // Принимаем NSArray, внутри делаем mutableCopy для удобства работы
        _featuredApps = [apps mutableCopy];
        if (!_featuredApps) {
            _featuredApps = [[NSMutableArray alloc] init];
        }
        // Уведомляем UI об обновлении
        [[NSNotificationCenter defaultCenter] postNotificationName:RSCatalogUpdatedNotification object:self];
    }
}

- (void)setAllApps:(NSArray *)apps {
    if (_allApps != apps) {
        [_allApps release];
        _allApps = [apps mutableCopy];
        if (!_allApps) {
            _allApps = [[NSMutableArray alloc] init];
        }
        [[NSNotificationCenter defaultCenter] postNotificationName:RSCatalogUpdatedNotification object:self];
    }
}

#pragma mark - Геттеры

- (NSArray *)featuredApps {
    return _featuredApps;
}

- (NSArray *)allApps {
    return _allApps;
}

#pragma mark - Логика категорий (ИСПРАВЛЕНО: методы добавлены)

- (NSArray *)categoryNames {
    // Собираем уникальные категории
    NSMutableSet *uniqueCategories = [NSMutableSet set];
    for (NSDictionary *app in _allApps) {
        if (![app isKindOfClass:[NSDictionary class]]) continue;
        
        NSString *cat = [app objectForKey:@"category"];
        if (cat && cat.length > 0) {
            [uniqueCategories addObject:cat];
        }
    }
    
    // Сортируем по алфавиту для красивого списка
    NSArray *sorted = [[uniqueCategories allObjects] sortedArrayUsingSelector:@selector(localizedCaseInsensitiveCompare:)];
    return sorted;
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
    
    // MRC: возвращаем autorelease, чтобы вызывающий код не делал release
    return [result autorelease];
}

#pragma mark - Нормализация данных

+ (NSArray *)RSNormalizeApps:(NSArray *)raw {
    if (!raw || ![raw isKindOfClass:[NSArray class]]) {
        return [NSArray array];
    }

    NSMutableArray *res = [[NSMutableArray alloc] initWithCapacity:raw.count];

    for (NSDictionary *item in raw) {
        if (![item isKindOfClass:[NSDictionary class]]) continue;

        NSMutableDictionary *app = [item mutableCopy];

        // Name
        NSString *name = [app objectForKey:@"name"];
        if (!name || name.length == 0) name = @"Без названия";
        app[@"name"] = name;

        // Category
        NSString *cat = [app objectForKey:@"category"];
        if (!cat || cat.length == 0) cat = @"Разное";
        app[@"category"] = cat;

        // Size
        NSString *size = [app objectForKey:@"size"];
        if (!size || size.length == 0) size = @"54 МБ";
        app[@"size"] = size;

        // Icon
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

        // Desc
        NSString *desc = [app objectForKey:@"desc"];
        if (!desc) desc = @"";
        app[@"desc"] = desc;

        [res addObject:[app copy]];
        [app release];
    }

    return [res autorelease];
}

#pragma mark - Загрузка данных

+ (void)loadCatalogWithCompletion:(void (^)(NSArray *apps, NSError *error))completion {
    // 1. Пробуем загрузить из локального кэша
    NSData *local = [NSData dataWithContentsOfFile:CATALOG_DATA];
    if (local) {
        NSError *err = nil;
        NSArray *apps = [NSJSONSerialization JSONObjectWithData:local options:0 error:&err];
        if (apps && [apps isKindOfClass:[NSArray class]]) {
            NSLog(@"RSDataStore: Loaded from cache");
            if (completion) completion([self RSNormalizeApps:apps], nil);
            
            // Фоновая проверка обновлений
            dispatch_async(dispatch_get_global_queue(DISPATCH_QUEUE_PRIORITY_DEFAULT, 0), ^{
                [self fetchRemoteCatalog];
            });
            return;
        } else {
            NSLog(@"RSDataStore: Cache JSON invalid, error: %@", err);
        }
    }

    // 2. Если кэша нет или он битый -> грузим в фоне
    dispatch_async(dispatch_get_global_queue(DISPATCH_QUEUE_PRIORITY_DEFAULT, 0), ^{
        [self fetchRemoteCatalogWithCompletion:completion];
    });
}

+ (void)fetchRemoteCatalogWithCompletion:(void (^)(NSArray *apps, NSError *error))completion {
    NSData *data = RSFetchURL(CATALOG_URL);
    
    // Если основной URL не сработал, пробуем зеркало
    if (!data) {
        NSLog(@"RSDataStore: Primary URL failed, trying mirror...");
        data = RSFetchURL(CATALOG_URL_MIRROR);
    }

    if (data) {
        NSError *err = nil;
        NSArray *apps = [NSJSONSerialization JSONObjectWithData:data options:0 error:&err];
        
        if (apps && [apps isKindOfClass:[NSArray class]]) {
            apps = [self RSNormalizeApps:apps];

            // Сохраняем в кэш для следующего раза
            NSString *cachePath = [NSSearchPathForDirectoriesInDomains(NSCachesDirectory, NSUserDomainMask, YES) lastObject];
            if (![[NSFileManager defaultManager] fileExistsAtPath:cachePath]) {
                [[NSFileManager defaultManager] createDirectoryAtPath:cachePath withIntermediateDirectories:YES attributes:nil error:NULL];
            }
            
            if ([data writeToFile:CATALOG_DATA atomically:YES]) {
                NSLog(@"RSDataStore: JSON saved to cache");
            } else {
                NSLog(@"RSDataStore: Failed to write cache");
            }

            if (completion) completion(apps, nil);
            return;
        } else {
            NSLog(@"RSDataStore: JSON parse error: %@", err);
        }
    }

    // Если ничего не получилось
    if (completion) {
        NSError *failError = [NSError errorWithDomain:@"RSDataStore" code:-1 userInfo:@{NSLocalizedDescriptionKey: @"Не удалось загрузить каталог приложений"}];
        completion(nil, failError);
    }
}

+ (void)fetchRemoteCatalog {
    [self fetchRemoteCatalogWithCompletion:nil];
}

@end
