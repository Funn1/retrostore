#import "RSLanguageVC.h"
#import "RSLang.h"
#import "RSTheme.h"
#import <stdlib.h>

@implementation RSLanguageVC {
    NSArray *_codes;
    NSArray *_titles;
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

    // Язык применяем только через перезапуск: на iOS 6 смена заголовков
    // на лету оставляет старую надпись под новой — получается наложение
    UIAlertView *a = [[UIAlertView alloc]
                      initWithTitle:RSSTR(@"Язык изменён", @"Language changed")
                      message:RSSTR(@"Язык применится при следующем запуске. Нажмите «Закрыть», чтобы выйти.",
                                    @"Restart RetroStore to apply the new language everywhere.")
                      delegate:self
                      cancelButtonTitle:RSSTR(@"Перезапустить", @"Restart")
                      otherButtonTitles:RSSTR(@"Позже", @"Later"), nil];
    a.tag = 5;
    [a show];
    [a release];
}

- (void)alertView:(UIAlertView *)alertView clickedButtonAtIndex:(NSInteger)buttonIndex {
    if (alertView.tag != 5) return;
    if (buttonIndex == 0) {
        // Чистый выход: iOS перезапустит приложение с новым языком при
        // следующем открытии. Никаких частичных обновлений интерфейса
        exit(0);
    }
}

@end
