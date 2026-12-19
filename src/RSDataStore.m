#import "RSDataStore.h"
#import "RSInstalled.h"
#include <string.h>

NSString * const RSCatalogUpdatedNotification = @"RSCatalogUpdated";

// ССЫЛКА НА КАТАЛОГ: сначала зеркало jsDelivr (стабильно из РФ),
// при неудаче — raw на GitHub
#define CATALOG_URL        @"https://cdn.jsdelivr.net/gh/Funn1/retrostore-web@main/apps.json"
#define CATALOG_URL_MIRROR @"https://raw.githubusercontent.com/Funn1/retrostore-web/main/apps.json"

// Локальная копия каталога: сырой JSON показываем мгновенно при запуске
#define CATALOG_DATA @"/var/mobile/Library/RetroStore/catalog.json"

// Журнал загрузки: видно каждый адрес, код ответа и ошибку
#define CATALOG_LOG "/var/mobile/Media/Downloads/RetroStore/catalog.log"

static void alog(NSString *line) {
    FILE *f = fopen(CATALOG_LOG, "a");
    if (f) {
        fprintf(f, "%s\n", [line UTF8String]);
        fclose(f);
    }
}

// Запрос с таймаутом и логом: URL, код ответа, объём или ошибка
static NSData *RSFetchURL(NSString *urlString) {
    alog([NSString stringWithFormat:@"catalog: запрос %@", urlString]);

    NSMutableURLRequest *req = [NSMutableURLRequest requestWithURL:[NSURL URLWithString:urlString]];
    [req setTimeoutInterval:15.0];

    NSURLResponse *resp = nil;
    NSError *err = nil;
    NSData *data = [NSURLConnection sendSynchronousRequest:req returningResponse:&resp error:&err];

    if (data) {
        NSInteger code = [(NSHTTPURLResponse *)resp statusCode];
        alog([NSString stringWithFormat:@"catalog: ответ код=%d, байт=%d", (int)code, (int)data.length]);
        if (code == 200) return data;
        alog(@"catalog: не-200, считаем неудачей");
        return nil;
    }

    alog([NSString stringWithFormat:@"catalog: ошибка %@ (код %ld)",
          err.localizedDescription ? err.localizedDescription : @"нет описания", (long)err.code]);
    return nil;
}

// Кодирование для подстановки в адрес (своё, без депрекейшенов)
static NSString *RSEscape(NSString *s) {
    static const char *ok = "ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789-_.~";
    NSMutableString *out = [NSMutableString string];
    NSData *bytes = [s dataUsingEncoding:NSUTF8StringEncoding];
    const unsigned char *p = (const unsigned char *)[bytes bytes];
    NSUInteger n = [bytes length];
    NSUInteger i;
    for (i = 0; i < n; i++) {
        unsigned char c = p[i];
        if (c < 128 && strchr(ok, c) != NULL) {
            [out appendFormat:@"%c", c];
        } else {
            [out appendFormat:@"%%%02X", c];
        }
    }
    return out;
}

// АВТОПОДХВАТ ОБЛАКОВ: ссылку «поделиться» превращаем в прямую.
// Google Drive, Dropbox — полностью автоматически; прочее идёт как есть.
static NSString *RSNormalizeDownloadURL(NSString *raw) {
    if (!raw || raw.length == 0) return raw;
    NSString *u = raw;

    // Google Drive: ссылка «поделиться» вида /file/d/ID/view
    NSRange fd = [u rangeOfString:@"/file/d/"];
    if (fd.location != NSNotFound) {
        NSString *tail = [u substringFromIndex:NSMaxRange(fd)];
        NSRange slash = [tail rangeOfString:@"/"];
        NSString *fid = (slash.location != NSNotFound)
            ? [tail substringToIndex:slash.location] : tail;
        if (fid.length > 0) {
            return [NSString stringWithFormat:
                    @"https://drive.google.com/uc?export=download&confirm=t&id=%@", fid];
        }
    }

    // Drive уже прямая, но без confirm=t — дописываем, иначе большие файлы не качаются
    if ([u hasPrefix:@"https://drive.google.com/uc?"] &&
        [u rangeOfString:@"confirm="].location == NSNotFound) {
        return [NSString stringWithFormat:@"%@&confirm=t", u];
    }

    // Dropbox: dl=0 → dl=1, либо дописываем параметр
    if ([u hasPrefix:@"https://www.dropbox.com/"] ||
        [u hasPrefix:@"https://dl.dropboxusercontent.com/"]) {
        if ([u rangeOfString:@"dl=1"].location != NSNotFound) return u;
        if ([u rangeOfString:@"dl=0"].location != NSNotFound) {
            return [u stringByReplacingOccurrencesOfString:@"dl=0" withString:@"dl=1"];
        }
        BOOL hasQuery = [u rangeOfString:@"?"].location != NSNotFound;
        return hasQuery ? [u stringByAppendingString:@"&dl=1"]
                        : [u stringByAppendingString:@"?dl=1"];
    }

    return u;
}

// Прогоняем каталог: каждое url пропускаем через автоподхват
static NSArray *RSNormalizeApps(NSArray *apps) {
    NSMutableArray *res = [NSMutableArray array];
    for (NSDictionary *a in apps) {
        if (![a isKindOfClass:[NSDictionary class]]) continue;
        NSMutableDictionary *m = [a mutableCopy];
        NSString *u = [m objectForKey:@"url"];
        if (u) [m setObject:RSNormalizeDownloadURL(u) forKey:@"url"];
        [res addObject:m];
        [m release];
    }
    return res;
}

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
    NSData *data = [NSData dataWithContentsOfFile:CATALOG_DATA];
    if (!data) return;

    NSArray *parsed = [NSJSONSerialization JSONObjectWithData:data options:0 error:NULL];
    if ([parsed isKindOfClass:[NSArray class]] && parsed.count > 0) {
        [_apps release];
        _apps = [RSNormalizeApps(parsed) retain];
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

// Свежий каталог из сети: пробуем оба адреса, пишем журнал,
// сохраняем сырой JSON в отдельный файл кэша
- (void)loadCatalog {
    dispatch_async(dispatch_get_global_queue(DISPATCH_QUEUE_PRIORITY_DEFAULT, 0), ^{
        alog(@"catalog: === старт загрузки ===");

        NSData *data = RSFetchURL(CATALOG_URL);
        if (!data) data = RSFetchURL(CATALOG_URL_MIRROR);

        if (!data) {
            alog(@"catalog: оба адреса недоступны, остаёмся на кэше/заглушке");
            return;
        }

        NSArray *parsed = [NSJSONSerialization JSONObjectWithData:data options:0 error:NULL];
        if (![parsed isKindOfClass:[NSArray class]] || parsed.count == 0) {
            alog(@"catalog: скачано, но JSON не разобрался — возможно, файл битый");
            return;
        }

        // Сохраняем копию для мгновенного старта в следующий раз
        system("mkdir -p /var/mobile/Library/RetroStore");
        [data writeToFile:CATALOG_DATA atomically:YES];
        alog([NSString stringWithFormat:@"catalog: каталог получен, приложений: %d, кэш записан", (int)parsed.count]);

        dispatch_async(dispatch_get_main_queue(), ^{
            [self->_apps release];
            self->_apps = [RSNormalizeApps(parsed) retain];
            [[NSNotificationCenter defaultCenter] postNotificationName:RSCatalogUpdatedNotification object:nil];
            [self checkUpdates];
        });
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
