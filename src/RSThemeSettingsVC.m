#import "RSThemeSettingsVC.h"
#import "RSTheme.h"

@interface RSThemeSettingsVC () <UITableViewDataSource, UITableViewDelegate>
@end

@implementation RSThemeSettingsVC {
    UITableView *_table;
}

- (void)viewDidLoad {
    [super viewDidLoad];
    self.view.backgroundColor = [RSTheme pageBackground];

    _table = [[UITableView alloc] initWithFrame:self.view.bounds style:UITableViewStyleGrouped];
    _table.delegate = self;
    _table.dataSource = self;
    _table.autoresizingMask = UIViewAutoresizingFlexibleWidth | UIViewAutoresizingFlexibleHeight;
    _table.backgroundColor = [RSTheme pageBackground];
    [self.view addSubview:_table];
    [_table release];

    [[NSNotificationCenter defaultCenter] addObserver:self
                                             selector:@selector(themeChanged:)
                                                 name:RSThemeChangedNotification
                                               object:nil];
}

- (void)themeChanged:(NSNotification *)n {
    self.view.backgroundColor = [RSTheme pageBackground];
    _table.backgroundColor = [RSTheme pageBackground];
    [_table reloadData];
}

- (NSInteger)tableView:(UITableView *)tv numberOfRowsInSection:(NSInteger)s {
    return 2;
}

- (NSString *)titleForRow:(NSInteger)row {
    return row == 0 ? @"Классика (iOS 6)" : @"Flat";
}

- (UITableViewCell *)tableView:(UITableView *)tv cellForRowAtIndexPath:(NSIndexPath *)ip {
    static NSString *id_ = @"ThemeCell";
    UITableViewCell *cell = [tv dequeueReusableCellWithIdentifier:id_];
    if (cell == nil) {
        cell = [[UITableViewCell alloc] initWithStyle:UITableViewCellStyleDefault reuseIdentifier:id_];
        cell.textLabel.font = [UIFont systemFontOfSize:17];
    }
    cell.textLabel.text = [self titleForRow:ip.row];
    cell.textLabel.textColor = [RSTheme secondaryText];

    BOOL modern = [RSTheme isModern];
    BOOL selected = (ip.row == 0) ? !modern : modern;
    cell.accessoryType = selected ? UITableViewCellAccessoryCheckmark
                                  : UITableViewCellAccessoryNone;

    // Галочка перекрашивается вручную: appearance-прокси для неё на iOS 6 ненадёжен
    cell.tintColor = [RSTheme isModern] ? [RSTheme accentColor]
                                        : [UIColor colorWithRed:0.16 green:0.35 blue:0.72 alpha:1.0];
    return cell;
}

- (void)tableView:(UITableView *)tv didSelectRowAtIndexPath:(NSIndexPath *)ip {
    BOOL newModern = (ip.row == 1);
    BOOL oldModern = [RSTheme isModern];

    [tv deselectRowAtIndexPath:ip animated:YES];
    if (newModern == oldModern) return;

    [RSTheme setModern:newModern];
    [RSTheme applyAppearance];

    // Все живые экраны перекрашиваются по уведомлению
    [[NSNotificationCenter defaultCenter] postNotificationName:RSThemeChangedNotification
                                                        object:nil];
    [_table reloadData];
}

- (void)dealloc {
    [[NSNotificationCenter defaultCenter] removeObserver:self];
    [_table release];
    [super dealloc];
}

@end
