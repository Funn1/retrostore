#import "RSThemePickerVC.h"
#import "RSTheme.h"

// Экран выбора темы: две строки, у активной — галочка и синий цвет
@interface RSThemePickerVC () <UITableViewDelegate, UITableViewDataSource>
@end

@implementation RSThemePickerVC {
    UITableView *_table;
    NSArray *_titles;
    NSArray *_subs;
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
    [_titles release];
    [_subs release];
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

    [_titles release];
    _titles = [[NSArray arrayWithObjects:
                @"iOS 6 — классика",
                @"Flat — плоская",
                nil] retain];

    [_subs release];
    _subs = [[NSArray arrayWithObjects:
              @"Стиль iOS 6: градиенты, сталь, привычный вид",
              @"Плоские цвета и чистые линии без градиентов",
              nil] retain];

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
    return @"Полный вид новой темы (шапки, иконки) включится после перезапуска RetroStore.";
}

- (NSInteger)tableView:(UITableView *)tv numberOfRowsInSection:(NSInteger)s {
    return _titles.count;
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
    }

    BOOL selected = ((NSInteger)[RSTheme current] == ip.row);

    cell.backgroundColor = [UIColor whiteColor];
    cell.textLabel.text = [_titles objectAtIndex:ip.row];
    cell.textLabel.font = selected
        ? [UIFont boldSystemFontOfSize:17]
        : [UIFont systemFontOfSize:17];
    cell.textLabel.textColor = selected
        ? [RSTheme accentColor]
        : [RSTheme primaryText];
    cell.detailTextLabel.text = [_subs objectAtIndex:ip.row];
    cell.detailTextLabel.textColor = [RSTheme secondaryText];
    cell.accessoryType = selected
        ? UITableViewCellAccessoryCheckmark
        : UITableViewCellAccessoryNone;

    return cell;
}

- (void)tableView:(UITableView *)tv didSelectRowAtIndexPath:(NSIndexPath *)ip {
    [tv deselectRowAtIndexPath:ip animated:YES];

    NSInteger theme = (ip.row == 0) ? RSThemeKindClassic : RSThemeKindFlat;

    if ([RSTheme current] == theme) return; // уже выбрана

    [RSTheme setCurrent:theme];
    [RSTheme applyAppearance];

    // Списки перекрасятся сразу, шапки и иконки — после перезапуска
    [[NSNotificationCenter defaultCenter] postNotificationName:RSThemeChangedNotification object:nil];

    [_table reloadData];

    UIAlertView *al = [[UIAlertView alloc] initWithTitle:@"Тема изменена"
                                                 message:@"Фон обновится сразу. Полный вид новой темы включится после перезапуска RetroStore."
                                                delegate:nil
                                       cancelButtonTitle:@"Ок"
                                       otherButtonTitles:nil];
    [al show];
    [al release];
}

@end
