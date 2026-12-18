#import "RSAppDetailVC.h"
#import <QuartzCore/QuartzCore.h>
#import <objc/message.h>
#import <objc/runtime.h>
#import <dlfcn.h>

@interface RSAppDetailVC () <UIAlertViewDelegate>
@end

// Создаёт NSURLRequest в рантайме: на iOS 6 класс живёт в Foundation,
// а новый SDK линкует его к CFNetwork — прямой вызов валил загрузчик
static id RSURLRequestWithURL(NSURL *url) {
    Class c = objc_getClass("NSURLRequest");
    if (!c) {
        dlopen("/System/Library/Frameworks/CFNetwork.framework/CFNetwork", RTLD_LAZY);
        c = objc_getClass("NSURLRequest");
    }
    if (!c) return nil;
    return ((id(*)(id, SEL, id))objc_msgSend)(c, @selector(requestWithURL:), url);
}

#pragma mark - Полноэкранный просмотр скриншота

@interface RSShotViewerVC : UIViewController {
    UIImage *_image;
}
- (id)initWithImage:(UIImage *)image;
@end

@implementation RSShotViewerVC

- (id)initWithImage:(UIImage *)image {
    self = [super initWithNibName:nil bundle:nil];
    if (self) {
        _image = [image retain];
    }
    return self;
}

- (void)dealloc {
    [_image release];
    [super dealloc];
}

- (void)loadView {
    UIView *v = [[UIView alloc] initWithFrame:CGRectMake(0, 0, 320, 480)];
    v.backgroundColor = [UIColor blackColor];
    v.autoresizingMask = UIViewAutoresizingFlexibleWidth | UIViewAutoresizingFlexibleHeight;
    self.view = v;
    [v release];
}

- (void)viewDidLoad {
    [super viewDidLoad];

    UIImageView *iv = [[UIImageView alloc] initWithFrame:self.view.bounds];
    iv.autoresizingMask = UIViewAutoresizingFlexibleWidth | UIViewAutoresizingFlexibleHeight;
    iv.contentMode = UIViewContentModeScaleAspectFit;
    iv.image = _image;
    [self.view addSubview:iv];
    [iv release];

    self.navigationItem.rightBarButtonItem = [[[UIBarButtonItem alloc]
        initWithBarButtonSystemItem:UIBarButtonSystemItemDone
        target:self action:@selector(close)] autorelease];

    UITapGestureRecognizer *tap = [[UITapGestureRecognizer alloc] initWithTarget:self action:@selector(close)];
    [self.view addGestureRecognizer:tap];
    [tap release];
}

- (void)close {
    [self dismissViewControllerAnimated:YES completion:nil];
}

@end

#pragma mark - Карточка приложения

@implementation RSAppDetailVC {
    NSDictionary *_app;
    NSArray *_shots;
    UIAlertView *_progressAlert;
    UIProgressView *_progressBar;
    UIAlertView *_installAlert;
    NSMutableData *_dlData;
    long long _dlExpected;
    id _dlConn; // NSURLConnection ищем в рантайме, без линковки
    NSString *_dlPath;
    NSString *_dlExt;
}

- (id)initWithApp:(NSDictionary *)app {
    self = [super initWithNibName:nil bundle:nil];
    if (self) {
        _app = [app retain];
        self.title = [_app objectForKey:@"name"];
    }
    return self;
}

- (void)dealloc {
    [self cancelConnection];
    [_app release];
    [_shots release];
    [_progressAlert release];
    [_installAlert release];
    [_dlData release];
    [_dlPath release];
    [_dlExt release];
    [super dealloc];
}

- (void)loadView {
    UIScrollView *scroll = [[UIScrollView alloc] initWithFrame:CGRectMake(0, 0, 320, 480)];
    scroll.autoresizingMask = UIViewAutoresizingFlexibleWidth | UIViewAutoresizingFlexibleHeight;
    scroll.alwaysBounceVertical = YES;
    scroll.backgroundColor = [UIColor whiteColor];
    self.view = scroll;
    [scroll release];
}

- (void)viewDidLoad {
    [super viewDidLoad];
    CGFloat w = 320;

    UIView *header = [[UIView alloc] initWithFrame:CGRectMake(0, 0, w, 210)];
    [self.view addSubview:header];
    [header release];

    CAGradientLayer *grad = [CAGradientLayer layer];
    grad.frame = CGRectMake(0, 0, w, 210);
    grad.colors = [NSArray arrayWithObjects:
                   (id)[UIColor colorWithRed:0.13 green:0.42 blue:0.83 alpha:1.0].CGColor,
                   (id)[UIColor colorWithRed:0.05 green:0.22 blue:0.55 alpha:1.0].CGColor, nil];
    [self.view.layer insertSublayer:grad atIndex:0];

    UIImageView *icon = [[UIImageView alloc] initWithFrame:CGRectMake(20, 32, 80, 80)];
    icon.layer.cornerRadius = 16.0;
    icon.clipsToBounds = YES;
    icon.backgroundColor = [UIColor colorWithWhite:1.0 alpha:0.25];
    NSString *iconUrl = [_app objectForKey:@"icon"];
    if (iconUrl && iconUrl.length > 5) {
        dispatch_async(dispatch_get_global_queue(DISPATCH_QUEUE_PRIORITY_DEFAULT, 0), ^{
            UIImage *img = [UIImage imageWithData:[NSData dataWithContentsOfURL:[NSURL URLWithString:iconUrl]]];
            if (img) {
                dispatch_async(dispatch_get_main_queue(), ^{
                    icon.image = img;
                });
            }
        });
    }
    [self.view addSubview:icon];
    [icon release];

    UILabel *name = [[UILabel alloc] initWithFrame:CGRectMake(114, 36, w - 134, 24)];
    name.text = [_app objectForKey:@"name"];
    name.font = [UIFont boldSystemFontOfSize:19];
    name.textColor = [UIColor whiteColor];
    name.backgroundColor = [UIColor clearColor];
    [self.view addSubview:name];
    [name release];

    UILabel *meta = [[UILabel alloc] initWithFrame:CGRectMake(114, 62, w - 134, 18)];
    meta.text = [NSString stringWithFormat:@"%@ · %@", [_app objectForKey:@"version"], [_app objectForKey:@"size"]];
    meta.font = [UIFont systemFontOfSize:13];
    meta.textColor = [UIColor colorWithWhite:0.9 alpha:1.0];
    meta.backgroundColor = [UIColor clearColor];
    [self.view addSubview:meta];
    [meta release];

    UILabel *cat = [[UILabel alloc] initWithFrame:CGRectMake(114, 82, w - 134, 18)];
    cat.text = [_app objectForKey:@"category"];
    cat.font = [UIFont systemFontOfSize:13];
    cat.textColor = [UIColor colorWithWhite:0.75 alpha:1.0];
    cat.backgroundColor = [UIColor clearColor];
    [self.view addSubview:cat];
    [cat release];

    UIButton *btn = [UIButton buttonWithType:UIButtonTypeRoundedRect];
    btn.frame = CGRectMake(114, 118, 160, 42);
    btn.titleLabel.font = [UIFont boldSystemFontOfSize:16];
    [btn setTitle:@"СКАЧАТЬ" forState:UIControlStateNormal];
    [btn addTarget:self action:@selector(downloadTapped) forControlEvents:UIControlEventTouchUpInside];
    [self.view addSubview:btn];

    // Раскладка ниже хедера: скриншоты (если есть), описание, разработчик
    CGFloat y = 226;

    [_shots release];
    _shots = [[_app objectForKey:@"screenshots"] retain];

    if (_shots.count > 0) {
        UILabel *shotsTitle = [[UILabel alloc] initWithFrame:CGRectMake(16, y, w - 32, 22)];
        shotsTitle.text = @"Скриншоты";
        shotsTitle.font = [UIFont boldSystemFontOfSize:16];
        shotsTitle.textColor = [UIColor colorWithWhite:0.3 alpha:1.0];
        [self.view addSubview:shotsTitle];
        [shotsTitle release];

        y += 28;

        CGFloat cellW = 150, cellH = 225, gap = 12;
        UIScrollView *shotsScroll = [[UIScrollView alloc] initWithFrame:CGRectMake(0, y, w, cellH + 4)];
        shotsScroll.showsHorizontalScrollIndicator = NO;
        shotsScroll.contentSize = CGSizeMake(16 + _shots.count * (cellW + gap), cellH);
        shotsScroll.backgroundColor = [UIColor whiteColor];
        [self.view addSubview:shotsScroll];
        [shotsScroll release];

        for (int i = 0; i < (int)_shots.count; i++) {
            UIImageView *shot = [[UIImageView alloc] initWithFrame:CGRectMake(16 + i * (cellW + gap), 2, cellW, cellH)];
            shot.tag = 500 + i;
            shot.layer.cornerRadius = 8.0;
            shot.clipsToBounds = YES;
            shot.backgroundColor = [UIColor colorWithWhite:0.92 alpha:1.0];
            shot.contentMode = UIViewContentModeScaleAspectFill;
            shot.userInteractionEnabled = YES;

            UITapGestureRecognizer *t = [[UITapGestureRecognizer alloc] initWithTarget:self action:@selector(shotTapped:)];
            [shot addGestureRecognizer:t];
            [t release];

            [shotsScroll addSubview:shot];
            [shot release];

            [self loadImage:[_shots objectAtIndex:i] intoTag:i];
        }

        y += cellH + 12;
    }

    UILabel *descTitle = [[UILabel alloc] initWithFrame:CGRectMake(16, y, w - 32, 22)];
    descTitle.text = @"Описание";
    descTitle.font = [UIFont boldSystemFontOfSize:16];
    descTitle.textColor = [UIColor colorWithWhite:0.3 alpha:1.0];
    [self.view addSubview:descTitle];
    [descTitle release];

    y += 26;

    UILabel *desc = [[UILabel alloc] initWithFrame:CGRectMake(16, y, w - 32, 40)];
    desc.text = [_app objectForKey:@"desc"];
    if (!desc.text || desc.text.length == 0) desc.text = @"Описание отсутствует.";
    desc.font = [UIFont systemFontOfSize:14];
    desc.textColor = [UIColor colorWithWhite:0.35 alpha:1.0];
    desc.numberOfLines = 0;
    desc.lineBreakMode = NSLineBreakByWordWrapping;
    CGFloat h = [desc sizeThatFits:CGSizeMake(w - 32, CGFLOAT_MAX)].height;
    desc.frame = CGRectMake(16, y, w - 32, h + 4);
    [self.view addSubview:desc];
    [desc release];

    y += h + 16;

    // Графа «Разработчик»
    NSString *dev = [_app objectForKey:@"developer"];
    if (dev && dev.length > 0) {
        UILabel *devTitle = [[UILabel alloc] initWithFrame:CGRectMake(16, y, w - 32, 22)];
        devTitle.text = @"Разработчик";
        devTitle.font = [UIFont boldSystemFontOfSize:16];
        devTitle.textColor = [UIColor colorWithWhite:0.3 alpha:1.0];
        [self.view addSubview:devTitle];
        [devTitle release];

        y += 26;

        UILabel *devLabel = [[UILabel alloc] initWithFrame:CGRectMake(16, y, w - 32, 20)];
        devLabel.text = dev;
        devLabel.font = [UIFont systemFontOfSize:14];
        devLabel.textColor = [UIColor colorWithWhite:0.35 alpha:1.0];
        devLabel.numberOfLines = 0;
        devLabel.lineBreakMode = NSLineBreakByWordWrapping;
        CGFloat devH = [devLabel sizeThatFits:CGSizeMake(w - 32, CGFLOAT_MAX)].height;
        devLabel.frame = CGRectMake(16, y, w - 32, devH + 4);
        devLabel.userInteractionEnabled = YES;

        // Если вписан сайт — по тапу открываем в Safari
        if ([dev hasPrefix:@"http://"] || [dev hasPrefix:@"https://"]) {
            UITapGestureRecognizer *devTap = [[UITapGestureRecognizer alloc] initWithTarget:self action:@selector(devTapped:)];
            [devLabel addGestureRecognizer:devTap];
            [devTap release];
        }

        [self.view addSubview:devLabel];
        [devLabel release];

        y += devH + 16;
    }

    UIScrollView *scroll = (UIScrollView *)self.view;
    scroll.contentSize = CGSizeMake(w, y + 40);
}

- (void)devTapped:(UITapGestureRecognizer *)t {
    NSURL *url = [NSURL URLWithString:[_app objectForKey:@"developer"]];
    if (url) [[UIApplication sharedApplication] openURL:url];
}

- (void)loadImage:(NSString *)urlString intoTag:(int)tag {
    if (!urlString || urlString.length < 5) return;
    dispatch_async(dispatch_get_global_queue(DISPATCH_QUEUE_PRIORITY_DEFAULT, 0), ^{
        UIImage *img = [UIImage imageWithData:[NSData dataWithContentsOfURL:[NSURL URLWithString:urlString]]];
        if (img) {
            dispatch_async(dispatch_get_main_queue(), ^{
                UIImageView *v = (UIImageView *)[self.view viewWithTag:500 + tag];
                if (v) v.image = img;
            });
        }
    });
}

- (void)shotTapped:(UITapGestureRecognizer *)t {
    UIImageView *shot = (UIImageView *)t.view;
    if (!shot || !shot.image) return;
    RSShotViewerVC *viewer = [[RSShotViewerVC alloc] initWithImage:shot.image];
    UINavigationController *nav = [[UINavigationController alloc] initWithRootViewController:viewer];
    nav.modalTransitionStyle = UIModalTransitionStyleCrossDissolve;
    [self presentViewController:nav animated:YES completion:nil];
    [nav release];
    [viewer release];
}

#pragma mark - Прямые ссылки

// Превращает обычные ссылки на файлы в прямые (где умеем)
- (NSString *)directURLFromString:(NSString *)s {
    if (!s) return s;

    // Google Drive: .../file/d/ID/view?usp=... -> прямая выдача файла с подтверждением
    NSRange marker = [s rangeOfString:@"/file/d/"];
    if (marker.location != NSNotFound) {
        NSString *tail = [s substringFromIndex:NSMaxRange(marker)];
        NSRange slash = [tail rangeOfString:@"/"];
        NSString *fileId = (slash.location != NSNotFound)
            ? [tail substringToIndex:slash.location]
            : tail;
        if (fileId.length > 10) {
            return [NSString stringWithFormat:
                    @"https://drive.usercontent.google.com/download?id=%@&export=download&confirm=t",
                    fileId];
        }
    }

    return s;
}

#pragma mark - Скачивание пакета (с прогрессом)

- (void)downloadTapped {
    NSString *urlString = [_app objectForKey:@"url"];
    if (!urlString || urlString.length < 5) {
        UIAlertView *alert = [[UIAlertView alloc] initWithTitle:@"Нет ссылки"
                                                        message:@"Для этого приложения пока не задана ссылка на загрузку."
                                                       delegate:nil
                                              cancelButtonTitle:@"Ок"
                                              otherButtonTitles:nil];
        [alert show];
        [alert release];
        return;
    }

    // Если ссылка на страницу облака — превращаем её в прямую
    urlString = [self directURLFromString:urlString];

    // Папка загрузок (создаём всю цепочку, если её нет)
    NSString *dir = @"/var/mobile/Media/Downloads/RetroStore";
    NSFileManager *fm = [NSFileManager defaultManager];
    if (![fm fileExistsAtPath:dir]) {
        [fm createDirectoryAtPath:dir
           withIntermediateDirectories:YES
                            attributes:nil
                                 error:nil];
    }

    // Имя файла: Название_версия.расширение (апострофы вырезаем — они ломают команды установки)
    NSString *safeName = [[[[[_app objectForKey:@"name"]
        stringByReplacingOccurrencesOfString:@"/" withString:@"_"]
        stringByReplacingOccurrencesOfString:@"\\" withString:@"_"]
        stringByReplacingOccurrencesOfString:@"'" withString:@"_"]
        stringByReplacingOccurrencesOfString:@"\"" withString:@"_"];
    NSString *ext = [urlString pathExtension];
    if (ext.length == 0) ext = @"ipa";
    NSString *ver = [_app objectForKey:@"version"];
    NSString *fileName = (ver && ver.length > 0)
        ? [NSString stringWithFormat:@"%@_%@.%@", safeName, ver, ext]
        : [NSString stringWithFormat:@"%@.%@", safeName, ext];

    [_dlPath release];
    _dlPath = [[dir stringByAppendingPathComponent:fileName] retain];
    [_dlExt release];
    _dlExt = [ext retain];

    NSURL *url = [NSURL URLWithString:urlString];

    // Диалог с прогрессом: полоса + проценты в сообщении
    UIAlertView *progress = [[UIAlertView alloc] initWithTitle:@"Скачивание…"
                                                       message:@"Подготовка…"
                                                      delegate:nil
                                             cancelButtonTitle:nil
                                             otherButtonTitles:nil];
    [progress show];

    UIActivityIndicatorView *spin = [[UIActivityIndicatorView alloc]
        initWithActivityIndicatorStyle:UIActivityIndicatorViewStyleWhiteLarge];
    spin.frame = CGRectMake((progress.bounds.size.width - 37) / 2, 52, 37, 37);
    [spin startAnimating];
    [progress addSubview:spin];
    [spin release];

    UIProgressView *bar = [[UIProgressView alloc] initWithProgressViewStyle:UIProgressViewStyleBar];
    bar.frame = CGRectMake(20, 102, progress.bounds.size.width - 40, 8);
    bar.progress = 0.0;
    [progress addSubview:bar];
    _progressBar = bar;
    [bar release];

    _progressAlert = progress;
    [progress release];

    // Буфер приёма
    [_dlData release];
    _dlData = [[NSMutableData data] retain];
    _dlExpected = 0;

    [self startDownloadWithURL:url];
}

// Ищем NSURLConnection и строим запрос в рантайме, без линковки:
// на разных iOS эти классы экспортируются разными фреймворками
- (void)startDownloadWithURL:(NSURL *)url {
    Class connClass = objc_getClass("NSURLConnection");

    // Если класс ещё не загружен — пробуем принудительно подгрузить CFNetwork
    if (!connClass) {
        dlopen("/System/Library/Frameworks/CFNetwork.framework/CFNetwork", RTLD_LAZY);
        connClass = objc_getClass("NSURLConnection");
    }

    id req = RSURLRequestWithURL(url);

    if (!connClass || !req) {
        [self fallbackDownload:url];
        return;
    }

    SEL initSel = NSSelectorFromString(@"initWithRequest:delegate:startImmediately:");

    id conn = ((id(*)(id, SEL))objc_msgSend)(connClass, @selector(alloc));

    if (![conn respondsToSelector:initSel]) {
        [conn release];
        [self fallbackDownload:url];
        return;
    }

    conn = ((id(*)(id, SEL, id, id, BOOL))objc_msgSend)(conn, initSel, req, self, YES);
    _dlConn = conn;
}

- (void)cancelConnection {
    if (_dlConn) {
        ((void(*)(id, SEL))objc_msgSend)(_dlConn, @selector(cancel));
        [_dlConn release];
        _dlConn = nil;
    }
}

// Запасной путь без прогресса: если NSURLConnection найти не удалось
- (void)fallbackDownload:(NSURL *)url {
    dispatch_async(dispatch_get_global_queue(DISPATCH_QUEUE_PRIORITY_DEFAULT, 0), ^{
        NSData *data = [NSData dataWithContentsOfURL:url];
        dispatch_async(dispatch_get_main_queue(), ^{
            if (data && data.length > 0) {
                [_dlData setData:data];
                [self finishDownload];
            } else {
                [self closeDownloadUI];
                [self showDelayedAlertWithTitle:@"Ошибка"
                                         message:@"Не удалось скачать файл.\nПроверьте интернет и попробуйте снова."
                                       canInstall:NO];
            }
        });
    });
}

- (void)connection:(id)conn didReceiveResponse:(id)resp {
    long long expected = [resp expectedContentLength];
    _dlExpected = (expected > 0) ? expected : 0; // -1 значит «размер неизвестен»
    [self updateProgressUI];
}

- (void)connection:(id)conn didReceiveData:(NSData *)data {
    [_dlData appendData:data];
    [self updateProgressUI];
}

- (void)updateProgressUI {
    if (!_progressAlert) return;
    if (_dlExpected > 0) {
        float p = (float)_dlData.length / (float)_dlExpected;
        if (p > 1.0) p = 1.0;
        _progressBar.progress = p;
        _progressAlert.message = [NSString stringWithFormat:@"%.0f %%", p * 100.0];
    } else {
        // Размер сервер не сообщил — показываем сколько уже скачалось
        _progressAlert.message = [NSString stringWithFormat:@"%.1f МБ", _dlData.length / 1048576.0];
    }
}

- (void)connectionDidFinishLoading:(id)conn {
    [self finishDownload];
}

- (void)connection:(id)conn didFailWithError:(NSError *)err {
    [_dlData release];
    _dlData = nil;
    [self closeDownloadUI];
    [self showDelayedAlertWithTitle:@"Ошибка"
                            message:@"Не удалось скачать файл.\nПроверьте интернет и попробуйте снова."
                          canInstall:NO];
}

- (void)closeDownloadUI {
    [_progressAlert dismissWithClickedButtonIndex:0 animated:YES];
    [_progressAlert release];
    _progressAlert = nil;
    _progressBar = nil;
    [self cancelConnection];
}

- (void)finishDownload {
    // Проверки: файл скачался и это действительно пакет, а не страница облака
    BOOL looksOK = NO;
    if (_dlData.length > 0) {
        if ([_dlExt caseInsensitiveCompare:@"ipa"] == NSOrderedSame) {
            // ipa — это zip, начинается с "PK"
            if (_dlData.length > 4) {
                const char *bytes = (const char *)[_dlData bytes];
                looksOK = (bytes[0] == 'P' && bytes[1] == 'K');
            }
        } else {
            looksOK = YES; // deb и прочие — проверяем только непустоту
        }
    }

    BOOL canInstall = NO;
    NSString *title, *message;

    if (looksOK && [_dlData writeToFile:_dlPath atomically:YES]) {
        canInstall = YES;
        title = @"Файл скачан";
        message = [NSString stringWithFormat:@"%@ · %.1f МБ\nУстановить сейчас?",
                   [_dlPath lastPathComponent], _dlData.length / 1048576.0];
    } else if (_dlData.length > 0 && !looksOK) {
        // Сервер отдал не файл, а страницу
        title = @"Ошибка";
        message = @"Сервер вернул не файл, а страницу.\nПроверьте ссылку в apps.json.";
    } else {
        title = @"Ошибка";
        message = @"Не удалось скачать файл.\nПроверьте интернет и попробуйте снова.";
    }

    [_dlData release];
    _dlData = nil;
    [self closeDownloadUI];
    [self showDelayedAlertWithTitle:title message:message canInstall:canInstall];
}

- (void)showDelayedAlertWithTitle:(NSString *)title
                           message:(NSString *)message
                        canInstall:(BOOL)canInstall {
    // Результат показываем чуть позже, чтобы алерты не наехали друг на друга
    dispatch_after(dispatch_time(DISPATCH_TIME_NOW, 0.4 * NSEC_PER_SEC),
                   dispatch_get_main_queue(), ^{
        UIAlertView *done;
        if (canInstall) {
            done = [[UIAlertView alloc] initWithTitle:title
                                              message:message
                                             delegate:self
                                    cancelButtonTitle:@"Отмена"
                                    otherButtonTitles:@"Установить", nil];
        } else {
            done = [[UIAlertView alloc] initWithTitle:title
                                              message:message
                                             delegate:nil
                                    cancelButtonTitle:@"Ок"
                                    otherButtonTitles:nil];
        }
        done.tag = 0;
        [done show];
        [done release];
    });
}

#pragma mark - Установка скачанного пакета

- (void)alertView:(UIAlertView *)alertView clickedButtonAtIndex:(NSInteger)buttonIndex {
    if (alertView.tag == 0) {
        // Диалог «Установить / Отмена»
        if (buttonIndex == 1) [self installPackage];
    } else if (alertView.tag == 1) {
        // Диалог «Перезагрузить / Позже»
        if (buttonIndex == 0) {
            dispatch_async(dispatch_get_global_queue(DISPATCH_QUEUE_PRIORITY_DEFAULT, 0), ^{
                system("reboot");
            });
        }
    }
}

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
    NSString *helper = @"/Applications/RetroStore.app/RetroHelper";

    if ([ext isEqualToString:@"deb"] || [ext isEqualToString:@"ipa"]) {
        // Хелпер с setuid выполняет установку от root
        if ([fm fileExistsAtPath:helper]) {
            cmd = [NSString stringWithFormat:@"%@ '%@'", helper, path];
        } else {
            UIAlertView *a = [[UIAlertView alloc] initWithTitle:@"Хелпер не найден"
                            message:@"Не найден RetroHelper — установите последнюю версию RetroStore (deb)."
                           delegate:nil
                  cancelButtonTitle:@"Ок"
                  otherButtonTitles:nil];
            [a show];
            [a release];
            return;
        }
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


        NSString *cmd = nil;
    NSString *ext = [_dlExt lowercaseString];
    NSFileManager *fm = [NSFileManager defaultManager];
    NSString *helper = @"/Applications/RetroStore.app/RetroHelper";

    if ([ext isEqualToString:@"deb"] || [ext isEqualToString:@"ipa"]) {
        // Хелпер с setuid выполняет установку от root
        if ([fm fileExistsAtPath:helper]) {
            cmd = [NSString stringWithFormat:@"%@ '%@'", helper, path];
        } else {
            UIAlertView *a = [[UIAlertView alloc] initWithTitle:@"Хелпер не найден"
                            message:@"Не найден RetroHelper — установите последнюю версию RetroStore (deb)."
                           delegate:nil
                  cancelButtonTitle:@"Ок"
                  otherButtonTitles:nil];
            [a show];
            [a release];
            return;
        }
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
                UIAlertView *bad = [[UIAlertView alloc] initWithTitle:@"Установка не удалась"
                    message:[NSString stringWithFormat:@"Код ошибки: %d\nФайл: %@\n\nМожно установить вручную: откройте файл через Filza или выполните dpkg -i по SSH.", rc, path]
                   delegate:nil
          cancelButtonTitle:@"Ок"
          otherButtonTitles:nil];
                [bad show];
                [bad release];
            }
        });
    });
}

@end
