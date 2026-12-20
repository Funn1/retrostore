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

__attribute__((unused)) static NSString *RSInstalledVersionForApp(NSDictionary *app) {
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

#pragma mark - Общий кэш картинок

// Один кэш на всё приложение: списки и категории перестают перекачивать
// одни и те же иконки при каждом reloadData и прокрутке
static NSMutableDictionary *RSImageCache = nil;

static void RSImageCachePut(NSString *key, UIImage *img) {
    if (!RSImageCache) RSImageCache = [[NSMutableDictionary alloc] init];
    @synchronized (RSImageCache) {
        [RSImageCache setObject:img forKey:key];
    }
}

static UIImage *RSImageCacheGet(NSString *key) {
    if (!RSImageCache) return nil;
    @synchronized (RSImageCache) {
        return [RSImageCache objectForKey:key];
    }
}

// Картинка по ссылке. Порядок попыток:
//  1. кэш
//  2. адрес как есть
//  3. если это GitHub/jsDelivr — зеркало на funn-rom.my1.ru (HTTP, единственный
//     транспорт, который iOS 6 способна открыть: GitHub требует TLS 1.2,
//     а iOS 6 умеет только TLS 1.0)
//  4. jsDelivr (для Mac-сборки)
//  5. если адрес был на funn-rom.my1.ru — обратное зеркало на GitHub raw
// Успешная картинка любого зеркала кэшируется под исходным адресом.
__attribute__((unused)) static UIImage *RSImageForIcon(NSString *urlString) {
    if (!urlString || urlString.length < 5) return nil;

    UIImage *cached = RSImageCacheGet(urlString);
    if (cached) return cached;

    UIImage *img = [UIImage imageWithData:RSFetchNSData(urlString, 6.0)];
    if (img) {
        RSImageCachePut(urlString, img);
        return img;
    }

    NSString *tail = RSRepoTailForURL(urlString);
    if (tail) {
        NSString *u = [NSString stringWithFormat:@"http://funn-rom.my1.ru/%@", tail];
        img = [UIImage imageWithData:RSFetchNSData(u, 6.0)];
        if (img) {
            RSImageCachePut(urlString, img);
            return img;
        }

        NSString *jd = [NSString stringWithFormat:@"https://cdn.jsdelivr.net/gh/Funn1/retrostore-web@main/%@", tail];
        img = [UIImage imageWithData:RSFetchNSData(jd, 6.0)];
        if (img) {
            RSImageCachePut(urlString, img);
            return img;
        }
        return nil;
    }

    NSRange uc = [urlString rangeOfString:@"funn-rom.my1.ru/"];
    if (uc.location != NSNotFound) {
        NSString *tail2 = [urlString substringFromIndex:uc.location + uc.length];
        NSString *g = [NSString stringWithFormat:@"https://raw.githubusercontent.com/Funn1/retrostore-web/main/%@", tail2];
        img = [UIImage imageWithData:RSFetchNSData(g, 6.0)];
        if (img) {
            RSImageCachePut(urlString, img);
            return img;
        }

        NSString *jd2 = [NSString stringWithFormat:@"https://cdn.jsdelivr.net/gh/Funn1/retrostore-web@main/%@", tail2];
        img = [UIImage imageWithData:RSFetchNSData(jd2, 6.0)];
        if (img) RSImageCachePut(urlString, img);
        return img;
    }

    return nil;
}

__attribute__((unused)) static BOOL RSBundleReallyInstalled(NSDictionary *app) {
    NSString *bid = [app objectForKey:@"bundleId"];
    if (!bid || bid.length == 0) bid = [app objectForKey:@"bundle"];
    NSString *name = [app objectForKey:@"name"];
    NSString *dir = nil;

    if (bid && bid.length > 0) {
        dir = [NSString stringWithFormat:@"/Applications/%@.app", bid];
        if ([[NSFileManager defaultManager] fileExistsAtPath:dir]) return YES;
    }
    if (name && name.length > 0) {
        dir = [NSString stringWithFormat:@"/Applications/%@.app", name];
        return [[NSFileManager defaultManager] fileExistsAtPath:dir];
    }
    return NO;
}
