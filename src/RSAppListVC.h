#import <UIKit/UIKit.h>

@interface RSAppListVC : UIViewController <UITableViewDataSource, UITableViewDelegate>
- (id)initWithTitle:(NSString *)title apps:(NSArray *)apps;
@end
