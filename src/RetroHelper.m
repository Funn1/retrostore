#import <Foundation/Foundation.h>
#include <unistd.h>

#define LOG_PATH "/var/mobile/Media/Downloads/RetroStore/install.log"

static void logLine(NSString *s) {
    FILE *f = fopen(LOG_PATH, "a");
    if (f) {
        fprintf(f, "%s\n", [s UTF8String]);
        fclose(f);
    }
}

int main(int argc, char **argv) {
    @autoreleasepool {
        if (argc < 2) return 2;

        NSString *path = [NSString stringWithUTF8String:argv[1]];

        // Разрешаем установку только файлов из папки загрузок RetroStore
        if (![path hasPrefix:@"/var/mobile/Media/Downloads/RetroStore/"]) {
            logLine([NSString stringWithFormat:@"helper: путь вне разрешённой папки: %@", path]);
            return 3;
        }

        NSString *ext = [[path pathExtension] lowercaseString];
        NSString *cmd = nil;

        if ([ext isEqualToString:@"deb"]) {
            if (![NSFileManager.defaultManager fileExistsAtPath:@"/usr/bin/dpkg"]) {
                logLine(@"helper: dpkg не найден (/usr/bin/dpkg)");
                return 5;
            }
            cmd = [NSString stringWithFormat:@"/usr/bin/dpkg -i '%@'", path];
        } else if ([ext isEqualToString:@"ipa"]) {
            if (![NSFileManager.defaultManager fileExistsAtPath:@"/usr/bin/ipainstaller"]) {
                logLine(@"helper: ipainstaller не установлен. Установите из Cydia: ipainstaller и AppSync для вашей iOS.");
                return 6;
            }
            cmd = [NSString stringWithFormat:@"/usr/bin/ipainstaller '%@'", path];
        }

        if (!cmd) {
            logLine([NSString stringWithFormat:@"helper: неизвестный формат %@", ext]);
            return 4;
        }

        // Поднимаем реальные UID/GID до root, чтобы sh их не сбросил
        setuid(0);
        setgid(0);

        // Полный вывод команды — в лог, приложение покажет его при ошибке
        NSString *logged = [NSString stringWithFormat:@"%@ > '%@' 2>&1", cmd, @LOG_PATH];
        int rc = system([logged UTF8String]);
        logLine([NSString stringWithFormat:@"helper: rc=%d для %@", rc, path]);
        return rc;
    }
}
