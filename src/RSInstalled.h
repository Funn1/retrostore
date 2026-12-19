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

// Картинка по ссылке: сначала оригинал, при неудаче — зеркало jsDelivr.
// raw: .../user/repo/branch/path  ->  jsDelivr: .../gh/user/repo@branch/path
__attribute__((unused)) static UIImage *RSImageForIcon(NSString *urlString) {
    if (!urlString || urlString.length < 5) return nil;

    UIImage *img = [UIImage imageWithData:[NSData dataWithContentsOfURL:[NSURL URLWithString:urlString]]];
    if (img) return img;

    NSRange r = [urlString rangeOfString:@"raw.githubusercontent.com/"];
    if (r.location == NSNotFound) return nil;

    NSString *rest = [urlString substringFromIndex:NSMaxRange(r)];
    NSArray *parts = [rest componentsSeparatedByString:@"/"];
    // parts: ПОЛЬЗОВАТЕЛЬ / РЕПО / ВЕТКА / путь
    if (parts.count < 4) return nil;

    NSMutableArray *pathParts = [NSMutableArray array];
    for (NSUInteger i = 3; i < parts.count; i++) [pathParts addObject:[parts objectAtIndex:i]];
    if (pathParts.count == 0) return nil;

    NSString *mirror = [NSString stringWithFormat:@"https://cdn.jsdelivr.net/gh/%@/%@@%@/%@",
                        [parts objectAtIndex:0],
                        [parts objectAtIndex:1],
                        [parts objectAtIndex:2],
                        [pathParts componentsJoinedByString:@"/"]];
    return [UIImage imageWithData:[NSData dataWithContentsOfURL:[NSURL URLWithString:mirror]]];
}
