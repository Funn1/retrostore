//
//  RSImageCache.m
//  RetroStore
//
//  Кэш иконок: память → диск → сеть.
//  Сеть только через dataWithContentsOfURL — sendSynchronousRequest на этом
//  телефоне возвращает nil молча.
//

#import "RSImageCache.h"

static NSMutableDictionary *g_memCache = nil;
static dispatch_once_t g_memCacheOnce;

// Словарь создаётся строго один раз ДО любых обращений из любого потока:
// раньше `if (!g_memCache) init` шёл без блокировки, и два потока могли
// создать два разных словаря — половина иконок жила в одном, половина в другом.
static void MemCacheInit(void) {
    dispatch_once(&g_memCacheOnce, ^{
        g_memCache = [[NSMutableDictionary alloc] init];
    });
}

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

    MemCacheInit();

    // 1. Память. Словарь дергается из нескольких фоновых потоков
    // одновременно — все обращения под @synchronized.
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
