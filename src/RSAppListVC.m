#import "RSAppListVC.h"
#import <UIKit/UIKit.h>
#import <QuartzCore/QuartzCore.h>
#import "RSAppDetailVC.h"
#import "RSInstalled.h"

#define kCellID @"RSAppCell"

// Каталог: тот же apps.json, что и в RSDataStore (сначала main, потом master)
#define kCatalogURL1 @"https://raw.githubusercontent.com/Funn1/retrostore-web/main/apps.json"
#define kCatalogURL2 @"https://raw.githubusercontent.com/Funn1/retrostore-web/master/apps.json"

@implementation RSAppListVC {
    NSString *_category;
    NSArray *_apps;
    UITableView *_table;
}

// Старый инициализатор: приложения экран загрузит сам из каталога
- (id)initWithCategory:(NSString *)category {
    self = [super initWithNibName:nil bundle:nil];
    if (self) {
        _category = [category retain];
        _apps = nil;
        self.title = category;
    }
    return self;
}

// Новый вариант: если где-то список уже передан руками
- (id)initWithCategory:(NSString *)category apps:(NSArray *)apps {
    self = [super initWithNibName:nil bundle:nil];
    if (self) {
        _category = [category retain];
        _apps = [apps retain];
        self.title = category;
    }
    return self;
}

- (void)dealloc {
    [_category release];
    [_apps release];
    [_table release];
    [super dealloc];
}

- (void)loadView {
    UIView *v = [[UIView alloc] initWithFrame:CGRectMake(0, 0, 320, 480)];
    v.autoresizingMask = UIViewAutoresizingFlexibleWidth | UIViewAutoresizingFlexibleHeight;
    v.backgroundColor = [UIColor colorWithRed:0.93 green:0.94 blue:0.96 alpha:1.0];
    self.view = v;
    [v release];
}

- (void)viewDidLoad {
    [super viewDidLoad];

    self.navigationItem.backBarButtonItem = [[[UIBarButtonItem alloc]
        initWithTitle:@"Назад"
        style:UIBarButtonItemStyleBordered
        target:nil action:nil] autorelease];

    _table = [[UITableView alloc] initWithFrame:self.view.bounds
                                          style:UITableViewStylePlain];
    _table.autoresizingMask = UIViewAutoresizingFlexibleWidth | UIViewAutoresizingFlexibleHeight;
    _table.delegate = self;
    _table.dataSource = self;
    _table.separatorStyle = UITableViewCellSeparatorStyleNone;
    _table.backgroundColor = [UIColor clearColor];
    _table.contentInset = UIEdgeInsetsMake(8, 0, 8, 0);
    [self.view addSubview:_table];
    [_table release];

    // Список не передали извне — грузим каталог сами
    if (!_apps) [self loadAppsFromCatalog];
}

// Загрузка apps.json и фильтрация по категории
- (void)loadAppsFromCatalog {
    NSString *cat = _category;
    dispatch_async(dispatch_get_global_queue(DISPATCH_QUEUE_PRIORITY_DEFAULT, 0), ^{
        NSData *data = [NSData dataWithContentsOfURL:[NSURL URLWithString:kCatalogURL1]];
        if (!data) data = [NSData dataWithContentsOfURL:[NSURL URLWithString:kCatalogURL2]];

        NSMutableArray *found = [NSMutableArray array];
        if (data) {
            id obj = nil;
            @try {
                obj = [NSJSONSerialization JSONObjectWithData:data options:0 error:nil];
            } @catch (NSException *e) {
                obj = nil;
            }
            if ([obj isKindOfClass:[NSArray class]]) {
                for (NSDictionary *app in obj) {
                    if (![app isKindOfClass:[NSDictionary class]]) continue;
                    if (!cat || cat.length == 0) {
                        [found addObject:app];
                    } else if ([[app objectForKey:@"category"] isEqualToString:cat]) {
                        [found addObject:app];
                    }
                }
            }
        } else {
            RSLogLine(@"RSAppListVC: не удалось скачать apps.json");
        }

        dispatch_async(dispatch_get_main_queue(), ^{
            [_apps release];
            _apps = [found retain];
            [_table reloadData];
        });
    });
}

- (NSInteger)tableView:(UITableView *)tableView numberOfRowsInSection:(NSInteger)section {
    return (NSInteger)_apps.count;
}

- (CGFloat)tableView:(UITableView *)tableView heightForRowAtIndexPath:(NSIndexPath *)indexPath {
    return 92.0;
}

- (UITableViewCell *)tableView:(UITableView *)tableView cellForRowAtIndexPath:(NSIndexPath *)indexPath {
    UITableViewCell *cell = [tableView dequeueReusableCellWithIdentifier:kCellID];
    if (!cell) {
        cell = [[[UITableViewCell alloc] initWithStyle:UITableViewCellStyleDefault
                                       reuseIdentifier:kCellID] autorelease];
        cell.selectionStyle = UITableViewCellSelectionStyleNone;
        cell.backgroundColor = [UIColor clearColor];

        UIView *card = [[UIView alloc] initWithFrame:CGRectMake(10, 6, 300, 80)];
        card.tag = 100;
        card.layer.cornerRadius = 10.0;
        card.layer.masksToBounds = YES;
        card.backgroundColor = [UIColor whiteColor];
        [cell.contentView addSubview:card];
        [card release];

        // Заглушка-буква на случай, если иконка не загрузилась
        UILabel *letter = [[UILabel alloc] initWithFrame:CGRectMake(12, 12, 56, 56)];
        letter.tag = 101;
        letter.backgroundColor = [UIColor colorWithRed:0.13 green:0.42 blue:0.83 alpha:1.0];
        letter.textColor = [UIColor whiteColor];
        letter.font = [UIFont boldSystemFontOfSize:30];
        letter.textAlignment = NSTextAlignmentCenter;
        letter.layer.cornerRadius = 12.0;
        letter.layer.masksToBounds = YES;
        [card addSubview:letter];
        [letter release];

        UIImageView *icon = [[UIImageView alloc] initWithFrame:CGRectMake(12, 12, 56, 56)];
        icon.tag = 102;
        icon.layer.cornerRadius = 12.0;
        icon.clipsToBounds = YES;
        icon.backgroundColor = [UIColor clearColor];
        [card addSubview:icon];
        [icon release];

        UILabel *name = [[UILabel alloc] initWithFrame:CGRectMake(80, 10, 210, 20)];
        name.tag = 103;
        name.font = [UIFont boldSystemFontOfSize:16];
        name.textColor = [UIColor colorWithWhite:0.15 alpha:1.0];
        name.backgroundColor = [UIColor clearColor];
        [card addSubview:name];
        [name release];

        UILabel *meta = [[UILabel alloc] initWithFrame:CGRectMake(80, 31, 210, 16)];
        meta.tag = 104;
        meta.font = [UIFont systemFontOfSize:12];
        meta.textColor = [UIColor colorWithWhite:0.45 alpha:1.0];
        meta.backgroundColor = [UIColor clearColor];
        [card addSubview:meta];
        [meta release];

        UILabel *desc = [[UILabel alloc] initWithFrame:CGRectMake(80, 49, 210, 24)];
        desc.tag = 105;
        desc.font = [UIFont systemFontOfSize:12];
        desc.textColor = [UIColor colorWithWhite:0.4 alpha:1.0];
        desc.backgroundColor = [UIColor clearColor];
        desc.numberOfLines = 2;
        desc.lineBreakMode = NSLineBreakByWordWrapping;
        [card addSubview:desc];
        [desc release];

        // Метка «УСТАНОВЛЕНО»
        UILabel *inst = [[UILabel alloc] initWithFrame:CGRectMake(196, 52, 96, 22)];
        inst.tag = 106;
        inst.font = [UIFont boldSystemFontOfSize:11];
        inst.textColor = [UIColor colorWithRed:0.2 green:0.65 blue:0.3 alpha:1.0];
        inst.backgroundColor = [UIColor clearColor];
        inst.textAlignment = NSTextAlignmentRight;
        inst.hidden = YES;
        [card addSubview:inst];
        [inst release];
    }

    NSDictionary *app = [_apps objectAtIndex:indexPath.row];
    [self fillCard:cell withApp:app];
    return cell;
}

- (void)fillCard:(UITableViewCell *)cell withApp:(NSDictionary *)app {
    UIView *card = (UIView *)[cell.contentView viewWithTag:100];
    UILabel *letter = (UILabel *)[card viewWithTag:101];
    UIImageView *icon = (UIImageView *)[card viewWithTag:102];
    UILabel *name = (UILabel *)[card viewWithTag:103];
    UILabel *meta = (UILabel *)[card viewWithTag:104];
    UILabel *desc = (UILabel *)[card viewWithTag:105];
    UILabel *inst = (UILabel *)[card viewWithTag:106];

    NSString *appname = [app objectForKey:@"name"] ?: @"";
    name.text = appname;
    meta.text = [NSString stringWithFormat:@"%@ · %@",
                 [app objectForKey:@"version"] ?: @"1.0",
                 [app objectForKey:@"size"] ?: @"—"];

    NSString *d = [app objectForKey:@"desc"] ?: @"";
    desc.text = d;

    // Статус установки
    NSString *instVer = RSInstalledVersionForApp(app);
    if (instVer) {
        inst.text = @"УСТАНОВЛЕНО";
        inst.hidden = NO;
    } else {
        inst.hidden = YES;
    }

    // Заглушка-буква: всегда сбрасываем, иконка может прийти позже
    icon.image = nil;
    letter.hidden = NO;
    if (appname.length > 0) {
        letter.text = [[appname substringToIndex:1] uppercaseString];
    } else {
        letter.text = @"?";
    }

    // Иконка из каталога (с диагностикой в app.log)
    NSString *iconUrl = [app objectForKey:@"icon"];
    if (iconUrl && iconUrl.length > 5) {
        dispatch_async(dispatch_get_global_queue(DISPATCH_QUEUE_PRIORITY_DEFAULT, 0), ^{
            UIImage *img = [UIImage imageWithData:[NSData dataWithContentsOfURL:[NSURL URLWithString:iconUrl]]];
            RSLogLine([NSString stringWithFormat:@"иконка: %@ -> %@", iconUrl, img ? @"загрузилась" : @"НЕ загрузилась"]);
            if (img) {
                dispatch_async(dispatch_get_main_queue(), ^{
                    icon.image = img;
                    letter.hidden = YES;
                });
            }
        });
    }
}

- (void)tableView:(UITableView *)tableView didSelectRowAtIndexPath:(NSIndexPath *)indexPath {
    [tableView deselectRowAtIndexPath:indexPath animated:YES];

    NSDictionary *app = [_apps objectAtIndex:indexPath.row];
    RSAppDetailVC *vc = [[RSAppDetailVC alloc] initWithApp:app];
    [self.navigationController pushViewController:vc animated:YES];
    [vc release];
}

@end
