#import "IPAArchiveViewController.h"
#import "IPALocalization.h"

static NSString * const IPAReleasesURL = @"https://api.github.com/repos/nikitaroja/ios7-ipa-archive/releases?per_page=100";

@interface IPAArchiveViewController ()
- (void)loadArchive;
- (void)refreshVisibleGroups;
- (void)saveQueue;
- (void)installNextItem;
- (void)applyLanguage;
- (void)confirmClearQueue;
- (void)chooseLanguage;
@end

@implementation IPAArchiveViewController

- (void)viewDidLoad {
    [super viewDidLoad];
    self.view.backgroundColor = [UIColor colorWithWhite:0.96 alpha:1.0];
    _groups = [[NSMutableArray alloc] init];
    NSArray *savedQueue = [[NSUserDefaults standardUserDefaults] arrayForKey:@"IPAInstallQueue"];
    _queue = savedQueue ? [savedQueue mutableCopy] : [[NSMutableArray alloc] init];

    _modeControl = [[UISegmentedControl alloc] initWithItems:[NSArray arrayWithObjects:
        IPALocalizedString(@"ARCHIVE"), IPALocalizedString(@"QUEUE"), nil]];
    _modeControl.selectedSegmentIndex = 0;
    [_modeControl addTarget:self action:@selector(changeMode:) forControlEvents:UIControlEventValueChanged];
    self.navigationItem.titleView = _modeControl;
    _refreshButton = [[UIBarButtonItem alloc]
        initWithTitle:IPALocalizedString(@"REFRESH")
        style:UIBarButtonItemStylePlain target:self action:@selector(loadArchive)];
    self.navigationItem.leftBarButtonItem = _refreshButton;
    _installButton = [[UIBarButtonItem alloc]
        initWithTitle:IPALocalizedString(@"INSTALL_QUEUE")
        style:UIBarButtonItemStyleDone target:self action:@selector(confirmInstallQueue)];
    self.navigationItem.rightBarButtonItem = _installButton;

    _languageButton = [[UIBarButtonItem alloc]
        initWithTitle:IPALocalizedString(@"LANGUAGE")
        style:UIBarButtonItemStyleBordered target:self action:@selector(chooseLanguage)];
    UIBarButtonItem *spacer = [[[UIBarButtonItem alloc]
        initWithBarButtonSystemItem:UIBarButtonSystemItemFlexibleSpace target:nil action:nil] autorelease];
    _clearQueueButton = [[UIBarButtonItem alloc]
        initWithTitle:IPALocalizedString(@"CLEAR_QUEUE")
        style:UIBarButtonItemStyleBordered target:self action:@selector(confirmClearQueue)];
    self.toolbarItems = [NSArray arrayWithObjects:_languageButton, spacer, _clearQueueButton, nil];
    self.navigationController.toolbarHidden = NO;

    _searchBar = [[UISearchBar alloc] initWithFrame:CGRectMake(0, 0, self.view.bounds.size.width, 44)];
    _searchBar.delegate = self;
    _searchBar.placeholder = IPALocalizedString(@"SEARCH");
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

    [self applyLanguage];
    [self updateStatus];
    [self loadArchive];
}

- (void)viewDidLayoutSubviews {
    [super viewDidLayoutSubviews];
    CGRect searchFrame = _searchBar.frame;
    searchFrame.size.width = self.view.bounds.size.width;
    _searchBar.frame = searchFrame;
    CGRect statusFrame = _statusLabel.frame;
    statusFrame.size.width = self.view.bounds.size.width - 24;
    _statusLabel.frame = statusFrame;
}

- (void)applyLanguage {
    [_modeControl setTitle:IPALocalizedString(@"ARCHIVE") forSegmentAtIndex:0];
    [_modeControl setTitle:IPALocalizedString(@"QUEUE") forSegmentAtIndex:1];
    _refreshButton.title = IPALocalizedString(@"REFRESH");
    _installButton.title = IPALocalizedString(@"INSTALL_QUEUE");
    _languageButton.title = IPALocalizedString(@"LANGUAGE");
    _clearQueueButton.title = IPALocalizedString(@"CLEAR_QUEUE");
    _searchBar.placeholder = IPALocalizedString(@"SEARCH");
    [_tableView reloadData];
    if (_modeControl.selectedSegmentIndex == 1) {
        [self updateStatus];
    } else {
        _statusLabel.text = _groups.count ? @"" : IPALocalizedString(@"NO_APPS");
        [self refreshVisibleGroups];
    }
}

- (void)changeMode:(id)sender {
    _searchBar.text = @"";
    _searchBar.hidden = (_modeControl.selectedSegmentIndex == 1);
    _tableView.tableHeaderView = _searchBar.hidden ? nil : _searchBar;
    [_tableView reloadData];
    [self updateStatus];
}

- (void)loadArchive {
    _statusLabel.text = IPALocalizedString(@"LOADING");
    NSURLRequest *request = [NSURLRequest requestWithURL:[NSURL URLWithString:IPAReleasesURL]
                                             cachePolicy:NSURLRequestReloadIgnoringLocalCacheData
                                         timeoutInterval:45.0];
    [NSURLConnection sendAsynchronousRequest:request
                                       queue:[[[NSOperationQueue alloc] init] autorelease]
                           completionHandler:^(NSURLResponse *response, NSData *data, NSError *error) {
        if (error || [(NSHTTPURLResponse *)response statusCode] != 200) {
            dispatch_async(dispatch_get_main_queue(), ^{
                _statusLabel.text = IPALocalizedString(@"LOAD_FAILED");
            });
            return;
        }
        NSError *jsonError = nil;
        id releases = [NSJSONSerialization JSONObjectWithData:data options:0 error:&jsonError];
        if (jsonError || ![releases isKindOfClass:[NSArray class]]) {
            dispatch_async(dispatch_get_main_queue(), ^{
                _statusLabel.text = IPALocalizedString(@"LOAD_FAILED");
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
                NSString *minimumIOS = IPALocalizedString(@"NOT_SPECIFIED");
                NSString *version = IPALocalizedString(@"NOT_SPECIFIED");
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
            _statusLabel.text = _groups.count ? @"" : IPALocalizedString(@"NO_APPS");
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
        _statusLabel.text = [NSString stringWithFormat:IPALocalizedString(@"QUEUE_COUNT"), (unsigned long)_queue.count];
    } else if (_searchBar.text.length && !_visibleGroups.count) {
        _statusLabel.text = IPALocalizedString(@"NO_MATCHES");
    }
    _clearQueueButton.enabled = _queue.count > 0 && !_installingQueue;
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
        return IPALocalizedString(@"QUEUE");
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
    cell.detailTextLabel.text = [NSString stringWithFormat:IPALocalizedString(@"APP_DETAILS"),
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
    UIAlertView *alert = [[UIAlertView alloc] initWithTitle:IPALocalizedString(@"INSTALL_QUEUE")
        message:[NSString stringWithFormat:IPALocalizedString(@"INSTALL_CONFIRM"), (unsigned long)_queue.count]
        delegate:self cancelButtonTitle:IPALocalizedString(@"CANCEL")
        otherButtonTitles:IPALocalizedString(@"INSTALL"), nil];
    alert.tag = 42;
    [alert show];
    [alert release];
}

- (void)confirmClearQueue {
    if (!_queue.count || _installingQueue) {
        return;
    }
    UIAlertView *alert = [[UIAlertView alloc] initWithTitle:IPALocalizedString(@"CLEAR_QUEUE")
        message:IPALocalizedString(@"CLEAR_QUEUE_CONFIRM")
        delegate:self cancelButtonTitle:IPALocalizedString(@"CANCEL")
        otherButtonTitles:IPALocalizedString(@"CLEAR"), nil];
    alert.tag = 44;
    [alert show];
    [alert release];
}

- (void)chooseLanguage {
    UIAlertView *alert = [[UIAlertView alloc] initWithTitle:IPALocalizedString(@"LANGUAGE")
        message:nil delegate:self cancelButtonTitle:IPALocalizedString(@"CANCEL")
        otherButtonTitles:@"English", @"Русский", nil];
    alert.tag = 43;
    [alert show];
    [alert release];
}

- (void)alertView:(UIAlertView *)alertView clickedButtonAtIndex:(NSInteger)buttonIndex {
    if (alertView.tag == 43 && (buttonIndex == 1 || buttonIndex == 2)) {
        NSString *language = buttonIndex == 1 ? @"en" : @"ru";
        [[NSUserDefaults standardUserDefaults] setObject:language forKey:@"IPALanguage"];
        [[NSUserDefaults standardUserDefaults] synchronize];
        [self applyLanguage];
        return;
    }
    if (alertView.tag == 44 && buttonIndex == 1) {
        [_queue removeAllObjects];
        [self saveQueue];
        return;
    }
    if (alertView.tag == 42 && buttonIndex == 1) {
        _installIndex = 0;
        _installingQueue = YES;
        _tableView.userInteractionEnabled = NO;
        _modeControl.userInteractionEnabled = NO;
        _installButton.enabled = NO;
        _clearQueueButton.enabled = NO;
        [self installNextItem];
    }
}

- (void)installNextItem {
    if (_installIndex >= _queue.count) {
        _installingQueue = NO;
        _tableView.userInteractionEnabled = YES;
        _modeControl.userInteractionEnabled = YES;
        _installButton.enabled = YES;
        _statusLabel.text = IPALocalizedString(@"QUEUE_COMPLETE");
        [self updateStatus];
        return;
    }
    NSDictionary *item = [[_queue objectAtIndex:_installIndex] retain];
    _statusLabel.text = [NSString stringWithFormat:IPALocalizedString(@"INSTALLING_ITEM"),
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
                _modeControl.userInteractionEnabled = YES;
                _installButton.enabled = YES;
                [item release];
                [self updateStatus];
                UIAlertView *alert = [[UIAlertView alloc] initWithTitle:IPALocalizedString(@"INSTALL_FAILED")
                    message:message delegate:nil cancelButtonTitle:IPALocalizedString(@"OK") otherButtonTitles:nil];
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
    [_refreshButton release];
    [_installButton release];
    [_languageButton release];
    [_clearQueueButton release];
    [_groups release];
    [_queue release];
    [_visibleGroups release];
    [super dealloc];
}

@end
