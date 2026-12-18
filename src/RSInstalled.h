#import <Foundation/Foundation.h>

// Что уже установлено: имя бандла / bundle id -> версия

static NSDictionary *RSInstalledAppsMap(void) {
    static NSDictionary *cache = nil;
    static NSDate *cacheDate = nil;
    static BOOL started = NO;

    // Пересчитываем не чаще одного раза в 30 секунд
    if (started && cache && [cacheDate timeIntervalSinceNow] > -30.0) return cache;
    started = YES;

    NSMutableDictionary *res = [NSMutableDictionary dictionary];
    NSFileManager *fm = [NSFileManager defaultManager];

    NSArray *roots = [NSArray arrayWithObjects:
                      @"/var/mobile/Applications",
                      @"/Applications",
                      nil];

    for (NSString *rootPath in roots) {
        NSArray *dirs = [fm contentsOfDirectoryAtPath:rootPath error:nil];
        for (NSString *d in dirs) {
            NSString *dir = [rootPath stringByAppendingPathComponent:d];
            BOOL isDir = NO;
            if (![fm fileExistsAtPath:dir isDirectory:&isDir] || !isDir) continue;

            NSArray *items = [fm contentsOfDirectoryAtPath:dir error:nil];
            for (NSString *it in items) {
                if (![it hasSuffix:@".app"]) continue;
                NSString *plist = [[dir stringByAppendingPathComponent:it]
                                   stringByAppendingPathComponent:@"Info.plist"];
                NSDictionary *info = [NSDictionary dictionaryWithContentsOfFile:plist];
                if (!info) continue;

                NSString *ver = [info objectForKey:@"CFBundleShortVersionString"];
                if (!ver) ver = [info objectForKey:@"CFBundleVersion"];
                if (!ver) continue;

                NSString *bid = [info objectForKey:@"CFBundleIdentifier"];
                if (bid) [res setObject:ver forKey:bid];

                NSString *name = [info objectForKey:@"CFBundleDisplayName"];
                if (!name) name = [info objectForKey:@"CFBundleName"];
                if (name) [res setObject:ver forKey:name];
            }
        }
    }

    cache = res;
    cacheDate = [NSDate date];
    return cache;
}

static NSString *RSInstalledVersionForApp(NSDictionary *app) {
    if (!app) return nil;
    NSDictionary *m = RSInstalledAppsMap();

    // Если в каталоге указан bundle id — это самый точный способ
    NSString *bid = [app objectForKey:@"bundle"];
    if (bid && bid.length > 0) {
        NSString *v = [m objectForKey:bid];
        if (v) return v;
    }

    NSString *n = [app objectForKey:@"name"];
    return n ? [m objectForKey:n] : nil;
}

// Версии совпадают, если числовые части до первого расхождения равны
// (3.5.0-stable == 3.5.0, но 3.5 != 3.6)
static BOOL RSVersionsSame(NSString *a, NSString *b) {
    if (!a || !b) return NO;
    if ([a isEqualToString:b]) return YES;
    NSArray *pa = [a componentsSeparatedByString:@"."];
    NSArray *pb = [b componentsSeparatedByString:@"."];
    NSUInteger n = (pa.count < pb.count) ? pa.count : pb.count;
    for (NSUInteger i = 0; i < n; i++) {
        if ((int)[[pa objectAtIndex:i] intValue] != (int)[[pb objectAtIndex:i] intValue])
            return NO;
    }
    return YES;
}
