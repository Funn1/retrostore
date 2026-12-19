#import <Foundation/Foundation.h>
#import <UIKit/UIKit.h>
#include <stdio.h>

// Версии установленных приложений: /var/mobile/Library/RetroStore/installed.plist
#define RS_INSTALLED_PLIST @"/var/mobile/Library/RetroStore/installed.plist"

// Возвращает установленную версию приложения (по bundle id или имени),
// nil — если приложение не установлено
static NSString *RSInstalledVersionForApp(NSDictionary *app) {
    NSString *bid = [app objectForKey:@"bundleId"];
    NSString *name = [app objectForKey:@"name"];
    if ((!bid || bid.length == 0) && (!name || name.length == 0)) return nil;

    NSDictionary *installed = [NSDictionary dictionaryWithContentsOfFile:RS_INSTALLED_PLIST];
    if (!installed) return nil;

    NSString *key = (bid && bid.length > 0) ? bid : name;
    NSString *ver = [installed objectForKey:key];
    if (ver && ver.length > 0) return ver;

    // запасной поиск по имени, если писали под другим ключом
    if (bid && bid.length > 0) {
        ver = [installed objectForKey:name];
        if (ver && ver.length > 0) return ver;
    }
    return nil;
}

// Сравнение версий: "1.2.3" против "1.2" и т. п. — по частям через точку
static BOOL RSVersionsSame(NSString *a, NSString *b) {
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

// Диагностика: пишет строку в лог приложения, читается по SSH
static void RSLogLine(NSString *line) {
    NSString *p = @"/var/mobile/Media/Downloads/RetroStore/app.log";
    NSString *out = [NSString stringWithFormat:@"%@\n", line];
    FILE *f = fopen([p UTF8String], "a");
    if (f) { fprintf(f, "%s", [out UTF8String]); fclose(f); }
}
