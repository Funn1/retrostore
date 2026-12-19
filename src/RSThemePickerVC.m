#import "RSThemePickerVC.h"
#import "RSTheme.h"

// Экран выбора темы: список берётся из RSTheme, у активной — галочка
@interface RSThemePickerVC () <UITableViewDelegate, UITableViewDataSource>
@end

@implementation RSThemePickerVC {
    UITableView *_table;
}

- (id)init {
    self = [super init];
    if (self) {
        self.title = @"Темы";
    }
    return self;
}

- (void)dealloc {
    [_table release];
    [super dealloc];
}

- (void)loadView {
    UIView *v = [[UIView alloc] initWithFrame:CGRectMake(0, 0, 320, 480)];
    v.autoresizingMask = UIViewAutoresizingFlexibleWidth | UIViewAutoresizingFlexibleHeight;
    v.backgroundColor = [RSTheme pageBackground];
    self.view = v;
    [v release];
}

- (void)viewDidLoad {
    [super viewDidLoad];

    _table = [[UITableView alloc] initWithFrame:self.view.bounds style:UITableViewStyleGrouped];
    _table.delegate = self;
    _table.dataSource = self;
    _table.autoresizingMask = UIViewAutoresizingFlexibleWidth | UIViewAutoresizingFlexibleHeight;
    _table.backgroundColor = [RSTheme pageBackground];
    [self.view addSubview:_table];
    [_table release];
}

- (void)viewWillAppear:(BOOL)animated {
    [super viewWillAppear:animated];
    // Перекрашиваемся, если тему поменяли, пока экран не был виден
    self.view.backgroundColor = [RSTheme pageBackground];
    _table.backgroundColor = [RSTheme pageBackground];
    [_table reloadData];
}

- (NSInteger)numberOfSectionsInTableView:(UITableView *)tv {
    return 1;
}

- (NSString *)tableView:(UITableView *)tv titleForHeaderInSection:(NSInteger)s {
    return @"Выберите тему";
}

- (NSString *)tableView:(UITableView *)tv titleForFooterInSection:(NSInteger)s {
    return @"Тема применяется сразу: фон, шапки и иконки обновляются без перезапуска.";
}

- (NSInteger)tableView:(UITableView *)tv numberOfRowsInSection:(NSInteger)s {
    return [RSTheme themeCount];
}

- (CGFloat)tableView:(UITableView *)tv heightForRowAtIndexPath:(NSIndexPath *)ip {
    return 52.0;
}

- (UITableViewCell *)tableView:(UITableView *)tv cellForRowAtIndexPath:(NSIndexPath *)ip {
    static NSString *id_ = @"ThemeCell";
    UITableViewCell *cell = [tv dequeueReusableCellWithIdentifier:id_];
    if (cell == nil) {
        cell = [[UITableViewCell alloc] initWithStyle:UITableViewCellStyleValue1 reuseIdentifier:id_];
        cell.selectionStyle = UITableViewCellSelectionStyleGray;
        cell.detailTextLabel.font = [UIFont systemFontOfSize:12];

        // Цветной образец темы
        UIView *swatch = [[UIView alloc] initWithFrame:CGRectMake(10, 12, 28, 28)];
        swatch.tag = 10;
        swatch.layer.cornerRadius = 7.0;
        swatch.layer.masksToBounds = YES;
        swatch.layer.borderColor = [[UIColor colorWithWhite:0.78 alpha:1.0] CGColor];
        swatch.layer.borderWidth = 1.0;
        [cell.contentView addSubview:swatch];
        [swatch release];
    }

    BOOL selected = ([RSTheme current] == ip.row);

    cell.backgroundColor = [RSTheme pageBackground];
    cell.textLabel.text = [RSTheme themeNameAtIndex:ip.row];
    cell.textLabel.font = selected
        ? [UIFont boldSystemFontOfSize:17]
        : [UIFont systemFontOfSize:17];
    cell.textLabel.textColor = selected
        ? [RSTheme accentColor]
        : [RSTheme primaryText];

    // Краткое описание темы
    NSString *sub = nil;
    switch (ip.row) {
        case RSThemeKindClassic:  sub = @"Градиенты и сталь iOS 6";      break;
        case RSThemeKindFlat:     sub = @"Плоский голубой";              break;
        case RSThemeKindMint:     sub = @"Светлая мятная";               break;
        case RSThemeKindLavender: sub = @"Сиреневые тона";               break;
        case RSThemeKindGarnet:   sub = @"Тёмно-красный акцент";         break;
        default:                  sub = @"";                             break;
    }
    cell.detailTextLabel.text = sub;
    cell.detailTextLabel.textColor = [RSTheme secondaryText];

    UIView *swatch = (UIView *)[cell viewWithTag:10];
    swatch.backgroundColor = [RSTheme accentColorAtIndex:ip.row];

    cell.accessoryType = selected
        ? UITableViewCellAccessoryCheckmark
        : UITableViewCellAccessoryNone;

    return cell;
}

- (void)tableView:(UITableView *)tv didSelectRowAtIndexPath:(NSIndexPath *)ip {
    [tv deselectRowAtIndexPath:ip animated:YES];

    if ([RSTheme current] == ip.row) return; // уже выбрана

    [RSTheme setCurrent:ip.row];
    [RSTheme applyAppearance];

    // Перекрашиваем всё сразу: фон, шапки, иконки вкладок и кнопок
    [[NSNotificationCenter defaultCenter] postNotificationName:RSThemeChangedNotification object:nil];

    [_table reloadData];
}

@end
