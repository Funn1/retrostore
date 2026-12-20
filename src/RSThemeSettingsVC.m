#import "RSThemeSettingsVC.h"
#import "RSTheme.h"

@implementation RSThemeSettingsVC

- (id)init {
    self = [super initWithStyle:UITableViewStyleGrouped];
    if (self) {
        self.title = @"Настройки";
    }
    return self;
}

- (void)viewDidLoad {
    [super viewDidLoad];
    self.tableView.backgroundView = nil;
    self.tableView.backgroundColor = [RSTheme pageBackground];

    [[NSNotificationCenter defaultCenter] addObserver:self
                                             selector:@selector(themeChanged:)
                                                 name:RSThemeChangedNotification
                                               object:nil];
}

- (void)themeChanged:(NSNotification *)n {
    self.tableView.backgroundColor = [RSTheme pageBackground];
    [self.tableView reloadData];
}

- (NSInteger)tableView:(UITableView *)tv numberOfRowsInSection:(NSInteger)s {
    return 2;
}

- (UITableViewCell *)tableView:(UITableView *)tv cellForRowAtIndexPath:(NSIndexPath *)ip {
    static NSString *id_ = @"ThemeCell";
    UITableViewCell *cell = [tv dequeueReusableCellWithIdentifier:id_];
    if (cell == nil) {
        cell = [[UITableViewCell alloc] initWithStyle:UITableViewCellStyleDefault reuseIdentifier:id_];
        cell.textLabel.font = [UIFont systemFontOfSize:17];
    }
    cell.textLabel.text = (ip.row == 0) ? @"Классика (iOS 6)" : @"Flat";
    cell.textLabel.textColor = [RSTheme primaryText];

    BOOL modern = [RSTheme isModern];
    BOOL selected = (ip.row == 0) ? !modern : modern;
    cell.accessoryType = selected ? UITableViewCellAccessoryCheckmark
                                  : UITableViewCellAccessoryNone;

    // tintColor у UITableViewCell появился только в iOS 7 — на iOS 6
    // прямой вызов ронял приложение (unrecognized selector).
    // Проверяем селектор: на iOS 6 пропускаем, на новых системах красим.
    if ([cell respondsToSelector:@selector(setTintColor:)]) {
        cell.tintColor = [RSTheme isModern] ? [RSTheme accentColor]
                                            : [UIColor colorWithRed:0.16 green:0.35 blue:0.72 alpha:1.0];
    }
    return cell;
}

- (void)tableView:(UITableView *)tv didSelectRowAtIndexPath:(NSIndexPath *)ip {
    [tv deselectRowAtIndexPath:ip animated:YES];
    BOOL newModern = (ip.row == 1);
    if (newModern == [RSTheme isModern]) return;

    [RSTheme setModern:newModern];
    [RSTheme applyAppearance];
    [[NSNotificationCenter defaultCenter] postNotificationName:RSThemeChangedNotification
                                                        object:nil];
    [tv reloadData];
}

- (void)dealloc {
    [[NSNotificationCenter defaultCenter] removeObserver:self];
    [super dealloc];
}

@end
