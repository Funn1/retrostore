#import <Foundation/Foundation.h>
#import <UIKit/UIKit.h>
#include <stdio.h>

#define RS_INSTALLED_PLIST @"/var/mobile/Library/RetroStore/installed.plist"

__attribute__((unused)) static void RSLogLine(NSString *line) {
    NSString *p = @"/var/mobile/Media/Downloads/RetroStore/app.log";
    NSString *out = [NSString stringWithFormat:@"%@\n", line];
    FILE *f = fopen([p UTF8String], "a");
    if (f) { fprintf(f, "%s", [out UTF8String]); fclose(f); }
}

#pragma mark - Индекс установленных бандлов

// Кэш сканирования /Applications: ключ (bundleId или имя, в нижнем регистре)
// -> Info.plist реального бандла. Индекс строится один раз и обновляется
// по вызову RSInstalledReloadCache — при каждом обновлении списка.
// Проверка по фактическим данным телефона переживает любой перезапуск.
static NSMutableDictionary *_rsInstalledIndex = nil;

static void RSInstalledReloadCache(void) {
    [_rsInstalledIndex release];
    _rsInstalledIndex = [[NSMutableDictionary alloc] init];

    NSFileManager *fm = [NSFileManager defaultManager];
    NSArray *entries = [fm contentsOfDirectoryAtPath:@"/Applications" error:nil];

    for (NSString *entry in entries) {
        if (![entry.pathExtension isEqualToString:@"app"]) continue;

        NSString *dir = [@"/Applications" stringByAppendingPathComponent:entry];
        NSDictionary *info = [NSDictionary dictionaryWithContentsOfFile:
                              [dir stringByAppendingPathComponent:@"Info.plist"]];
        if (!info) continue;

        // Реальный идентификатор — главный ключ
        NSString *bid = [info objectForKey:@"CFBundleIdentifier"];
        if (bid && bid.length > 0) {
            [_rsInstalledIndex setObject:info forKey:[bid lowercaseString]];
        }

        // Вторые ключи: отображаемое имя, имя бандла, исполняемый файл,
        // имя папки без .app — на случай расхождений с каталогом
        NSString *dirBase = [entry stringByDeletingPathExtension];
        for (NSString *alias in [NSArray arrayWithObjects:
                                 [info objectForKey:@"CFBundleDisplayName"],
                                 [info objectForKey:@"CFBundleName"],
                                 [info objectForKey:@"CFBundleExecutable"],
                                 dirBase, nil]) {
            if (alias && alias.length > 0) {
                NSString *key = [alias lowercaseString];
                if (![_rsInstalledIndex objectForKey:key]) {
                    [_rsInstalledIndex setObject:info forKey:key];
                }
            }
        }
    }
}

// Возвращает Info.plist бандла, соответствующего записи каталога, либо nil
static NSDictionary *RSInstalledBundleInfo(NSDictionary *app) {
    if (!_rsInstalledIndex) RSInstalledReloadCache();

    NSString *bid = [app objectForKey:@"bundleId"];
    if (!bid || bid.length == 0) bid = [app objectForKey:@"bundle"];
    NSString *name = [app objectForKey:@"name"];

    // 1) Точное совпадение по идентификатору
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
    //    вида каталог "com.retro.balatro" / бандл "com.someone.balatro"
    if (name && name.length >= 5) {
        NSString *needle = [name lowercaseString];
        for (NSString *key in _rsInstalledIndex) {
            if (key.length >= needle.length &&
                [key rangeOfString:needle].location != NSNotFound) {
                return [_rsInstalledIndex objectForKey:key];
            }
        }
    }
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
// raw:      .../Funn1/retrostore-web/main/<хвост>
// jsDelivr: .../gh/Funn1/retrostore-web@main/<хвост>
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
