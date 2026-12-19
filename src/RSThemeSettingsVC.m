#import "RSThemeSettingsVC.h"
#import "RSTheme.h"

// Экран «Настройки»: выбор темы оформления
@interface RSThemeSettingsVC () <UITableViewDelegate, UITableViewDataSource>
@end

@implementation RSThemeSettingsVC {
    UITableView *_table;
    NSArray *_titles;
}

- (id)init {
    self = [super init];
    if (self) {
        self.title = @"Настройки";
    }
    return self;
}

- (void)dealloc {
    [_table release];
    [_titles release];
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
                @"iOS 27 — современная",
                nil] retain];

    _table = [[UITableView alloc] initWithFrame:self.view.bounds style:UITableViewStylePlain];
    _table.delegate = self;
    _table.dataSource = self;
    _table.autoresizingMask = UIViewAutoresizingFlexibleWidth | UIViewAutoresizingFlexibleHeight;
    _table.backgroundColor = [RSTheme pageBackground];
    [self.view addSubview:_table];
    [_table release];
}

- (NSInteger)numberOfSectionsInTableView:(UITableView *)tv {
    return 1;
}

- (NSString *)tableView:(UITableView *)tv titleForHeaderInSection:(NSInteger)s {
    return @"Тема оформления";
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
        cell = [[UITableViewCell alloc] initWithStyle:UITableViewCellStyleDefault reuseIdentifier:id_];
    }

    cell.backgroundColor = [UIColor whiteColor];
    cell.textLabel.font = [UIFont systemFontOfSize:17];
    cell.textLabel.textColor = [RSTheme primaryText];
    cell.textLabel.text = [_titles objectAtIndex:ip.row];

    BOOL selected = ((NSInteger)[RSTheme current] == ip.row);
    cell.accessoryType = selected
        ? UITableViewCellAccessoryCheckmark
        : UITableViewCellAccessoryNone;

    return cell;
}

- (void)tableView:(UITableView *)tv didSelectRowAtIndexPath:(NSIndexPath *)ip {
    [tv deselectRowAtIndexPath:ip animated:YES];

    NSInteger theme = (ip.row == 0) ? RSThemeKindClassic : RSThemeKindModern;

    if ([RSTheme current] == theme) return; // уже выбрана

    [RSTheme setCurrent:theme];
    [RSTheme applyAppearance];

    // Списки обновят фон сразу, шапки и кнопки — после перезапуска RetroStore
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
