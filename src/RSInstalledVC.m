#import "RSInstalledVC.h"
#import "RSAppDetailVC.h"
#import "RSDataStore.h"
#import "RSInstalled.h"
#import "RSTheme.h"
#import "RSLang.h"
#import "RSImageCache.h"

@implementation RSInstalledVC {
    UITableView *_table;
    NSArray *_apps;               // записи каталога, реально стоящие на устройстве
    UILabel *_empty;
    NSMutableDictionary *_pendingIcons;
}

- (id)init {
    self = [super init];
    if (self) {
        self.title = RSSTR(@"Установленные", @"Installed");
    }
    return self;
}

- (void)dealloc {
    [[NSNotificationCenter defaultCenter] removeObserver:self];
    [_apps release];
    [_table release];
    [_empty release];
    [_pendingIcons release];
    [super dealloc];
}

#pragma mark - Жизненный цикл

- (void)loadView {
    // Не присваиваем alloc-объект напрямую в self.view —
    // retain-сеттер оставит лишний retain навсегда (утечка)
    UIView *root = [[UIView alloc] initWithFrame:[UIScreen mainScreen].bounds];
    self.view = root;
    [root release];

    self.view.backgroundColor = [RSTheme pageBackground];

    _pendingIcons = [[NSMutableDictionary alloc] init];

    CGFloat w = [UIScreen mainScreen].bounds.size.width;
    CGFloat h = [UIScreen mainScreen].bounds.size.height;

    _table = [[UITableView alloc] initWithFrame:CGRectMake(0, 0, w, h) style:UITableViewStylePlain];
    _table.delegate = self;
    _table.dataSource = self;
    _table.separatorColor = [UIColor colorWithRed:0.88 green:0.89 blue:0.91 alpha:1.0];
    _table.autoresizingMask = UIViewAutoresizingFlexibleWidth | UIViewAutoresizingFlexibleHeight;
    _table.backgroundView = nil; // иначе iOS 6 может нарисовать чёрное
    _table.backgroundColor = [RSTheme pageBackground];
    [self.view addSubview:_table];

    _empty = [[UILabel alloc] initWithFrame:CGRectMake(0, 120, w, 60)];
    _empty.textAlignment = NSTextAlignmentCenter;
    _empty.textColor = [RSTheme secondaryText];
    _empty.font = [UIFont systemFontOfSize:15];
    _empty.hidden = YES;
    [self.view addSubview:_empty];

    [[NSNotificationCenter defaultCenter] addObserver:self
                                             selector:@selector(catalogUpdated:)
                                                 name:RSCatalogUpdatedNotification
                                               object:nil];
    [[NSNotificationCenter defaultCenter] addObserver:self
                                             selector:@selector(themeChanged:)
                                                 name:RSThemeChangedNotification
                                               object:nil];
    [[NSNotificationCenter defaultCenter] addObserver:self
                                             selector:@selector(installedChanged:)
                                                 name:RSInstalledChangedNotification
                                               object:nil];
}

- (void)viewWillAppear:(BOOL)animated {
    [super viewWillAppear:animated];
    [self refresh];
}

- (void)refresh {
    // Пересканируем /Applications и /var/mobile/Applications:
    // после установки/удаления индекс устарел
    RSInstalledReloadCache();

    // Берём весь каталог и оставляем только те записи, чей бандл реально
    // стоит на устройстве. Критерий тот же, что у кнопки на карточке —
    // RSBundleReallyInstalled, поэтому список и кнопки не разойдутся
    NSArray *all = [[RSDataStore sharedStore] allApps];
    NSMutableArray *installed = [NSMutableArray array];
    for (id obj in all) {
        if ([obj isKindOfClass:[NSDictionary class]] && RSBundleReallyInstalled(obj)) {
            [installed addObject:obj];
        }
    }

    [_apps release];
    _apps = [installed retain];

    NSLog(@"[RSInstalled] refresh: каталог %lu, установлено %lu",
          (unsigned long)all.count, (unsigned long)_apps.count);

    _empty.hidden = _apps.count > 0;
    _empty.text = RSSTR(@"Пока ничего не установлено", @"Nothing installed yet");
    [_table reloadData];
}

// Уведомления могут прийти с фонового потока — UIKit только на main
- (void)catalogUpdated:(NSNotification *)n {
    if ([NSThread isMainThread]) {
        [self refresh];
    } else {
        dispatch_async(dispatch_get_main_queue(), ^{
            [self refresh];
        });
    }
}

- (void)installedChanged:(NSNotification *)n {
    if ([NSThread isMainThread]) {
        [self refresh];
    } else {
        dispatch_async(dispatch_get_main_queue(), ^{
            [self refresh];
        });
    }
}

- (void)themeChanged:(NSNotification *)n {
    self.view.backgroundColor = [RSTheme pageBackground];
    _table.backgroundColor = [RSTheme pageBackground];
    _empty.textColor = [RSTheme secondaryText];
    [_table reloadData];
}

#pragma mark - Загрузка иконок без гонки

// Ключ — NSValue вокруг view, проверка URL при возврате:
// при reuse ячейка не получит чужую иконку
- (void)loadImage:(NSString *)urlString intoView:(UIImageView *)view {
    view.image = nil;
    if (!urlString || urlString.length < 5) return;

    NSValue *key = [NSValue valueWithNonretainedObject:view];
    [_pendingIcons setObject:urlString forKey:key];

    dispatch_async(dispatch_get_global_queue(DISPATCH_QUEUE_PRIORITY_DEFAULT, 0), ^{
        UIImage *img = RSImageForIcon(urlString);
        dispatch_async(dispatch_get_main_queue(), ^{
            NSString *want = [_pendingIcons objectForKey:key];
            if (!want || ![want isEqualToString:urlString]) return;
            [_pendingIcons removeObjectForKey:key];
            view.image = img;
        });
    });
}

#pragma mark - Таблица

- (NSInteger)tableView:(UITableView *)tv numberOfRowsInSection:(NSInteger)s {
    return _apps.count;
}

- (CGFloat)tableView:(UITableView *)tv heightForRowAtIndexPath:(NSIndexPath *)ip {
    return 76.0;
}

- (UITableViewCell *)tableView:(UITableView *)tv cellForRowAtIndexPath:(NSIndexPath *)ip {
    static NSString *id_ = @"InstalledCell";
    UITableViewCell *cell = [tv dequeueReusableCellWithIdentifier:id_];
    if (cell == nil) {
        cell = [[UITableViewCell alloc] initWithStyle:UITableViewCellStyleDefault reuseIdentifier:id_];
        cell.selectionStyle = UITableViewCellSelectionStyleNone;

        // На iOS 6 cell.backgroundColor у plain-ячеек не работает —
        // только явный backgroundView
        UIView *bg = [[UIView alloc] initWithFrame:cell.bounds];
        bg.backgroundColor = [UIColor whiteColor];
        bg.autoresizingMask = UIViewAutoresizingFlexibleWidth | UIViewAutoresizingFlexibleHeight;
        cell.backgroundView = bg;
        [bg release];
        cell.backgroundColor = [UIColor clearColor];

        UIImageView *icon = [[UIImageView alloc] initWithFrame:CGRectMake(12, 12, 52, 52)];
        icon.tag = 1;
        icon.layer.cornerRadius = 11.0;
        icon.clipsToBounds = YES;
        icon.backgroundColor = [UIColor colorWithWhite:0.88 alpha:1.0];
        [cell.contentView addSubview:icon];
        [icon release];

        UILabel *name = [[UILabel alloc] initWithFrame:CGRectMake(76, 12, 170, 20)];
        name.tag = 2;
        name.font = [UIFont boldSystemFontOfSize:16];
        name.backgroundColor = [UIColor clearColor];
        [cell.contentView addSubview:name];
        [name release];

        UILabel *meta = [[UILabel alloc] initWithFrame:CGRectMake(76, 34, 170, 16)];
        meta.tag = 3;
        meta.font = [UIFont systemFontOfSize:12];
        meta.textColor = [UIColor grayColor];
        meta.backgroundColor = [UIColor clearColor];
        [cell.contentView addSubview:meta];
        [meta release];

        // «УСТАНОВЛЕНО» — здесь всегда: список и так только из установленных
        UILabel *inst = [[UILabel alloc] initWithFrame:CGRectMake(76, 54, 170, 14)];
        inst.tag = 4;
        inst.font = [UIFont boldSystemFontOfSize:10];
        inst.textColor = [UIColor colorWithRed:0.2 green:0.6 blue:0.25 alpha:1.0];
        inst.backgroundColor = [UIColor clearColor];
        [cell.contentView addSubview:inst];
        [inst release];

        // Версия справа — установленная, если известна
        UILabel *ver = [[UILabel alloc] initWithFrame:CGRectMake(cell.bounds.size.width - 78, 14, 66, 16)];
        ver.tag = 5;
        ver.font = [UIFont systemFontOfSize:12];
        ver.textColor = [UIColor colorWithRed:0.55 green:0.57 blue:0.60 alpha:1.0];
        ver.textAlignment = NSTextAlignmentRight;
        ver.backgroundColor = [UIColor clearColor];
        ver.autoresizingMask = UIViewAutoresizingFlexibleLeftMargin;
        [cell.contentView addSubview:ver];
        [ver release];
    }

    NSDictionary *app = [_apps objectAtIndex:ip.row];

    UIImageView *icon = (UIImageView *)[cell.contentView viewWithTag:1];
    UILabel *name = (UILabel *)[cell.contentView viewWithTag:2];
    UILabel *meta = (UILabel *)[cell.contentView viewWithTag:3];
    UILabel *inst = (UILabel *)[cell.contentView viewWithTag:4];
    UILabel *ver = (UILabel *)[cell.contentView viewWithTag:5];

    name.text = [app objectForKey:@"name"];
    name.textColor = [RSTheme primaryText];

    // Автор из каталога, если есть — иначе категория и размер
    NSString *author = [app objectForKey:@"author"];
    if (author && author.length > 0) {
        meta.text = author;
    } else {
        meta.text = [NSString stringWithFormat:@"%@ · %@",
                     RSDisplayCategory([app objectForKey:@"category"]),
                     RSDisplaySize([app objectForKey:@"size"])];
    }

    inst.hidden = NO;
    inst.text = RSSTR(@"УСТАНОВЛЕНО", @"INSTALLED");

    // Показываем реально установленную версию, а не из каталога
    NSString *instVer = RSInstalledVersionForApp(app);
    ver.text = instVer ? instVer : [app objectForKey:@"version"];
    if (!ver.text || ver.text.length == 0) ver.text = @"";

    [self loadImage:[app objectForKey:@"icon"] intoView:icon];

    return cell;
}

- (void)tableView:(UITableView *)tv didSelectRowAtIndexPath:(NSIndexPath *)ip {
    [tv deselectRowAtIndexPath:ip animated:YES];

    NSDictionary *app = [_apps objectAtIndex:ip.row];
    RSAppDetailVC *detail = [[RSAppDetailVC alloc] initWithApp:app];
    [self.navigationController pushViewController:detail animated:YES];
    [detail release];
}

@end
