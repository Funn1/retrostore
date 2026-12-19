- (void)installPackage {
    NSString *path = _dlPath;
    if (!path || ![[NSFileManager defaultManager] fileExistsAtPath:path]) {
        UIAlertView *a = [[UIAlertView alloc] initWithTitle:@"Ошибка"
                                                    message:@"Скачанный файл не найден."
                                                   delegate:nil
                                          cancelButtonTitle:@"Ок"
                                          otherButtonTitles:nil];
        [a show];
        [a release];
        return;
    }

    NSString *cmd = nil;
    NSString *ext = [_dlExt lowercaseString];
    NSFileManager *fm = [NSFileManager defaultManager];

    if ([ext isEqualToString:@"deb"] || [ext isEqualToString:@"ipa"]) {
        // Хелпер с setuid выполняет установку от root
        NSString *helper = @"/Applications/RetroStore.app/RetroHelper";
        BOOL isDir = NO;
        if ([fm fileExistsAtPath:helper isDirectory:&isDir] && isDir) {
            // Старые сборки клали хелпер как папку с бинарником внутри
            NSString *inner = [helper stringByAppendingPathComponent:@"RetroHelper"];
            if ([fm fileExistsAtPath:inner]) {
                helper = inner;
            } else {
                UIAlertView *a = [[UIAlertView alloc] initWithTitle:@"Хелпер не найден"
                                message:@"Внутри папки RetroHelper нет бинарника — установите последнюю версию RetroStore (deb)."
                               delegate:nil
                      cancelButtonTitle:@"Ок"
                      otherButtonTitles:nil];
                [a show];
                [a release];
                return;
            }
        } else if (![fm fileExistsAtPath:helper]) {
            UIAlertView *a = [[UIAlertView alloc] initWithTitle:@"Хелпер не найден"
                            message:@"Не найден RetroHelper — установите последнюю версию RetroStore (deb)."
                           delegate:nil
                  cancelButtonTitle:@"Ок"
                  otherButtonTitles:nil];
            [a show];
            [a release];
            return;
        }
        cmd = [NSString stringWithFormat:@"%@ '%@'", helper, path];
    } else {
        UIAlertView *a = [[UIAlertView alloc] initWithTitle:@"Неизвестный формат"
                                                    message:@"RetroStore умеет устанавливать файлы .deb и .ipa."
                                                   delegate:nil
                                          cancelButtonTitle:@"Ок"
                                          otherButtonTitles:nil];
        [a show];
        [a release];
        return;
    }

    // Диалог «Установка…»
    UIAlertView *inst = [[UIAlertView alloc] initWithTitle:@"Установка…"
                                                   message:@"Это может занять минуту"
                                                  delegate:nil
                                         cancelButtonTitle:nil
                                         otherButtonTitles:nil];
    [inst show];
    UIActivityIndicatorView *spin = [[UIActivityIndicatorView alloc]
        initWithActivityIndicatorStyle:UIActivityIndicatorViewStyleWhiteLarge];
    spin.frame = CGRectMake((inst.bounds.size.width - 37) / 2, 45, 37, 37);
    [spin startAnimating];
    [inst addSubview:spin];
    [spin release];
    _installAlert = inst;
    [inst release];

    // Установка в фоне
    dispatch_async(dispatch_get_global_queue(DISPATCH_QUEUE_PRIORITY_DEFAULT, 0), ^{
        int rc = system([cmd UTF8String]);

        dispatch_async(dispatch_get_main_queue(), ^{
            [_installAlert dismissWithClickedButtonIndex:0 animated:YES];
            [_installAlert release];
            _installAlert = nil;

            if (rc == 0) {
                UIAlertView *ok = [[UIAlertView alloc] initWithTitle:@"Установлено!"
                    message:@"Перезагрузить устройство сейчас?"
                   delegate:self
          cancelButtonTitle:@"Перезагрузить"
          otherButtonTitles:@"Позже", nil];
                ok.tag = 1;
                [ok show];
                [ok release];
            } else {
                // Читаем настоящий вывод хелпера из лога
                NSString *log = [NSString stringWithContentsOfFile:
                                 @"/var/mobile/Media/Downloads/RetroStore/install.log"
                                encoding:NSUTF8StringEncoding error:nil];
                NSString *tail = log;
                if (log.length > 300) {
                    tail = [log substringFromIndex:log.length - 300];
                }
                UIAlertView *bad = [[UIAlertView alloc] initWithTitle:@"Установка не удалась"
                    message:[NSString stringWithFormat:@"Код: %d\nФайл: %@\n\n%@", rc, path,
                             (tail && tail.length > 0) ? tail : @"Лог хелпера пуст"]
                   delegate:nil
          cancelButtonTitle:@"Ок"
          otherButtonTitles:nil];
                [bad show];
                [bad release];
            }
        });
    });
}
