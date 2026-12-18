#import "RSAppListVC.h"
#import "RSDataStore.h"
#import "RSAppDetailVC.h"

#pragma mark - Кэш картинок (общий для всех списков)

static NSMutableDictionary *RSListImageCache = nil;

static UIImage *RSListCachedImage(NSString *urlString) {
    if (!urlString || urlString.length < 5) return nil;
    if (!RSListImageCache) RSListImageCache = [[NSMutableDictionary alloc] init];

    @synchronized (RSListImageCache) {
        UIImage *cached = [RSListImageCache objectForKey:urlString];
        if (cached) return cached;
    }

    NSData *data = [NSData dataWithContentsOfURL:[NSURL URLWithString:urlString]];
    UIImage *img = [UIImage imageWithData:data];
    if (img) {
        @synchronized (RSListImageCache) {
            [RSListImageCache setObject:img forKey:urlString];
        }
    }
    return img;
}

@implementation RSAppListVC {
    NSString *_category;
    NSArray *_apps;
    UITableView *_table;
    NSMutableDictionary *_pendingIcons; // иконка -> какой URL она ждёт
}

- (id)initWithCategory:(NSString *)category {
    self = [super init];
    if (self) {
        _category = [category retain];
        self.title = category;
    }
    return self;
}

- (void)dealloc {
    [_category release];
    [_apps release];
    [_table release];
    [_pendingIcons release];
    [super dealloc];
}

- (void)viewDidLoad {
    [super viewDidLoad];
    self.view.backgroundColor = [UIColor colorWithRed:0.93 green:0.94 blue:0.96 alpha:1.0];

    _pendingIcons = [[NSMutableDictionary alloc] init];

    [_apps release];
    _apps = [[[RSDataStore sharedStore] appsForCategory:_category] retain];

    _table = [[UITableView alloc] initWithFrame:self.view.bounds style:UITableViewStylePlain];
    _table.delegate = self;
    _table.dataSource = self;
    _table.autoresizingMask = UIViewAutoresizingFlexibleWidth | UIViewAutoresizingFlexibleHeight;
    _table.backgroundColor = [UIColor colorWithRed:0.93 green:0.94 blue:0.96 alpha:1.0];
    _table.separatorStyle = UITableViewCellSeparatorStyleNone;
    [self.view addSubview:_table];
    [_table release];

    // Если в категории пусто — подпись поверх таблицы
    if (_apps.count == 0) {
        UILabel *empty = [[UILabel alloc] initWithFrame:CGRectMake(16, 100, self.view.bounds.size.width - 32, 60)];
        empty.text = @"Здесь пока пусто";
        empty.font = [UIFont systemFontOfSize:15];
        empty.textColor = [UIColor colorWithWhite:0.5 alpha:1.0];
        empty.textAlignment = NSTextAlignmentCenter;
        empty.backgroundColor = [UIColor clearColor];
        [self.view addSubview:empty];
        [empty release];
    }
}

- (NSInteger)tableView:(UITableView *)tv numberOfRowsInSection:(NSInteger)s {
    return (_apps.count + 1) / 2;
}

- (CGFloat)tableView:(UITableView *)tv heightForRowAtIndexPath:(NSIndexPath *)ip {
    return 116.0;
}

- (UITableViewCell *)tableView:(UITableView *)tv cellForRowAtIndexPath:(NSIndexPath *)ip {
    static NSString *id_ = @"GridCell";
    UITableViewCell *cell = [tv dequeueReusableCellWithIdentifier:id_];
    if (cell == nil) {
        cell = [[UITableViewCell alloc] initWithStyle:UITableViewCellStyleDefault reuseIdentifier:id_];
        cell.selectionStyle = UITableViewCellSelectionStyleNone;
        cell.backgroundColor = [UIColor colorWithRed:0.93 green:0.94 blue:0.96 alpha:1.0];
        [self buildColumn:cell col:0 offsetX:0];
        [self buildColumn:cell col:1 offsetX:155];
    }

    for (int col = 0; col < 2; col++) {
        int index = (int)(ip.row * 2) + col;
        UIView *card = [cell viewWithTag:100 + col];
        if (index < (int)_apps.count) {
            card.hidden = NO;
            [self fillCard:card col:col withApp:[_apps objectAtIndex:index] index:index];
        } else {
            card.hidden = YES;
        }
    }
    return cell;
}

- (void)buildColumn:(UITableViewCell *)cell col:(int)col offsetX:(CGFloat)x {
    UIView *card = [[UIView alloc] initWithFrame:CGRectMake(x + 10, 8, 145, 100)];
    card.tag = 100 + col;
    card.backgroundColor = [UIColor whiteColor];
    card.layer.cornerRadius = 10.0;
    card.clipsToBounds = YES;
    [cell.contentView addSubview:card];
    [card release];

    // Картинка во всю карточку; тег постоянный для колонки — его никогда не меняем
    UIImageView *icon = [[UIImageView alloc] initWithFrame:CGRectMake(0, 0, 145, 100)];
    icon.tag = 101 + col;
    icon.contentMode = UIViewContentModeScaleAspectFill;
    icon.clipsToBounds = YES;
    icon.backgroundColor = [UIColor colorWithWhite:0.88 alpha:1.0];
    [card addSubview:icon];
    [icon release];

    // Заглушка с первой буквой, пока иконка не загрузилась
    UILabel *letter = [[UILabel alloc] initWithFrame:CGRectMake(0, 0, 145, 68)];
    letter.tag = 4;
    letter.font = [UIFont boldSystemFontOfSize:34];
    letter.textColor = [UIColor colorWithWhite:0.55 alpha:1.0];
    letter.textAlignment = NSTextAlignmentCenter;
    letter.backgroundColor = [UIColor clearColor];
    [card addSubview:letter];
    [letter release];

    // Полоска поверх картинки: имя + категория
    UIView *strip = [[UIView alloc] initWithFrame:CGRectMake(0, 68, 145, 32)];
    strip.tag = 5;
    strip.backgroundColor = [UIColor colorWithWhite:0.0 alpha:0.55];
    [card addSubview:strip];
    [strip release];

    UILabel *name = [[UILabel alloc] initWithFrame:CGRectMake(3, 2, 139, 15)];
    name.tag = 2;
    name.font = [UIFont boldSystemFontOfSize:12];
    name.textColor = [UIColor whiteColor];
    name.textAlignment = NSTextAlignmentCenter;
    name.backgroundColor = [UIColor clearColor];
    name.lineBreakMode = NSLineBreakByTruncatingTail;
    [strip addSubview:name];
    [name release];

    UILabel *meta = [[UILabel alloc] initWithFrame:CGRectMake(3, 16, 139, 13)];
    meta.tag = 3;
    meta.font = [UIFont systemFontOfSize:10];
    meta.textColor = [UIColor colorWithWhite:0.85 alpha:1.0];
    meta.textAlignment = NSTextAlignmentCenter;
    meta.backgroundColor = [UIColor clearColor];
    meta.lineBreakMode = NSLineBreakByTruncatingTail;
    [strip addSubview:meta];
    [meta release];

    UIButton *btn = [UIButton buttonWithType:UIButtonTypeRoundedRect];
    btn.frame = card.bounds;
    btn.tag = 200 + col;
    btn.backgroundColor = [UIColor clearColor];
    [card addSubview:btn];
}

- (void)fillCard:(UIView *)card col:(int)col withApp:(NSDictionary *)app index:(int)index {
    UIImageView *icon = (UIImageView *)[card viewWithTag:101 + col];
    UILabel *letter = (UILabel *)[card viewWithTag:4];
    UILabel *name = (UILabel *)[card viewWithTag:2];
    UILabel *meta = (UILabel *)[card viewWithTag:3];

    name.text = [app objectForKey:@"name"];
    meta.text = [NSString stringWithFormat:@"%@ · %@",
                 [app objectForKey:@"category"], [app objectForKey:@"size"]];

    // Заглушка с первой буквой названия — видна, пока нет картинки
    NSString *n = [app objectForKey:@"name"];
    letter.text = (n.length > 0) ? [[n substringToIndex:1] uppercaseString] : @"?";
    letter.hidden = NO;
    icon.image = nil;

    NSString *iconURL = [app objectForKey:@"icon"];
    if (iconURL && iconURL.length > 5) {
        NSValue *key = [NSValue valueWithNonretainedObject:icon];
        [_pendingIcons setObject:iconURL forKey:key];

        dispatch_async(dispatch_get_global_queue(DISPATCH_QUEUE_PRIORITY_DEFAULT, 0), ^{
            UIImage *img = RSListCachedImage(iconURL);
            if (!img) return;
            dispatch_async(dispatch_get_main_queue(), ^{
                // Ставим картинку только если эта иконка всё ещё ждёт этот URL
                NSString *want = [_pendingIcons objectForKey:key];
                if (!want || ![want isEqualToString:iconURL]) return;
                [_pendingIcons removeObjectForKey:key];
                icon.image = img;
                letter.hidden = YES;
            });
        });
    }

    UIButton *btn = (UIButton *)[card viewWithTag:200 + col];
    [btn removeTarget:nil action:nil forControlEvents:UIControlEventAllEvents];
    btn.tag = 1000 + index;
    [btn addTarget:self action:@selector(cardTapped:) forControlEvents:UIControlEventTouchUpInside];
}

- (void)cardTapped:(UIButton *)btn {
    int index = btn.tag - 1000;
    if (index < 0 || index >= (int)_apps.count) return;
    NSDictionary *app = [_apps objectAtIndex:index];
    RSAppDetailVC *detail = [[RSAppDetailVC alloc] initWithApp:app];
    [self.navigationController pushViewController:detail animated:YES];
    [detail release];
}

@end
