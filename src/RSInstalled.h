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
