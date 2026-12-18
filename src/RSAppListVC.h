#import <UIKit/UIKit.h>

@interface RSAppListVC : UIViewController <UITableViewDataSource, UITableViewDelegate>
- (id)initWithCategory:(NSString *)category;
@end
