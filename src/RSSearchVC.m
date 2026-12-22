#import "RSSearchVC.h"
#import "RSAppDetailVC.h"
#import "RSDataStore.h"
#import "RSInstalled.h"
#import "RSTheme.h"
#import "RSImageCache.h"

// Заявляем протоколы: без этого компилятор с -Werror не даёт
// присвоить self в _table.delegate / _table.dataSource / _search.delegate
@interface RSSearchVC () <UITableViewDelegate, UITableViewDataSource, UISearchBarDelegate>
@end

// Стрелка назад в том же контурном стиле, что и иконки вкладок (RSIcons.h)
static UIImage *RSDrawBackIcon(UIColor *color) {
    UIGraphicsBeginImageContextWithOptions(CGSizeMake(24, 24), NO, 0);

    UIBezierPath *p = [UIBezierPath bezierPath];
    [p moveToPoint:CGPointMake(15, 5)];
    [p addLineToPoint:CGPointMake(8, 12)];
    [p addLineToPoint:CGPointMake(15, 19)];
    p.lineWidth = 2.6;
    p.lineCapStyle = kCGLineCapRound;
    p.lineJoinStyle = kCGLineJoinRound;
    [color setStroke];
    [p stroke];

    UIImage *img = UIGraphicsGetImageFromCurrentImageContext();
    UIGraphicsEndImageContext();
    return img;
}

@implementation RSSearchVC {
    UITableView *_table;
    UISearchBar *_search;
    NSArray *_list;                 // весь каталог
    NSMutableArray *_filtered;      // результаты поиска
    UILabel *_empty;
    NSMutableDictionary *_pendingIcons;
}

- (id)init {
    self = [super init];
    if (self) {
        self.title = @"Поиск";
    }
    return self;
}

- (void)dealloc {
    [[NSNotificationCenter defaultCenter] removeObserver:self];
    [_list release];
    [_filtered release];
    [_table release];
    [_search release];
    [_empty release];
    [_pendingIcons release];
    [super dealloc];
}

- (void)loadView {
    // ВАЖНО: не присваиваем alloc-объект напрямую в self.view —
    // retain-сеттер оставит лишний retain навсегда (утечка).
    UIView *root = [[UIView alloc] initWithFrame:[UIScreen mainScreen].bounds];
    self.view = root;
    [root release];

    self.view.backgroundColor = [RSTheme pageBackground];

    _pendingIcons = [[NSMutableDictionary alloc] init];
    _filtered = [[NSMutableArray alloc] init];

    // Таблица — по реальным границам view, а не во весь экран:
    // если таблица выше видимой области (навбар сверху, таббар снизу),
    // нижние строки уходят под таббар, а скролл откатывает наверх
    CGRect b = self.view.bounds;

    _table = [[UITableView alloc] initWithFrame:CGRectMake(0, 0, b.size.width, b.size.height)
                                                style:UITableViewStylePlain];
    _table.delegate = self;
    _table.dataSource = self;
    _table.separatorColor = [UIColor colorWithRed:0.88 green:0.89 blue:0.91 alpha:1.0];
    _table.autoresizingMask = UIViewAutoresizingFlexibleWidth | UIViewAutoresizingFlexibleHeight;
    _table.backgroundView = nil; // иначе iOS 6 может нарисовать чёрное
    _table.backgroundColor = [RSTheme pageBackground];

    // Строка поиска — шапкой таблицы: прокручивается вместе со списком
    _search = [[UISearchBar alloc] initWithFrame:CGRectMake(0, 0, b.size.width, 44)];
    _search.placeholder = @"Поиск приложений";
    _search.delegate = self;
    _search.autocorrectionType = UITextAutocorrectionTypeNo;
    _search.autocapitalizationType = UITextAutocapitalizationTypeNone;
    _table.tableHeaderView = _search;

    [self.view addSubview:_table];

    _empty = [[UILabel alloc] initWithFrame:CGRectMake(0, 120, b.size.width, 60)];
    _empty.textAlignment = NSTextAlignmentCenter;
    _empty.textColor = [RSTheme secondaryText];
    _empty.font = [UIFont systemFontOfSize:15];
    _empty.hidden = YES;
    _empty.text = @"Ничего не найдено";
    [self.view addSubview:_empty];

    [self updateBackButton];

    [[NSNotificationCenter defaultCenter] addObserver:self
                                             selector:@selector(catalogUpdated:)
                                                 name:RSCatalogUpdatedNotification
                                               object:nil];
    [[NSNotificationCenter defaultCenter] addObserver:self
                                             selector:@selector(themeChanged:)
                                                 name:RSThemeChangedNotification
                                               object:nil];
}

// Кнопка-стрелка слева в навбаре. Цвет — как у остальных иконок шапки:
// в классике белая на синей полосе, во Flat — тёмная на светлой
- (void)updateBackButton {
    UIColor *col = [RSTheme isModern]
        ? [UIColor colorWithWhite:0.10 alpha:1.0]
        : [UIColor whiteColor];

    UIBarButtonItem *back = [[UIBarButtonItem alloc] initWithImage:RSDrawBackIcon(col)
                                                             style:UIBarButtonItemStylePlain
                                                            target:self
                                                            action:@selector(goBack)];
    self.navigationItem.leftBarButtonItem = back;
    [back release];
}

// «Назад»: прячем клавиатуру, чистим запрос и результат,
// возвращаемся на первую вкладку (Обзор)
- (void)goBack {
    [_search resignFirstResponder];
    _search.text = @"";
    [self refilter];

    if (self.tabBarController) {
        self.tabBarController.selectedIndex = 0;
    }
}

- (void)viewWillAppear:(BOOL)animated {
    [super viewWillAppear:animated];
    [_list release];
    _list = [[[RSDataStore sharedStore] allApps] retain];
    [self refilter];
}

- (void)catalogUpdated:(NSNotification *)n {
    if ([NSThread isMainThread]) {
        [self reload];
    } else {
        dispatch_async(dispatch_get_main_queue(), ^{
            [self reload];
        });
    }
}

- (void)reload {
    [_list release];
    _list = [[[RSDataStore sharedStore] allApps] retain];
    [self refilter];
}

- (void)themeChanged:(NSNotification *)n {
    self.view.backgroundColor = [RSTheme pageBackground];
    _table.backgroundColor = [RSTheme pageBackground];
    _empty.textColor = [RSTheme secondaryText];
    [self updateBackButton];
    [_table reloadData];
}

#pragma mark - Фильтр

// Кириллические буквы-двойники выглядят как латинские, но это другие
// символы: «Н» на русской раскладке не находит «h» в названиях.
// Приводим запрос и названия к единой латинице — поиск работает
// одинаково с любой раскладки
static NSString *RSNormalizeQuery(NSString *q) {
    static NSDictionary *map = nil;
    if (!map) {
        map = [[NSDictionary alloc] initWithObjectsAndKeys:
               @"A", @"А", @"a", @"а",
               @"B", @"В", @"b", @"в",
               @"E", @"Е", @"e", @"е",
               @"K", @"К", @"k", @"к",
               @"M", @"М", @"m", @"м",
               @"H", @"Н", @"h", @"н",
               @"O", @"О", @"o", @"о",
               @"P", @"Р", @"p", @"р",
               @"C", @"С", @"c", @"с",
               @"T", @"Т", @"t", @"т",
               @"X", @"Х", @"x", @"х",
               @"Y", @"У", @"y", @"у",
               nil];
    }
    NSMutableString *out = [NSMutableString stringWithCapacity:q.length];
    for (NSUInteger i = 0; i < q.length; i++) {
        NSString *ch = [q substringWithRange:NSMakeRange(i, 1)];
        NSString *latin = [map objectForKey:ch];
        [out appendString:latin ? latin : ch];
    }
    return out;
}

// Совпадение по началу слова: запрос должен быть префиксом самого
// названия или любого слова внутри него. Поиск «в любом месте»
// («Shazam» по «h») сбивает с толку — в магазине ищут с начала
static BOOL RSNameMatches(NSString *normName, NSString *q) {
    if (normName.length == 0 || q.length == 0) return NO;
    if ([normName hasPrefix:q]) return YES;

    // Каждое слово названия (после пробела, точки, дефиса и т. п.)
    NSUInteger len = normName.length;
    for (NSUInteger i = 1; i < len; i++) {
        unichar prev = [normName characterAtIndex:i - 1];
        unichar cur  = [normName characterAtIndex:i];
        BOOL prevIsSep = (prev == ' ' || prev == '-' || prev == '.' || prev == '_');
        if (prevIsSep && (len - i) >= q.length) {
            NSString *tail = [normName substringWithRange:NSMakeRange(i, q.length)];
            if ([tail compare:q options:NSCaseInsensitiveSearch] == NSOrderedSame) {
                return YES;
            }
        }
        // cur не используется дальше по циклу — это ок, проверяем только границу
        (void)cur;
    }
    return NO;
}

- (void)refilter {
    NSString *q = RSNormalizeQuery([_search.text lowercaseString]);

    [_filtered removeAllObjects];
    if (q.length > 0) {
        // Ищем только по названию: в описаниях много латинских слов,
        // из-за них одиночные буквы находили «чужие» приложения
        for (NSDictionary *app in _list) {
            NSString *name = [app objectForKey:@"name"];
            if (!name) continue;
            NSString *norm = RSNormalizeQuery(name);
            if (RSNameMatches(norm, q)) {
                [_filtered addObject:app];
            }
        }
    }

    NSLog(@"[RSSearch] запрос '%@' -> %lu результатов",
          q, (unsigned long)_filtered.count);

    // «Ничего не найдено» — только если запрос непустой, а результатов нет.
    // Пустая строка: пользователь просто ещё не начал печатать
    _empty.hidden = !(_filtered.count == 0 && q.length > 0);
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

#pragma mark - Поиск: делегаты

- (void)searchBar:(UISearchBar *)sb textDidChange:(NSString *)searchText {
    [self refilter];
}

- (void)searchBarSearchButtonClicked:(UISearchBar *)sb {
    [sb resignFirstResponder];
}

#pragma mark - Таблица

- (NSInteger)tableView:(UITableView *)tv numberOfRowsInSection:(NSInteger)s {
    return _filtered.count;
}

- (CGFloat)tableView:(UITableView *)tv heightForRowAtIndexPath:(NSIndexPath *)ip {
    return 76.0;
}

- (UITableViewCell *)tableView:(UITableView *)tv cellForRowAtIndexPath:(NSIndexPath *)ip {
    static NSString *id_ = @"SearchCell";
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

        UILabel *name = [[UILabel alloc] initWithFrame:CGRectMake(76, 14, 160, 20)];
        name.tag = 2;
        name.font = [UIFont boldSystemFontOfSize:16];
        name.backgroundColor = [UIColor clearColor];
        [cell.contentView addSubview:name];
        [name release];

        UILabel *meta = [[UILabel alloc] initWithFrame:CGRectMake(76, 36, 160, 16)];
        meta.tag = 3;
        meta.font = [UIFont systemFontOfSize:12];
        meta.textColor = [UIColor grayColor];
        meta.backgroundColor = [UIColor clearColor];
        [cell.contentView addSubview:meta];
        [meta release];

        UILabel *ver = [[UILabel alloc] initWithFrame:CGRectMake(cell.bounds.size.width - 78, 14, 66, 16)];
        ver.tag = 4;
        ver.font = [UIFont systemFontOfSize:12];
        ver.textColor = [UIColor colorWithRed:0.55 green:0.57 blue:0.60 alpha:1.0];
        ver.textAlignment = NSTextAlignmentRight;
        ver.backgroundColor = [UIColor clearColor];
        ver.autoresizingMask = UIViewAutoresizingFlexibleLeftMargin;
        [cell.contentView addSubview:ver];
        [ver release];
    }

    NSDictionary *app = [_filtered objectAtIndex:ip.row];

    UIImageView *icon = (UIImageView *)[cell.contentView viewWithTag:1];
    UILabel *name = (UILabel *)[cell.contentView viewWithTag:2];
    UILabel *meta = (UILabel *)[cell.contentView viewWithTag:3];
    UILabel *ver = (UILabel *)[cell.contentView viewWithTag:4];

    name.text = [app objectForKey:@"name"];
    name.textColor = [RSTheme primaryText];
    meta.text = [NSString stringWithFormat:@"%@ · %@",
                 [app objectForKey:@"category"], [app objectForKey:@"size"]];
    ver.text = [app objectForKey:@"version"];

    [self loadImage:[app objectForKey:@"icon"] intoView:icon];

    return cell;
}

- (void)tableView:(UITableView *)tv didSelectRowAtIndexPath:(NSIndexPath *)ip {
    [tv deselectRowAtIndexPath:ip animated:YES];
    NSDictionary *app = [_filtered objectAtIndex:ip.row];
    RSAppDetailVC *detail = [[RSAppDetailVC alloc] initWithApp:app];
    [self.navigationController pushViewController:detail animated:YES];
    [detail release];
}

@end
