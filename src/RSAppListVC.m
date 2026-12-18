#import "RSAppListVC.h"
#import "RSDataStore.h"
#import "RSAppDetailVC.h"

@implementation RSAppListVC {
    NSString *_category;
    NSArray *_apps;
    UITableView *_table;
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
    [super dealloc];
}

- (void)viewDidLoad {
    [super viewDidLoad];
    self.view.backgroundColor = [UIColor colorWithRed:0.93 green:0.94 blue:0.96 alpha:1.0];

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
    [cell.contentView addSubview:card];
    [card release];

    UIImageView *icon = [[UIImageView alloc] initWithFrame:CGRectMake(44, 8, 56, 56)];
    icon.tag = 1;
    icon.layer.cornerRadius = 12.0;
    icon.clipsToBounds = YES;
    [card addSubview:icon];
    [icon release];

    UILabel *name = [[UILabel alloc] initWithFrame:CGRectMake(4, 66, 137, 16)];
    name.tag = 2;
    name.font = [UIFont boldSystemFontOfSize:13];
    name.textAlignment = NSTextAlignmentCenter;
    name.backgroundColor = [UIColor clearColor];
    [card addSubview:name];
    [name release];

    UILabel *meta = [[UILabel alloc] initWithFrame:CGRectMake(4, 82, 137, 14)];
    meta.tag = 3;
    meta.font = [UIFont systemFontOfSize:11];
    meta.textColor = [UIColor grayColor];
    meta.textAlignment = NSTextAlignmentCenter;
    meta.backgroundColor = [UIColor clearColor];
    [card addSubview:meta];
    [meta release];

    UIButton *btn = [UIButton buttonWithType:UIButtonTypeRoundedRect];
    btn.frame = card.bounds;
    btn.tag = 200 + col;
    btn.backgroundColor = [UIColor clearColor];
    [card addSubview:btn];
}

- (void)fillCard:(UIView *)card col:(int)col withApp:(NSDictionary *)app index:(int)index {
    UIImageView *icon = (UIImageView *)[card viewWithTag:1];
    UILabel *name = (UILabel *)[card viewWithTag:2];
    UILabel *meta = (UILabel *)[card viewWithTag:3];

    name.text = [app objectForKey:@"name"];
    meta.text = [app objectForKey:@"category"];
    icon.image = nil;

    NSString *iconURL = [app objectForKey:@"icon"];
    if (iconURL && iconURL.length > 5) {
        dispatch_async(dispatch_get_global_queue(DISPATCH_QUEUE_PRIORITY_DEFAULT, 0), ^{
            UIImage *img = [UIImage imageWithData:[NSData dataWithContentsOfURL:[NSURL URLWithString:iconURL]]];
            if (img) dispatch_async(dispatch_get_main_queue(), ^{ icon.image = img; });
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
