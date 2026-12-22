#import "RSCategoriesVC.h"
#import "RSDataStore.h"
#import "RSAppListVC.h"
#import "RSInstalled.h"
#import "RSTheme.h"
#import "RSLang.h"
#import "RSImageCache.h"

@implementation RSCategoriesVC {
    UITableView *_table;
    NSArray *_cats;
    NSString *_group;   // nil — корень (список групп), иначе список подкатегорий
}

#pragma mark - Словарь групп

// Имена групп и подкатегорий — внутренние ключи: они совпадают с
// полем category в apps.json. Переводим только то, что видим на экране
// (см. displayNameForCategory:), не трогая ключи — иначе сломается
// appsForCategory:
+ (NSDictionary *)groupMap {
    return [NSDictionary dictionaryWithObjectsAndKeys:
            [NSArray arrayWithObjects:@"Аркады", @"Гонки", @"Головоломки", @"РПГ", @"Экшен", @"Стратегии", @"Симуляторы", nil], @"Игры",
            [NSArray arrayWithObjects:@"Интернет", @"Общение", @"Видео", @"Музыка", @"Фото", @"Финансы", nil], @"Приложения",
            [NSArray arrayWithObjects:@"Обои", @"Утилиты", @"Твики", nil], @"Другое",
            nil];
}

// Экранное имя категории: для известных категорий — локализованная строка,
// для «случайных» из раздела «Другое» — как есть (их переводить нечем,
// они приходят из каталога)
- (NSString *)displayNameForCategory:(NSString *)cat {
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

- (BOOL)isKnownCategory:(NSString *)c {
    NSDictionary *map = [[self class] groupMap];
    for (NSArray *arr in [map allValues]) {
        if ([arr containsObject:c]) return YES;
    }
    return NO;
}

- (int)countForGroup:(NSString *)g {
    RSDataStore *store = [RSDataStore sharedStore];
    NSDictionary *map = [[self class] groupMap];
    int total = 0;

    for (NSString *c in [map objectForKey:g]) {
        total += (int)[[store appsForCategory:c] count];
    }

    if ([g isEqualToString:@"Другое"]) {
        for (NSString *c in [store categoryNames]) {
            if (![self isKnownCategory:c])
                total += (int)[[store appsForCategory:c] count];
        }
    }
    return total;
}

#pragma mark - Жизненный цикл

- (id)init {
    self = [super init];
    if (self) {
        self.title = RSSTR(@"Категории", @"Categories");
    }
    return self;
}

- (id)initWithGroup:(NSString *)group {
    self = [super init];
    if (self) {
        _group = [group retain];
        // Заголовок — экранный перевод группы, _group хранит внутренний ключ
        self.title = [self displayNameForCategory:group];
    }
    return self;
}

- (void)dealloc {
    [[NSNotificationCenter defaultCenter] removeObserver:self];
    [_cats release];
    [_group release];
    [_table release];
    [super dealloc];
}

- (void)viewDidLoad {
    [super viewDidLoad];

    self.view.backgroundColor = [RSTheme pageBackground];

    // ВАЖНО: ivar держит таблицу (+1 от alloc), release в dealloc.
    // Раньше здесь был ещё один release после addSubview — получался
    // over-release и SIGSEGV при обращении к освобождённому объекту.
    _table = [[UITableView alloc] initWithFrame:self.view.bounds style:UITableViewStylePlain];
    _table.delegate = self;
    _table.dataSource = self;
    _table.autoresizingMask = UIViewAutoresizingFlexibleWidth | UIViewAutoresizingFlexibleHeight;
    _table.backgroundView = nil; // иначе iOS 6 рисует чёрный фон
    _table.backgroundColor = [RSTheme pageBackground];
    _table.separatorColor = [RSTheme isModern]
        ? [UIColor colorWithRed:0.85 green:0.86 blue:0.88 alpha:1.0]
        : [UIColor colorWithRed:0.75 green:0.75 blue:0.75 alpha:1.0];
    [self.view addSubview:_table];

    // Кнопка «Настройки» в навбаре удалена: настройки живут отдельной
    // вкладкой внизу, дублировать переход не нужно

    [[NSNotificationCenter defaultCenter] addObserver:self
                                             selector:@selector(updated:)
                                                 name:RSCatalogUpdatedNotification
                                               object:nil];
    [[NSNotificationCenter defaultCenter] addObserver:self
                                             selector:@selector(themeChanged:)
                                                 name:RSThemeChangedNotification
                                               object:nil];
    [self refresh];
}

// ВАЖНО: уведомление может прийти с фонового потока (загрузка каталога).
// Вся работа с UIKit обязана идти только на main-потоке, иначе
// reloadData с фона даёт случайные краши (objectForKey: по чужому объекту).
- (void)updated:(NSNotification *)n {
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
    _table.separatorColor = [RSTheme isModern]
        ? [UIColor colorWithRed:0.85 green:0.86 blue:0.88 alpha:1.0]
        : [UIColor colorWithRed:0.75 green:0.75 blue:0.75 alpha:1.0];
    [_table reloadData];
}

- (void)refresh {
    RSDataStore *store = [RSDataStore sharedStore];
    NSDictionary *map = [[self class] groupMap];

    [_cats release];
    _cats = nil;

    if (_group == nil) {
        NSMutableArray *groups = [NSMutableArray array];
        NSArray *order = [NSArray arrayWithObjects:@"Игры", @"Приложения", @"Другое", nil];
        for (NSString *g in order) {
            if ([self countForGroup:g] > 0) [groups addObject:g];
        }
        _cats = [groups retain];
    } else {
        NSMutableArray *cats = [NSMutableArray array];
        for (NSString *c in [map objectForKey:_group]) {
            if ([[store appsForCategory:c] count] > 0)
                [cats addObject:c];
        }
        if ([_group isEqualToString:@"Другое"]) {
            for (NSString *c in [store categoryNames]) {
                if (![self isKnownCategory:c] && [[store appsForCategory:c] count] > 0)
                    [cats addObject:c];
            }
        }
        _cats = [cats retain];
    }

    [_table reloadData];
}

#pragma mark - Оформление

// Категории помечаются эмодзи на цветном бейдже. Загрузки картинок нет:
// в репо icons/ лежат иконки приложений от retrobuild.py, категорийных
// файлов там нет, а фоновые запросы в 404 — лишний трафик.
- (NSString *)emojiForCategory:(NSString *)cat {
    if ([cat isEqualToString:@"Игры"])         return @"🎮";
    if ([cat isEqualToString:@"Приложения"])   return @"📱";
    if ([cat isEqualToString:@"Другое"])       return @"📦";
    if ([cat isEqualToString:@"Аркады"])       return @"🕹";
    if ([cat isEqualToString:@"Гонки"])        return @"🏎";
    if ([cat isEqualToString:@"Головоломки"])  return @"🧩";
    if ([cat isEqualToString:@"РПГ"])          return @"🐉";
    if ([cat isEqualToString:@"Экшен"])        return @"💥";
    if ([cat isEqualToString:@"Стратегии"])    return @"♟";
    if ([cat isEqualToString:@"Симуляторы"])   return @"🚀";
    if ([cat isEqualToString:@"Интернет"])     return @"🌐";
    if ([cat isEqualToString:@"Общение"])      return @"💬";
    if ([cat isEqualToString:@"Видео"])        return @"🎬";
    if ([cat isEqualToString:@"Музыка"])       return @"🎵";
    if ([cat isEqualToString:@"Фото"])         return @"📷";
    if ([cat isEqualToString:@"Финансы"])      return @"💰";
    if ([cat isEqualToString:@"Обои"])         return @"🌄";
    if ([cat isEqualToString:@"Утилиты"])      return @"🔧";
    if ([cat isEqualToString:@"Твики"])        return @"⚙️";
    return @"❓";
}

- (UIColor *)colorForCategory:(NSString *)cat {
    if ([cat isEqualToString:@"Игры"])         return [UIColor colorWithRed:0.91 green:0.30 blue:0.24 alpha:1.0];
    if ([cat isEqualToString:@"Приложения"])   return [UIColor colorWithRed:0.16 green:0.35 blue:0.72 alpha:1.0];
    if ([cat isEqualToString:@"Другое"])       return [UIColor colorWithRed:0.45 green:0.45 blue:0.50 alpha:1.0];
    if ([cat isEqualToString:@"Аркады"])       return [UIColor colorWithRed:0.95 green:0.50 blue:0.15 alpha:1.0];
    if ([cat isEqualToString:@"Гонки"])        return [UIColor colorWithRed:0.20 green:0.65 blue:0.60 alpha:1.0];
    if ([cat isEqualToString:@"Головоломки"])  return [UIColor colorWithRed:0.45 green:0.40 blue:0.80 alpha:1.0];
    if ([cat isEqualToString:@"РПГ"])          return [UIColor colorWithRed:0.70 green:0.25 blue:0.35 alpha:1.0];
    if ([cat isEqualToString:@"Экшен"])        return [UIColor colorWithRed:0.85 green:0.30 blue:0.20 alpha:1.0];
    if ([cat isEqualToString:@"Стратегии"])    return [UIColor colorWithRed:0.30 green:0.55 blue:0.30 alpha:1.0];
    if ([cat isEqualToString:@"Симуляторы"])   return [UIColor colorWithRed:0.20 green:0.50 blue:0.75 alpha:1.0];
    if ([cat isEqualToString:@"Интернет"])     return [UIColor colorWithRed:0.10 green:0.55 blue:0.80 alpha:1.0];
    if ([cat isEqualToString:@"Общение"])      return [UIColor colorWithRed:0.20 green:0.70 blue:0.40 alpha:1.0];
    if ([cat isEqualToString:@"Видео"])        return [UIColor colorWithRed:0.75 green:0.25 blue:0.40 alpha:1.0];
    if ([cat isEqualToString:@"Музыка"])       return [UIColor colorWithRed:0.60 green:0.30 blue:0.75 alpha:1.0];
    if ([cat isEqualToString:@"Фото"])         return [UIColor colorWithRed:0.35 green:0.45 blue:0.55 alpha:1.0];
    if ([cat isEqualToString:@"Финансы"])      return [UIColor colorWithRed:0.20 green:0.60 blue:0.25 alpha:1.0];
    if ([cat isEqualToString:@"Обои"])         return [UIColor colorWithRed:0.10 green:0.62 blue:0.55 alpha:1.0];
    if ([cat isEqualToString:@"Утилиты"])      return [UIColor colorWithRed:0.95 green:0.60 blue:0.10 alpha:1.0];
    if ([cat isEqualToString:@"Твики"])        return [UIColor colorWithRed:0.55 green:0.35 blue:0.75 alpha:1.0];
    return [UIColor grayColor];
}

#pragma mark - Таблица

- (NSInteger)tableView:(UITableView *)tv numberOfRowsInSection:(NSInteger)s {
    return _cats.count;
}

- (CGFloat)tableView:(UITableView *)tv heightForRowAtIndexPath:(NSIndexPath *)ip {
    return 60.0;
}

- (UITableViewCell *)tableView:(UITableView *)tv cellForRowAtIndexPath:(NSIndexPath *)ip {
    static NSString *id_ = @"CatCell";
    UITableViewCell *cell = [tv dequeueReusableCellWithIdentifier:id_];
    if (cell == nil) {
        cell = [[UITableViewCell alloc] initWithStyle:UITableViewCellStyleValue1 reuseIdentifier:id_];
        cell.accessoryType = UITableViewCellAccessoryDisclosureIndicator;

        // На iOS 6 cell.backgroundColor не работает — только backgroundView
        UIView *bg = [[UIView alloc] initWithFrame:cell.bounds];
        bg.backgroundColor = [UIColor whiteColor];
        bg.autoresizingMask = UIViewAutoresizingFlexibleWidth | UIViewAutoresizingFlexibleHeight;
        cell.backgroundView = bg;
        [bg release];
        cell.backgroundColor = [UIColor clearColor];

        UIImageView *badge = [[UIImageView alloc] initWithFrame:CGRectMake(14, 14, 32, 32)];
        badge.tag = 9;
        badge.layer.cornerRadius = 8.0;
        badge.clipsToBounds = YES;
        [cell.contentView addSubview:badge];
        [badge release];

        UILabel *letter = [[UILabel alloc] initWithFrame:CGRectMake(14, 12, 32, 32)];
        letter.tag = 10;
        letter.textAlignment = NSTextAlignmentCenter;
        letter.textColor = [UIColor whiteColor];
        letter.font = [UIFont systemFontOfSize:18];
        letter.backgroundColor = [UIColor clearColor];
        [cell.contentView addSubview:letter];
        [letter release];

        UILabel *title = [[UILabel alloc] initWithFrame:CGRectMake(58, 18, 160, 24)];
        title.tag = 11;
        title.font = [UIFont boldSystemFontOfSize:17];
        title.backgroundColor = [UIColor clearColor];
        [cell.contentView addSubview:title];
        [title release];
    }

    NSString *cat = [_cats objectAtIndex:ip.row];

    UIImageView *badge = (UIImageView *)[cell viewWithTag:9];
    UILabel *letter = (UILabel *)[cell viewWithTag:10];
    UILabel *title = (UILabel *)[cell viewWithTag:11];

    if (badge) {
        badge.backgroundColor = [self colorForCategory:cat];
        badge.image = nil;
    }
    if (letter) {
        letter.text = [self emojiForCategory:cat];
        letter.hidden = NO;
    }
    if (title) {
        title.text = [self displayNameForCategory:cat];
        title.textColor = [RSTheme primaryText];
    }

    cell.detailTextLabel.textColor = [RSTheme secondaryText];

    // tintColor у UITableViewCell появился только в iOS 7 — на iOS 6
    // прямой вызов ронял приложение (unrecognized selector).
    if ([cell respondsToSelector:@selector(setTintColor:)]) {
        cell.tintColor = [RSTheme isModern] ? [RSTheme accentColor]
                                            : [UIColor colorWithRed:0.16 green:0.35 blue:0.72 alpha:1.0];
    }

    int count;
    if (_group == nil) {
        count = [self countForGroup:cat];
    } else {
        count = (int)[[[RSDataStore sharedStore] appsForCategory:cat] count];
    }
    cell.detailTextLabel.text = [NSString stringWithFormat:@"%d", count];

    return cell;
}

- (void)tableView:(UITableView *)tv didSelectRowAtIndexPath:(NSIndexPath *)ip {
    [tv deselectRowAtIndexPath:ip animated:YES];
    NSString *cat = [_cats objectAtIndex:ip.row];

    if (_group == nil) {
        RSCategoriesVC *sub = [[RSCategoriesVC alloc] initWithGroup:cat];
        [self.navigationController pushViewController:sub animated:YES];
        [sub release];
    } else {
        RSAppListVC *list = [[RSAppListVC alloc] initWithCategory:cat];
        [self.navigationController pushViewController:list animated:YES];
        [list release];
    }
}

@end
