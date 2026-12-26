#import <UIKit/UIKit.h>
#import "IPAInstallOperation.h"

@interface IPAArchiveViewController : UIViewController <UITableViewDataSource, UITableViewDelegate, UISearchBarDelegate, UIAlertViewDelegate> {
    UITableView *_tableView;
    UISearchBar *_searchBar;
    UISegmentedControl *_modeControl;
    UILabel *_statusLabel;
    UIBarButtonItem *_refreshButton;
    UIBarButtonItem *_installButton;
    UIBarButtonItem *_languageButton;
    UIBarButtonItem *_clearQueueButton;
    NSMutableArray *_groups;
    NSMutableArray *_queue;
    NSArray *_visibleGroups;
    IPAInstallOperation *_currentOperation;
    NSUInteger _installIndex;
    BOOL _installingQueue;
}
- (void)viewDidLayoutSubviews;
@end
