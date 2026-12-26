#import <UIKit/UIKit.h>
#import "IPAInstallOperation.h"

@interface IPAArchiveViewController : UIViewController <UITableViewDataSource, UITableViewDelegate, UISearchBarDelegate, UIAlertViewDelegate> {
    UITableView *_tableView;
    UISearchBar *_searchBar;
    UISegmentedControl *_modeControl;
    UILabel *_statusLabel;
    NSMutableArray *_groups;
    NSMutableArray *_queue;
    NSArray *_visibleGroups;
    IPAInstallOperation *_currentOperation;
    NSUInteger _installIndex;
    BOOL _installingQueue;
}
@end
