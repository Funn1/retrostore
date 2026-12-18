#import <Foundation/Foundation.h>
#include <unistd.h>

int main(int argc, char **argv) {
    @autoreleasepool {
        if (argc < 2) return 2;

        NSString *path = [NSString stringWithUTF8String:argv[1]];

        // Разрешаем установку только файлов из папки загрузок RetroStore
        if (![path hasPrefix:@"/var/mobile/Media/Downloads/RetroStore/"]) return 3;

        NSString *ext = [[path pathExtension] lowercaseString];
        NSString *cmd = nil;

        if ([ext isEqualToString:@"deb"]) {
            cmd = [NSString stringWithFormat:@"/usr/bin/dpkg -i '%@'", path];
        } else if ([ext isEqualToString:@"ipa"]) {
            cmd = [NSString stringWithFormat:@"/usr/bin/ipainstaller '%@'", path];
        }

        if (!cmd) return 4;

        // Поднимаем реальные UID/GID до root, чтобы sh их не сбросил
        setuid(0);
        setgid(0);

        return system([cmd UTF8String]);
    }
}
