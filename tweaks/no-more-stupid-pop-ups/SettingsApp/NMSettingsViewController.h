#import <UIKit/UIKit.h>

@interface NMSettingsViewController : UITableViewController <UISearchBarDelegate> {
    NSArray *_allApplications;
    NSArray *_visibleApplications;
    NSMutableSet *_blockedBundleIdentifiers;
    UISearchBar *_searchBar;
}
@end
