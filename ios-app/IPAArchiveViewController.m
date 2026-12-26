#import "IPAArchiveViewController.h"

static NSString * const IPAReleasesURL = @"https://api.github.com/repos/nikitaroja/ios7-ipa-archive/releases?per_page=100";

@interface IPAArchiveViewController ()
- (void)loadArchive;
- (void)refreshVisibleGroups;
- (void)saveQueue;
- (void)installNextItem;
@end

@implementation IPAArchiveViewController

- (void)viewDidLoad {
    [super viewDidLoad];
    self.view.backgroundColor = [UIColor colorWithWhite:0.96 alpha:1.0];
    _groups = [[NSMutableArray alloc] init];
    NSArray *savedQueue = [[NSUserDefaults standardUserDefaults] arrayForKey:@"IPAInstallQueue"];
    _queue = savedQueue ? [savedQueue mutableCopy] : [[NSMutableArray alloc] init];

    _modeControl = [[UISegmentedControl alloc] initWithItems:[NSArray arrayWithObjects:
        NSLocalizedString(@"ARCHIVE", nil), NSLocalizedString(@"QUEUE", nil), nil]];
    _modeControl.selectedSegmentIndex = 0;
    [_modeControl addTarget:self action:@selector(changeMode:) forControlEvents:UIControlEventValueChanged];
    self.navigationItem.titleView = _modeControl;
    self.navigationItem.leftBarButtonItem = [[[UIBarButtonItem alloc]
        initWithTitle:NSLocalizedString(@"REFRESH", nil)
        style:UIBarButtonItemStylePlain target:self action:@selector(loadArchive)] autorelease];
    self.navigationItem.rightBarButtonItem = [[[UIBarButtonItem alloc]
        initWithTitle:NSLocalizedString(@"INSTALL_QUEUE", nil)
        style:UIBarButtonItemStyleDone target:self action:@selector(confirmInstallQueue)] autorelease];

    _searchBar = [[UISearchBar alloc] initWithFrame:CGRectMake(0, 0, self.view.bounds.size.width, 44)];
    _searchBar.delegate = self;
    _searchBar.placeholder = NSLocalizedString(@"SEARCH", nil);
    _searchBar.autocorrectionType = UITextAutocorrectionTypeNo;

    _statusLabel = [[UILabel alloc] initWithFrame:CGRectMake(12, 0, self.view.bounds.size.width - 24, 42)];
    _statusLabel.backgroundColor = [UIColor clearColor];
    _statusLabel.textColor = [UIColor colorWithWhite:0.35 alpha:1.0];
    _statusLabel.font = [UIFont systemFontOfSize:13];
    _statusLabel.textAlignment = UITextAlignmentCenter;

    _tableView = [[UITableView alloc] initWithFrame:self.view.bounds style:UITableViewStylePlain];
    _tableView.autoresizingMask = UIViewAutoresizingFlexibleWidth | UIViewAutoresizingFlexibleHeight;
    _tableView.dataSource = self;
    _tableView.delegate = self;
    _tableView.tableHeaderView = _searchBar;
    _tableView.tableFooterView = _statusLabel;
    [self.view addSubview:_tableView];

    [self updateStatus];
    [self loadArchive];
}

- (void)changeMode:(id)sender {
    _searchBar.text = @"";
    _searchBar.hidden = (_modeControl.selectedSegmentIndex == 1);
    _tableView.tableHeaderView = _searchBar.hidden ? nil : _searchBar;
    [_tableView reloadData];
    [self updateStatus];
}

- (void)loadArchive {
    _statusLabel.text = NSLocalizedString(@"LOADING", nil);
    NSURLRequest *request = [NSURLRequest requestWithURL:[NSURL URLWithString:IPAReleasesURL]
                                             cachePolicy:NSURLRequestReloadIgnoringLocalCacheData
                                         timeoutInterval:45.0];
    [NSURLConnection sendAsynchronousRequest:request
                                       queue:[[[NSOperationQueue alloc] init] autorelease]
                           completionHandler:^(NSURLResponse *response, NSData *data, NSError *error) {
        if (error || [(NSHTTPURLResponse *)response statusCode] != 200) {
            dispatch_async(dispatch_get_main_queue(), ^{
                _statusLabel.text = NSLocalizedString(@"LOAD_FAILED", nil);
            });
            return;
        }
        NSError *jsonError = nil;
        id releases = [NSJSONSerialization JSONObjectWithData:data options:0 error:&jsonError];
        if (jsonError || ![releases isKindOfClass:[NSArray class]]) {
            dispatch_async(dispatch_get_main_queue(), ^{
                _statusLabel.text = NSLocalizedString(@"LOAD_FAILED", nil);
            });
            return;
        }
        NSMutableArray *parsedGroups = [NSMutableArray array];
        for (NSDictionary *release in releases) {
            NSString *body = [release objectForKey:@"body"] ?: @"";
            NSArray *assets = [release objectForKey:@"assets"];
            for (NSDictionary *asset in assets) {
                NSString *fileName = [asset objectForKey:@"name"];
                NSString *url = [asset objectForKey:@"browser_download_url"];
                if (![fileName.lowercaseString hasSuffix:@".ipa"] ||
                    ![url hasPrefix:@"https://github.com/nikitaroja/ios7-ipa-archive/releases/download/"]) {
                    continue;
                }
                NSString *pattern = @"(?m)^\\s*#(.+?)\\s+minios-([^\\s]+)\\s+ver-([^\\s]+)\\s+name-(.*?)\\s*$";
                NSRegularExpression *regex = [NSRegularExpression regularExpressionWithPattern:pattern options:0 error:nil];
                NSArray *matches = [regex matchesInString:body options:0 range:NSMakeRange(0, body.length)];
                NSString *appName = [fileName stringByDeletingPathExtension];
                NSString *minimumIOS = NSLocalizedString(@"NOT_SPECIFIED", nil);
                NSString *version = NSLocalizedString(@"NOT_SPECIFIED", nil);
                for (NSTextCheckingResult *match in matches) {
                    NSString *matchedFile = [body substringWithRange:[match rangeAtIndex:1]];
                    if ([matchedFile isEqualToString:fileName]) {
                        minimumIOS = [body substringWithRange:[match rangeAtIndex:2]];
                        version = [body substringWithRange:[match rangeAtIndex:3]];
                        appName = [[body substringWithRange:[match rangeAtIndex:4]]
                            stringByTrimmingCharactersInSet:[NSCharacterSet whitespaceAndNewlineCharacterSet]];
                        break;
                    }
                }

                NSMutableDictionary *group = nil;
                for (NSMutableDictionary *candidate in parsedGroups) {
                    if ([[[candidate objectForKey:@"name"] lowercaseString] isEqualToString:[appName lowercaseString]]) {
                        group = candidate;
                        break;
                    }
                }
                if (!group) {
                    group = [NSMutableDictionary dictionaryWithObjectsAndKeys:appName, @"name",
                             [NSMutableArray array], @"items", nil];
                    [parsedGroups addObject:group];
                }
                NSDictionary *entry = [NSDictionary dictionaryWithObjectsAndKeys:
                    appName, @"name", fileName, @"fileName", url, @"url",
                    minimumIOS, @"minimumIOS", version, @"version", nil];
                [[group objectForKey:@"items"] addObject:entry];
            }
        }

        for (NSMutableDictionary *group in parsedGroups) {
            [[group objectForKey:@"items"] sortUsingComparator:^NSComparisonResult(NSDictionary *left, NSDictionary *right) {
                return [[left objectForKey:@"fileName"] localizedCaseInsensitiveCompare:[right objectForKey:@"fileName"]];
            }];
        }
        [parsedGroups sortUsingComparator:^NSComparisonResult(NSDictionary *left, NSDictionary *right) {
            return [[left objectForKey:@"name"] localizedCaseInsensitiveCompare:[right objectForKey:@"name"]];
        }];
        dispatch_async(dispatch_get_main_queue(), ^{
            [_groups setArray:parsedGroups];
            [self refreshVisibleGroups];
            _statusLabel.text = _groups.count ? @"" : NSLocalizedString(@"NO_APPS", nil);
        });
    }];
}

- (void)refreshVisibleGroups {
    NSString *query = [_searchBar.text stringByTrimmingCharactersInSet:[NSCharacterSet whitespaceAndNewlineCharacterSet]];
    if (!query.length || _modeControl.selectedSegmentIndex == 1) {
        [_visibleGroups release];
        _visibleGroups = [_groups copy];
        [_tableView reloadData];
        [self updateStatus];
        return;
    }
    NSMutableArray *filtered = [NSMutableArray array];
    for (NSDictionary *group in _groups) {
        NSString *name = [group objectForKey:@"name"];
        NSMutableArray *items = [NSMutableArray array];
        for (NSDictionary *item in [group objectForKey:@"items"]) {
            NSString *haystack = [[NSString stringWithFormat:@"%@ %@ %@ %@",
                name, [item objectForKey:@"fileName"], [item objectForKey:@"minimumIOS"], [item objectForKey:@"version"]] lowercaseString];
            if ([haystack rangeOfString:query.lowercaseString].location != NSNotFound) {
                [items addObject:item];
            }
        }
        if (items.count) {
            [filtered addObject:[NSDictionary dictionaryWithObjectsAndKeys:name, @"name", items, @"items", nil]];
        }
    }
    [_visibleGroups release];
    _visibleGroups = [filtered copy];
    [_tableView reloadData];
    [self updateStatus];
}

- (void)searchBar:(UISearchBar *)searchBar textDidChange:(NSString *)searchText {
    [self refreshVisibleGroups];
}

- (void)saveQueue {
    [[NSUserDefaults standardUserDefaults] setObject:_queue forKey:@"IPAInstallQueue"];
    [[NSUserDefaults standardUserDefaults] synchronize];
    [_tableView reloadData];
    [self updateStatus];
}

- (void)updateStatus {
    if (_modeControl.selectedSegmentIndex == 1) {
        _statusLabel.text = [NSString stringWithFormat:NSLocalizedString(@"QUEUE_COUNT", nil), (unsigned long)_queue.count];
    } else if (_searchBar.text.length && !_visibleGroups.count) {
        _statusLabel.text = NSLocalizedString(@"NO_MATCHES", nil);
    }
}

- (NSInteger)numberOfSectionsInTableView:(UITableView *)tableView {
    if (_modeControl.selectedSegmentIndex == 1) {
        return _queue.count ? 1 : 0;
    }
    return _visibleGroups.count;
}

- (NSInteger)tableView:(UITableView *)tableView numberOfRowsInSection:(NSInteger)section {
    if (_modeControl.selectedSegmentIndex == 1) {
        return _queue.count;
    }
    return [[[_visibleGroups objectAtIndex:section] objectForKey:@"items"] count];
}

- (NSString *)tableView:(UITableView *)tableView titleForHeaderInSection:(NSInteger)section {
    if (_modeControl.selectedSegmentIndex == 1) {
        return NSLocalizedString(@"QUEUE", nil);
    }
    return [[_visibleGroups objectAtIndex:section] objectForKey:@"name"];
}

- (UITableViewCell *)tableView:(UITableView *)tableView cellForRowAtIndexPath:(NSIndexPath *)indexPath {
    static NSString *cellID = @"IPAArchiveCell";
    UITableViewCell *cell = [tableView dequeueReusableCellWithIdentifier:cellID];
    if (!cell) {
        cell = [[[UITableViewCell alloc] initWithStyle:UITableViewCellStyleSubtitle reuseIdentifier:cellID] autorelease];
        cell.detailTextLabel.textColor = [UIColor colorWithWhite:0.4 alpha:1.0];
    }
    NSDictionary *item;
    BOOL queued = (_modeControl.selectedSegmentIndex == 1);
    if (queued) {
        item = [_queue objectAtIndex:indexPath.row];
    } else {
        item = [[[_visibleGroups objectAtIndex:indexPath.section] objectForKey:@"items"] objectAtIndex:indexPath.row];
    }
    cell.textLabel.text = [item objectForKey:@"fileName"];
    cell.detailTextLabel.text = [NSString stringWithFormat:NSLocalizedString(@"APP_DETAILS", nil),
        [item objectForKey:@"minimumIOS"], [item objectForKey:@"version"]];
    cell.accessoryType = queued ? UITableViewCellAccessoryDetailDisclosureButton : UITableViewCellAccessoryNone;
    return cell;
}

- (void)tableView:(UITableView *)tableView didSelectRowAtIndexPath:(NSIndexPath *)indexPath {
    [tableView deselectRowAtIndexPath:indexPath animated:YES];
    if (_modeControl.selectedSegmentIndex == 1) {
        [_queue removeObjectAtIndex:indexPath.row];
    } else {
        NSDictionary *item = [[[_visibleGroups objectAtIndex:indexPath.section] objectForKey:@"items"] objectAtIndex:indexPath.row];
        BOOL alreadyQueued = NO;
        for (NSDictionary *queuedItem in _queue) {
            if ([[queuedItem objectForKey:@"url"] isEqualToString:[item objectForKey:@"url"]]) {
                alreadyQueued = YES;
                break;
            }
        }
        if (!alreadyQueued) {
            [_queue addObject:item];
        }
    }
    [self saveQueue];
}

- (void)confirmInstallQueue {
    if (!_queue.count || _installingQueue) {
        return;
    }
    UIAlertView *alert = [[UIAlertView alloc] initWithTitle:NSLocalizedString(@"INSTALL_QUEUE", nil)
        message:[NSString stringWithFormat:NSLocalizedString(@"INSTALL_CONFIRM", nil), (unsigned long)_queue.count]
        delegate:self cancelButtonTitle:NSLocalizedString(@"CANCEL", nil)
        otherButtonTitles:NSLocalizedString(@"INSTALL", nil), nil];
    alert.tag = 42;
    [alert show];
    [alert release];
}

- (void)alertView:(UIAlertView *)alertView clickedButtonAtIndex:(NSInteger)buttonIndex {
    if (alertView.tag == 42 && buttonIndex == 1) {
        _installIndex = 0;
        _installingQueue = YES;
        _tableView.userInteractionEnabled = NO;
        self.navigationItem.rightBarButtonItem.enabled = NO;
        [self installNextItem];
    }
}

- (void)installNextItem {
    if (_installIndex >= _queue.count) {
        _installingQueue = NO;
        _tableView.userInteractionEnabled = YES;
        self.navigationItem.rightBarButtonItem.enabled = YES;
        _statusLabel.text = NSLocalizedString(@"QUEUE_COMPLETE", nil);
        return;
    }
    NSDictionary *item = [[_queue objectAtIndex:_installIndex] retain];
    _statusLabel.text = [NSString stringWithFormat:NSLocalizedString(@"INSTALLING_ITEM", nil),
        [item objectForKey:@"fileName"]];
    _currentOperation = [[IPAInstallOperation alloc]
        initWithURL:[NSURL URLWithString:[item objectForKey:@"url"]]
        fileName:[item objectForKey:@"fileName"]
        completion:^(BOOL success, NSString *message) {
            [_currentOperation release];
            _currentOperation = nil;
            if (!success) {
                _installingQueue = NO;
                _tableView.userInteractionEnabled = YES;
                self.navigationItem.rightBarButtonItem.enabled = YES;
                [item release];
                UIAlertView *alert = [[UIAlertView alloc] initWithTitle:NSLocalizedString(@"INSTALL_FAILED", nil)
                    message:message delegate:nil cancelButtonTitle:NSLocalizedString(@"OK", nil) otherButtonTitles:nil];
                [alert show];
                [alert release];
                return;
            }
            [_queue removeObjectAtIndex:_installIndex];
            [self saveQueue];
            _installIndex = 0;
            [item release];
            [self installNextItem];
        }];
    [_currentOperation start];
}

- (void)dealloc {
    [_currentOperation release];
    [_tableView release];
    [_searchBar release];
    [_modeControl release];
    [_statusLabel release];
    [_groups release];
    [_queue release];
    [_visibleGroups release];
    [super dealloc];
}

@end
