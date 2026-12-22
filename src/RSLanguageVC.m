#import "RSLanguageVC.h"
#import "RSLang.h"
#import "RSTheme.h"

@implementation RSLanguageVC {
    NSArray *_codes;    // @"ru", @"en"
    NSArray *_titles;   // подписи строк
}

- (id)init {
    self = [super initWithStyle:UITableViewStyleGrouped];
    if (self) {
        self.title = RSSTR(@"Язык", @"Language");
    }
    return self;
}

- (void)dealloc {
    [_codes release];
    [_titles release];
    [super dealloc];
}

- (void)viewDidLoad {
    [super viewDidLoad];
    self.tableView.backgroundView = nil;
    self.tableView.backgroundColor = [RSTheme pageBackground];

    _codes = [[NSArray arrayWithObjects:@"ru", @"en", nil] retain];
    [self refreshTitles];
}

- (void)refreshTitles {
    [_titles release];
    _titles = [[NSArray arrayWithObjects:
                RSSTR(@"Русский", @"Русский"),
                RSSTR(@"Английский", @"English"), nil] retain];
}

- (void)viewWillAppear:(BOOL)animated {
    [super viewWillAppear:animated];
    self.title = RSSTR(@"Язык", @"Language");
    [self.tableView reloadData];
}

- (NSInteger)tableView:(UITableView *)tv numberOfRowsInSection:(NSInteger)s {
    return _codes.count;
}

- (UITableViewCell *)tableView:(UITableView *)tv cellForRowAtIndexPath:(NSIndexPath *)ip {
    static NSString *id_ = @"LangCell";
    UITableViewCell *cell = [tv dequeueReusableCellWithIdentifier:id_];
    if (cell == nil) {
        cell = [[UITableViewCell alloc] initWithStyle:UITableViewCellStyleDefault reuseIdentifier:id_];
        cell.textLabel.font = [UIFont systemFontOfSize:17];
    }

    cell.textLabel.text = [_titles objectAtIndex:ip.row];
    cell.textLabel.textColor = [RSTheme primaryText];
    cell.backgroundColor = [RSTheme cellBackground];

    NSString *cur = RSLangCurrent();
    NSString *code = [_codes objectAtIndex:ip.row];
    cell.accessoryType = [code isEqualToString:cur]
        ? UITableViewCellAccessoryCheckmark
        : UITableViewCellAccessoryNone;

    if ([cell respondsToSelector:@selector(setTintColor:)]) {
        cell.tintColor = [RSTheme isModern] ? [RSTheme accentColor]
                                            : [UIColor colorWithRed:0.16 green:0.35 blue:0.72 alpha:1.0];
    }
    return cell;
}

- (void)tableView:(UITableView *)tv didSelectRowAtIndexPath:(NSIndexPath *)ip {
    [tv deselectRowAtIndexPath:ip animated:YES];

    NSString *code = [_codes objectAtIndex:ip.row];
    if ([code isEqualToString:RSLangCurrent()]) return;

    RSLangSet(code);

    // Заголовок и подписи строк пересобираем под новый язык
    self.title = RSSTR(@"Язык", @"Language");
    [self refreshTitles];
    [tv reloadData];

    // Кто слушает — обновится сразу; остальное возьмёт язык при пересоздании
    [[NSNotificationCenter defaultCenter]
     postNotificationName:RSLanguageChangedNotification object:nil];
}

@end
