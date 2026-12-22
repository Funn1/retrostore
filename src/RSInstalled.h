#import <Foundation/Foundation.h>
#import <UIKit/UIKit.h>
#include <stdio.h>

#define RS_INSTALLED_PLIST @"/var/mobile/Library/RetroStore/installed.plist"

#define RSInstalledChangedNotification @"RSInstalledChanged"

__attribute__((unused)) static void RSLogLine(NSString *line) {
    NSString *p = @"/var/mobile/Media/Downloads/RetroStore/app.log";
    NSString *out = [NSString stringWithFormat:@"%@\n", line];
    FILE *f = fopen([p UTF8String], "a");
    if (f) { fprintf(f, "%s", [out UTF8String]); fclose(f); }
}

#pragma mark - Индекс установленных бандлов

// Кэш сканирования: ключ (bundleId или имя, в нижнем регистре) -> Info.plist.
// Сканер смотрит ДВА места (iOS 6):
//   /Applications — deb-пакеты от root и системные приложения;
//   /var/mobile/Applications/<UUID>/*.app — песочница, куда AppSync
//     ставит .ipa. Каталоговые игры живут именно здесь.
static NSMutableDictionary *_rsInstalledIndex = nil;

// Индексирует один .app: читает Info.plist, добавляет ключи
static void RSIndexBundleAt(NSString *dir, NSString *entry, NSMutableArray *scanLog) {
    NSDictionary *info = [NSDictionary dictionaryWithContentsOfFile:
                          [dir stringByAppendingPathComponent:@"Info.plist"]];
    if (!info) {
        [scanLog addObject:[NSString stringWithFormat:@"  %@ — Info.plist не читается", dir]];
        return;
    }

    NSString *bid  = [info objectForKey:@"CFBundleIdentifier"];
    NSString *bn   = [info objectForKey:@"CFBundleName"];
    NSString *disp = [info objectForKey:@"CFBundleDisplayName"];
    [scanLog addObject:[NSString stringWithFormat:@"  %@ — id=%@, name=%@, disp=%@",
                        dir,
                        (bid && bid.length) ? bid : @"-",
                        (bn && bn.length) ? bn : @"-",
                        (disp && disp.length) ? disp : @"-"]];

    if (bid && bid.length > 0) {
        [_rsInstalledIndex setObject:info forKey:[bid lowercaseString]];
    }

    // Дополнительные ключи: имя бандла, отображаемое имя, исполняемый
    // файл, имя папки без .app — покрывают расхождения с каталогом
    NSString *dirBase = [entry stringByDeletingPathExtension];
    for (NSString *alias in [NSArray arrayWithObjects:bn, disp,
                             [info objectForKey:@"CFBundleExecutable"], dirBase, nil]) {
        if (alias && alias.length > 0) {
            NSString *key = [alias lowercaseString];
            if (![_rsInstalledIndex objectForKey:key]) {
                [_rsInstalledIndex setObject:info forKey:key];
            }
        }
    }
}

// Сканирует один корень: и .app прямо в нём, и внутри UUID-подпапок
static void RSScanRoot(NSString *root, NSMutableArray *scanLog) {
    NSFileManager *fm = [NSFileManager defaultManager];

    BOOL isDir = NO;
    if (![fm fileExistsAtPath:root isDirectory:&isDir] || !isDir) {
        [scanLog addObject:[NSString stringWithFormat:@"installed-scan: %@ — не существует", root]];
        return;
    }

    NSArray *entries = [fm contentsOfDirectoryAtPath:root error:nil];
    [scanLog addObject:[NSString stringWithFormat:@"installed-scan: %@ — %lu записей",
                        root, (unsigned long)entries.count]];

    for (NSString *entry in entries) {
        NSString *full = [root stringByAppendingPathComponent:entry];
        if ([entry.pathExtension isEqualToString:@"app"]) {
            RSIndexBundleAt(full, entry, scanLog);
            continue;
        }
        // UUID-папка песочницы: ищем .app внутри
        NSArray *inner = [fm contentsOfDirectoryAtPath:full error:nil];
        for (NSString *sub in inner) {
            if ([sub.pathExtension isEqualToString:@"app"]) {
                RSIndexBundleAt([full stringByAppendingPathComponent:sub], sub, scanLog);
            }
        }
    }
}

static void RSInstalledReloadCache(void) {
    [_rsInstalledIndex release];
    _rsInstalledIndex = [[NSMutableDictionary alloc] init];

    NSMutableArray *scanLog = [NSMutableArray array];
    RSScanRoot(@"/Applications", scanLog);
    RSScanRoot(@"/var/mobile/Applications", scanLog);

    RSLogLine([scanLog componentsJoinedByString:@"\n"]);
}

// Возвращает Info.plist бандла, соответствующего записи каталога, либо nil
static NSDictionary *RSInstalledBundleInfo(NSDictionary *app) {
    if (!_rsInstalledIndex) RSInstalledReloadCache();

    NSString *bid = [app objectForKey:@"bundleId"];
    if (!bid || bid.length == 0) bid = [app objectForKey:@"bundle"];
    NSString *name = [app objectForKey:@"name"];

    // 1) Точное совпадение по идентификатору — главный критерий,
    //    чужие приложения с похожими именами не проходят
    if (bid && bid.length > 0) {
        NSDictionary *info = [_rsInstalledIndex objectForKey:[bid lowercaseString]];
        if (info) return info;
    }
    // 2) Точное совпадение по имени (регистр не важен)
    if (name && name.length > 0) {
        NSDictionary *info = [_rsInstalledIndex objectForKey:[name lowercaseString]];
        if (info) return info;
    }
    // 3) Реальный bundleId содержит имя приложения — покрывает расхождения
    //    вида каталог "Balatro" / реальный бандл "com.someone.balatro"
    if (name && name.length >= 5) {
        NSString *needle = [name lowercaseString];
        for (NSString *key in _rsInstalledIndex) {
            if (key.length >= needle.length &&
                [key rangeOfString:needle].location != NSNotFound) {
                return [_rsInstalledIndex objectForKey:key];
            }
        }
    }

    RSLogLine([NSString stringWithFormat:@"lookup-miss: bid=%@, name=%@ — совпадений нет",
              (bid && bid.length) ? bid : @"-",
              (name && name.length) ? name : @"-"]);
    return nil;
}

__attribute__((unused)) static BOOL RSBundleReallyInstalled(NSDictionary *app) {
    return RSInstalledBundleInfo(app) != nil;
}

__attribute__((unused)) static NSString *RSInstalledVersionForApp(NSDictionary *app) {
    // Приоритет: реальная версия из Info.plist установленного бандла
    NSDictionary *info = RSInstalledBundleInfo(app);
    if (info) {
        NSString *v = [info objectForKey:@"CFBundleShortVersionString"];
        if (!v || v.length == 0) v = [info objectForKey:@"CFBundleVersion"];
        if (v && v.length > 0) return v;
    }

    // Запасной источник: installed.plist от RetroHelper
    NSString *bid = [app objectForKey:@"bundleId"];
    if (!bid || bid.length == 0) bid = [app objectForKey:@"bundle"];
    NSString *name = [app objectForKey:@"name"];
    if ((!bid || bid.length == 0) && (!name || name.length == 0)) return nil;

    NSDictionary *installed = [NSDictionary dictionaryWithContentsOfFile:RS_INSTALLED_PLIST];
    if (!installed) return nil;

    NSString *key = (bid && bid.length > 0) ? bid : name;
    NSString *ver = [installed objectForKey:key];
    if (ver && ver.length > 0) return ver;

    if (bid && bid.length > 0) {
        ver = [installed objectForKey:name];
        if (ver && ver.length > 0) return ver;
    }
    return nil;
}

__attribute__((unused)) static BOOL RSVersionsSame(NSString *a, NSString *b) {
    if (!a || !b) return NO;
    if ([a isEqualToString:b]) return YES;

    NSArray *pa = [a componentsSeparatedByString:@"."];
    NSArray *pb = [b componentsSeparatedByString:@"."];
    NSUInteger n = (pa.count > pb.count) ? pa.count : pb.count;
    for (NSUInteger i = 0; i < n; i++) {
        int va = 0, vb = 0;
        if (i < pa.count) va = [[pa objectAtIndex:i] intValue];
        if (i < pb.count) vb = [[pb objectAtIndex:i] intValue];
        if (va != vb) return NO;
    }
    return YES;
}

// -1: a < b; 0: равны; 1: a > b. Сравнение по числовым компонентам
// версий, суффиксы вроде «0-stable» превращаются в 0 через intValue
static int RSVersionsCompare(NSString *a, NSString *b) {
    if (!a || !b) return 0;
    if ([a isEqualToString:b]) return 0;

    NSArray *pa = [a componentsSeparatedByString:@"."];
    NSArray *pb = [b componentsSeparatedByString:@"."];
    NSUInteger n = (pa.count > pb.count) ? pa.count : pb.count;
    for (NSUInteger i = 0; i < n; i++) {
        int va = 0, vb = 0;
        if (i < pa.count) va = [[pa objectAtIndex:i] intValue];
        if (i < pb.count) vb = [[pb objectAtIndex:i] intValue];
        if (va < vb) return -1;
        if (va > vb) return 1;
    }
    return 0;
}

// Установленная версия не старее каталоговой — обновлять нечего
__attribute__((unused)) static BOOL RSVersionsAtLeast(NSString *installed, NSString *catalog) {
    return RSVersionsCompare(installed, catalog) >= 0;
}

// Загрузка данных по ссылке с явным таймаутом (dataWithContentsOfURL
// по умолчанию висит до 60 секунд — при недоступных зеркалах это фризило UI-поток).
__attribute__((unused)) static NSData *RSFetchNSData(NSString *urlString, NSTimeInterval timeout) {
    NSURL *url = [NSURL URLWithString:urlString];
    if (!url) return nil;

    NSMutableURLRequest *req = [NSMutableURLRequest requestWithURL:url];
    [req setTimeoutInterval:timeout];
    [req setCachePolicy:NSURLRequestReloadIgnoringLocalCacheData];

    NSURLResponse *resp = nil;
    NSError *err = nil;
    return [NSURLConnection sendSynchronousRequest:req returningResponse:&resp error:&err];
}

// Хвост пути внутри репозитория: всё, что после имени репозитория и ветки.
__attribute__((unused)) static NSString *RSRepoTailForURL(NSString *urlString) {
    NSString *after = nil;

    NSRange r = [urlString rangeOfString:@"raw.githubusercontent.com/Funn1/retrostore-web/"];
    if (r.location != NSNotFound) {
        after = [urlString substringFromIndex:NSMaxRange(r)];
    }

    if (!after) {
        NSRange jd = [urlString rangeOfString:@"cdn.jsdelivr.net/gh/Funn1/retrostore-web@"];
        if (jd.location != NSNotFound) {
            after = [urlString substringFromIndex:NSMaxRange(jd)];
        }
    }

    if (!after) return nil;

    NSRange br = [after rangeOfString:@"/"];
    if (br.location == NSNotFound) return nil;
    return [after substringFromIndex:NSMaxRange(br)];
}
