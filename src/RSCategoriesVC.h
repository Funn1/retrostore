#import <UIKit/UIKit.h>

@interface RSCategoriesVC : UIViewController <UITableViewDataSource, UITableViewDelegate>
- (id)initWithGroup:(NSString *)group;
@end
