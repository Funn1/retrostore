#import "RSAppListVC.h"
#import "RSAppDetailVC.h"
#import "RSDataStore.h"
#import "RSInstalled.h"
#import "RSTheme.h"
#import "RSLang.h"
#import "RSImageCache.h"

// Экранное имя категории: внутренние ключи совпадают с полем category
// в apps.json, их не переводим — показываем перевод только на экране
static NSString *RSAppListDisplayName(NSString *cat) {
    if ([cat isEqualToString:@"Игры"])         return RSSTR(@"Игры", @"Games");
    if ([cat isEqualToString:@"Приложения"])   return RSSTR(@"Приложения", @"Apps");
    if ([cat isEqualToString:@"Другое"])       return RSSTR(@"Другое", @"Other");
    if ([cat isEqualToString:@"Аркады"])       return RSSTR(@"Аркады", @"Arcade");
    if ([cat isEqualToString:@"Гонки"])        return RSSTR(@"Гонки", @"Racing");
    if ([cat isEqualToString:@"Головоломки"])  return RSSTR(@"Головоломки", @"Puzzles");
    if ([cat isEqualToString:@"РПГ"])          return RSSTR(@"РПГ", @"RPG");
    if ([cat isEqualToString:@"Экшен"])        return RSSTR(@"Экшен", @"Action");
    if ([cat isEqualToString:@"Стратегии"])    return RSSTR(@"Стратегии", @"Strategy");
    if ([cat isEqualToString:@"Симуляторы"])   return RSSTR(@"Симуляторы", @"Simulators");
    if ([cat isEqualToString:@"Интернет"])     return RSSTR(@"Интернет", @"Internet");
    if ([cat isEqualToString:@"Общение"])      return RSSTR(@"Общение", @"Social");
    if ([cat isEqualToString:@"Видео"])        return RSSTR(@"Видео", @"Video");
    if ([cat isEqualToString:@"Музыка"])       return RSSTR(@"Музыка", @"Music");
    if ([cat isEqualToString:@"Фото"])         return RSSTR(@"Фото", @"Photo");
    if ([cat isEqualToString:@"Финансы"])      return RSSTR(@"Финансы", @"Finance");
    if ([cat isEqualToString:@"Обои"])         return RSSTR(@"Обои", @"Wallpapers");
    if ([cat isEqualToString:@"Утилиты"])      return RSSTR(@"Утилиты", @"Utilities");
    if ([cat isEqualToString:@"Твики"])        return RSSTR(@"Твики", @"Tweaks");
    return cat;
}

@implementation RSAppListVC {
    UITableView *_table;
    NSString *_category;
    NSArray *_apps;
    UILabel *_empty;
    NSMutableDictionary *_pendingIcons; // URL, который ждёт каждая иконка
}

- (id)initWithCategory:(NSString *)category {
    self = [super init];
    if (self) {
        _category = [category retain];
        // Заголовок — экранный перевод, _category хранит внутренний ключ
        self.title = RSAppListDisplayName(_category);
    }
    return self;
}

- (void)dealloc {
    [[NSNotificationCenter defaultCenter] removeObserver:self];
    [_category release];
    [_apps release];
    [_table release];
    [_empty release];
    [_pendingIcons release];
    [super dealloc];
}

#pragma mark - Жизненный цикл

- (void)loadView {
    // ВАЖНО: не присваиваем alloc-объект напрямую в self.view —
    // retain-сеттер оставит лишний retain навсегда (утечка).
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
}

- (void)viewWillAppear:(BOOL)animated {
    [super viewWillAppear:animated];
    [self refresh];
}

- (void)refresh {
    RSDataStore *store = [RSDataStore sharedStore];
    [_apps release];
    _apps = [[store appsForCategory:_category] retain];

    NSLog(@"[RSAppList] refresh: категория %@, %lu строк",
          _category, (unsigned long)_apps.count);

    _empty.hidden = _apps.count > 0;
    _empty.text = [NSString stringWithFormat:RSSTR(@"В категории «%@» пока пусто",
                                                    @"Nothing in the “%@” category yet"),
                   RSAppListDisplayName(_category)];
    [_table reloadData];
}

// ВАЖНО: уведомление может прийти с фонового потока (загрузка каталога).
// Вся работа с UIKit обязана идти только на main-потоке.
- (void)catalogUpdated:(NSNotification *)n {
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

// Ключ — NSValue вокруг view (словарь требует NSCopying). Блок захватывает
// view с retain, поэтому объект не умрёт, пока блок жив. Проверка URL
// гарантирует, что при reuse ячейка не получит чужую картинку.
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
    static NSString *id_ = @"AppListCell";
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

        // «УСТАНОВЛЕНО» — по факту наличия бандла в /Applications,
        // а не по остаткам в installed.plist
        UILabel *inst = [[UILabel alloc] initWithFrame:CGRectMake(76, 54, 170, 14)];
        inst.tag = 4;
        inst.font = [UIFont boldSystemFontOfSize:10];
        inst.textColor = [UIColor colorWithRed:0.2 green:0.6 blue:0.25 alpha:1.0];
        inst.backgroundColor = [UIColor clearColor];
        [cell.contentView addSubview:inst];
        [inst release];

        // Версия справа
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

    NSLog(@"[RSAppList] row %ld: начало (%@)",
          (long)ip.row, [app objectForKey:@"name"] ?: @"?");

    UIImageView *icon = (UIImageView *)[cell.contentView viewWithTag:1];
    UILabel *name = (UILabel *)[cell.contentView viewWithTag:2];
    UILabel *meta = (UILabel *)[cell.contentView viewWithTag:3];
    UILabel *inst = (UILabel *)[cell.contentView viewWithTag:4];
    UILabel *ver = (UILabel *)[cell.contentView viewWithTag:5];

    name.text = [app objectForKey:@"name"];
    name.textColor = [RSTheme primaryText];

    meta.text = [NSString stringWithFormat:@"%@ · %@",
                 RSDisplayCategory([app objectForKey:@"category"]),
                 RSDisplaySize([app objectForKey:@"size"])];

    NSLog(@"[RSAppList] row %ld: до RSInstalledVersionForApp", (long)ip.row);

    NSString *instVer = RSInstalledVersionForApp(app);
    NSLog(@"[RSAppList] row %ld: instVer=%@", (long)ip.row, instVer ?: @"nil");

    BOOL really = RSBundleReallyInstalled(app);
    NSLog(@"[RSAppList] row %ld: really=%d", (long)ip.row, really);

    if (instVer && !really) instVer = nil;
    inst.hidden = (instVer == nil);
    inst.text = RSSTR(@"УСТАНОВЛЕНО", @"INSTALLED");

    ver.text = instVer ? instVer : [app objectForKey:@"version"];
    if (!ver.text || ver.text.length == 0) ver.text = @"";

    [self loadImage:[app objectForKey:@"icon"] intoView:icon];

    NSLog(@"[RSAppList] row %ld: конец", (long)ip.row);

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
