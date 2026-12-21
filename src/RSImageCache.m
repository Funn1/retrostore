#import "RSImageCache.h"

static NSMutableDictionary *g_memCache = nil;

static NSString *CacheDir(void) {
    static NSString *dir = nil;
    static dispatch_once_t once;
    dispatch_once(&once, ^{
        dir = [@"/var/mobile/Library/Caches/retrostore_icons" copy];
        [[NSFileManager defaultManager] createDirectoryAtPath:dir
                                  withIntermediateDirectories:YES
                                                  attributes:nil
                                                       error:nil];
    });
    return dir;
}

static NSString *FileNameForURL(NSString *url) {
    // из "https://raw.githubusercontent.com/.../icons/com.x.png"
    // делаем безопасное имя файла
    NSString *tail = url;
    NSRange r = [tail rangeOfString:@"icons/"];
    if (r.location != NSNotFound) tail = [tail substringFromIndex:r.location];
    tail = [tail stringByReplacingOccurrencesOfString:@"/" withString:@"_"];
    tail = [tail stringByReplacingOccurrencesOfString:@":" withString:@"_"];
    tail = [tail stringByReplacingOccurrencesOfString:@"?" withString:@"_"];
    tail = [tail stringByReplacingOccurrencesOfString:@"&" withString:@"_"];
    tail = [tail stringByReplacingOccurrencesOfString:@"=" withString:@"_"];
    return tail;
}

UIImage *RSImageForIcon(NSString *urlString) {
    if (!urlString || urlString.length == 0) {
        NSLog(@"[RSImageCache] пустой URL");
        return nil;
    }
    NSURL *url = [NSURL URLWithString:urlString];
    if (!url) {
        NSLog(@"[RSImageCache] битый URL: %@", urlString);
        return nil;
    }

    // ВАЖНО: словарь дергается из нескольких фоновых потоков одновременно,
    // без блокировки это повреждение памяти. Раньше здесь было без @synchronized.
    if (!g_memCache) g_memCache = [[NSMutableDictionary alloc] init];

    // 1. Память
    UIImage *mem = nil;
    @synchronized (g_memCache) {
        mem = [g_memCache objectForKey:urlString];
    }
    if (mem) return mem;

    // 2. Диск
    NSString *path = [CacheDir() stringByAppendingPathComponent:FileNameForURL(urlString)];
    UIImage *img = [UIImage imageWithContentsOfFile:path];
    if (img) {
        @synchronized (g_memCache) {
            [g_memCache setObject:img forKey:urlString];
        }
        NSLog(@"[RSImageCache] диск: %@", urlString);
        return img;
    }

    // 3. Сеть — только через dataWithContentsOfURL:
    // sendSynchronousRequest на этом телефоне возвращает nil без ошибки.
    NSData *d = [NSData dataWithContentsOfURL:url];
    if (!d || d.length == 0) {
        NSLog(@"[RSImageCache] сеть: nil по %@", urlString);
        return nil;
    }

    img = [UIImage imageWithData:d];
    if (img) {
        @synchronized (g_memCache) {
            [g_memCache setObject:img forKey:urlString];
        }
        [d writeToFile:path atomically:YES];
        NSLog(@"[RSImageCache] сеть: ОК %lu байт — %@",
              (unsigned long)d.length, urlString);
    } else {
        NSLog(@"[RSImageCache] сеть: данные есть (%lu байт), но не картинка — %@",
              (unsigned long)d.length, urlString);
    }
    return img;
}
