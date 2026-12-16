#import <Cocoa/Cocoa.h>
#import <sys/stat.h>
static NSString *target;
static NSString *const agent = @"com.apple.accessibility.AXVisualSupportAgent";
static NSString *const live = @"com.apple.liveactivitiesd";
static NSString *const visible = @"NSStatusItem VisibleCC Item-0";
static NSString *const records = @"AppAuthorizationRecords";

// The folder grant is only available after the picker, so read the two visibility flags first.
static BOOL warningsHidden(void) {
    id icon = CFBridgingRelease(CFPreferencesCopyValue((__bridge CFStringRef)visible,
        (__bridge CFStringRef)agent, kCFPreferencesCurrentUser, kCFPreferencesCurrentHost));
    id apps = CFBridgingRelease(CFPreferencesCopyValue((__bridge CFStringRef)records,
        (__bridge CFStringRef)live, kCFPreferencesCurrentUser, kCFPreferencesAnyHost));
    return [icon isEqual:@NO] && [apps isKindOfClass:NSDictionary.class] && [apps[agent] isEqual:@0];
}

static BOOL setVisibility(BOOL show) {
    NSArray *commands = @[
        @[@"-currentHost", @"write", agent, visible, @"-bool", show ? @"true" : @"false"],
        @[@"write", live, records, @"-dict-add", agent, @"-int", show ? @"1" : @"0"]
    ];
    for (NSArray *args in commands) {
        NSTask *task = [NSTask new];
        task.executableURL = [NSURL fileURLWithPath:@"/usr/bin/defaults"];
        task.arguments = args;
        if (![task launchAndReturnError:NULL])
            return NO;
        [task waitUntilExit];
        if (task.terminationStatus)
            return NO;
    }
    return YES;
}

static NSString *const field = @"trackedApplications";
static NSData *readPref(void) {
    return CFBridgingRelease(
        CFPreferencesCopyValue((__bridge CFStringRef)field, (__bridge CFStringRef)target,
                               kCFPreferencesCurrentUser, kCFPreferencesAnyHost));
}
static NSArray *decode(NSData *d) {
    if (![d isKindOfClass:NSData.class])
        return nil;
    id a = [NSPropertyListSerialization propertyListWithData:d options:0 format:nil error:NULL];
    return [a isKindOfClass:NSArray.class] && [a count] % 2 == 0 ? a : nil;
}
static int updateMenu(BOOL restore) {
    NSString *path = [target stringByAppendingString:@".plist"];
    NSData *raw = readPref();
    NSArray *a = decode(raw);
    NSDictionary *disk = [NSDictionary dictionaryWithContentsOfFile:path];
    if (!a || ![disk[field] isEqual:raw])
        return 2;
    NSDictionary *key = @{@"bundle" : @{@"_0" : agent}};
    NSMutableArray *updated = [a mutableCopy];
    BOOL found = NO;
    for (NSUInteger i = 0; i < a.count; i += 2) {
        if (![a[i] isKindOfClass:NSDictionary.class] ||
            ![a[i + 1] isKindOfClass:NSDictionary.class])
            return 3;
        if ([a[i] isEqual:key]) {
            if (found)
                return 3;
            found = YES;
            NSMutableDictionary *record = [a[i + 1] mutableCopy];
            record[@"isAllowed"] = @(restore);
            updated[i + 1] = record;
        }
    }
    if (!found && !restore) {
        [updated insertObject:key atIndex:0];
        [updated insertObject:@{
            @"location" : key,
            @"menuItemLocations" : @[ key ],
            @"isAllowed" : @NO
        }
                      atIndex:1];
    }
    if ([a isEqual:updated]) {
        return 0;
    }
    NSData *encoded =
        [NSPropertyListSerialization dataWithPropertyList:updated
                                                   format:NSPropertyListBinaryFormat_v1_0
                                                  options:0
                                                    error:NULL];
    if (![decode(encoded) isEqual:updated])
        return 4;
    NSString *base = [NSHomeDirectory()
        stringByAppendingPathComponent:@"Library/Application Support/Bar Humbug"];
    if (![NSFileManager.defaultManager createDirectoryAtPath:base
                                 withIntermediateDirectories:YES
                                                  attributes:@{
                                                      NSFilePosixPermissions : @0700
                                                  }
                                                       error:NULL])
        return 5;
    NSString *backup = [base
        stringByAppendingPathComponent:[NSUUID.UUID.UUIDString stringByAppendingString:@".plist"]];
    umask(077);
    if (![raw writeToFile:backup options:NSDataWritingWithoutOverwriting error:NULL])
        return 5;
    if (![raw isEqual:readPref()])
        return 6;
    CFStringRef dom = (__bridge CFStringRef)target;
    CFPreferencesSetValue((__bridge CFStringRef)field, (__bridge CFDataRef)encoded, dom,
                          kCFPreferencesCurrentUser, kCFPreferencesAnyHost);
    BOOL ok = CFPreferencesSynchronize(dom, kCFPreferencesCurrentUser, kCFPreferencesAnyHost);
    if (!ok || ![decode(readPref()) isEqual:updated] ||
        ![decode([NSDictionary dictionaryWithContentsOfFile:path][field]) isEqual:updated])
        return 7;
    return 0;
}

// AppKit lays out the accessory above the actions. Keep its spacing but put it last.
@interface CreditsAlert : NSAlert
@end

@implementation CreditsAlert
- (void)layout {
    [super layout];
    NSView *content = self.window.contentView;
    NSView *footer = self.accessoryView.superview;
    NSView *buttons = self.buttons.lastObject.superview;
    [content layoutSubtreeIfNeeded];
    if (footer.superview != content || buttons.superview != content)
        return;
    for (NSLayoutConstraint *gap in content.constraints) {
        if (gap.firstItem == buttons && gap.firstAttribute == NSLayoutAttributeTop &&
            gap.secondItem == footer && gap.secondAttribute == NSLayoutAttributeBottom) {
            gap.active = NO;
            NSRect frame = footer.frame;
            frame.origin.y = NSMinY(buttons.frame);
            footer.frame = frame;
            [buttons.bottomAnchor constraintEqualToAnchor:footer.topAnchor constant:-gap.constant].active = YES;
            break;
        }
    }
}
@end

@interface WarningPanel : NSObject <NSApplicationDelegate>
@property(nonatomic, strong) NSAlert *intro;
@property(nonatomic) BOOL hidden;
@end

@implementation WarningPanel
- (void)refresh {
    self.intro.messageText = self.hidden
        ? @"I am as light as a feather, I am as happy as an angel, I am as merry as a schoolboy"
        : @"Bar! Humbug!";
    self.intro.informativeText = self.hidden
        ? @"Click to re-enable the System & App Protection Override Live Activity in your menu bar.\n\n"
          @"Clicking will open a folder picker, click “Restore Warnings” to show."
        : @"Click to hide the System & App Protection Override Live Activity from your menu bar.\n\n"
          @"Clicking will open a folder picker, click “Hide Warnings” to hide.";
    NSButton *button = self.intro.buttons.firstObject;
    button.title = self.hidden ? @"Restore Warnings…" : @"Hide Warnings…";
    [self.intro layout];
    button.target = self;
    button.action = @selector(toggle:);
}

- (void)toggle:(id)sender {
    NSString *dir = [target stringByDeletingLastPathComponent];
    NSOpenPanel *panel = [NSOpenPanel openPanel];
    panel.message = @"Select Control Center’s Preferences folder to update menu bar settings.";
    panel.prompt = self.hidden ? @"Restore Warnings" : @"Hide Warnings";
    panel.canChooseDirectories = YES;
    panel.canChooseFiles = NO;
    panel.canCreateDirectories = NO;
    panel.directoryURL = [NSURL fileURLWithPath:dir isDirectory:YES];
    if ([panel runModal] == NSModalResponseOK)
        [self applyFolder:panel.URL];

    // Let AppKit finish dismissing the picker before reclaiming keyboard focus.
    dispatch_async(dispatch_get_main_queue(), ^{
        [NSApp activate];
        [self.intro.window makeKeyAndOrderFront:nil];
        [self.intro.window makeFirstResponder:self.intro.buttons.firstObject];
    });
}

- (void)applyFolder:(NSURL *)folder {
    NSString *dir = [target stringByDeletingLastPathComponent];
    BOOL correctFolder = [folder.path.stringByStandardizingPath isEqual:dir.stringByStandardizingPath];
    int result = correctFolder ? updateMenu(self.hidden) : 9;
    if (!result && !setVisibility(self.hidden))
        result = 8;
    if (!result) {
        self.hidden = !self.hidden;
        [self refresh];
        return;
    }

    NSAlert *error = [NSAlert new];
    error.messageText = @"Couldn’t finish updating preferences";
    error.informativeText = [NSString stringWithFormat:@"Error %d. %@", result,
        result == 8 ? @"The menu list was updated but a visibility setting failed."
        : result == 7 ? @"Could not verify the menu list after writing."
        : @"No settings were changed. Check the selected folder and try again."];
    [error runModal];
}

- (NSView *)credits {
    NSString *text = @"By Andy Appleton";
    NSMutableAttributedString *line = [[NSMutableAttributedString alloc]
        initWithString:text attributes:@{NSFontAttributeName: [NSFont systemFontOfSize:11],
                                         NSForegroundColorAttributeName: NSColor.secondaryLabelColor}];
    [line addAttribute:NSLinkAttributeName value:[NSURL URLWithString:@"https://x.com/appltn"]
                 range:[text rangeOfString:@"Andy Appleton"]];
    NSTextField *label = [NSTextField labelWithAttributedString:line];
    label.allowsEditingTextAttributes = YES;
    label.selectable = YES;
    [label sizeToFit];
    return label;
}

- (void)openProject:(id)sender {
    [NSWorkspace.sharedWorkspace openURL:[NSURL URLWithString:@"https://github.com/appleton/bar-humbug"]];
}

- (void)applicationDidFinishLaunching:(NSNotification *)notification {
    self.hidden = warningsHidden();
    self.intro = [CreditsAlert new];
    self.intro.icon = [NSWorkspace.sharedWorkspace iconForFile:NSBundle.mainBundle.bundlePath];
    self.intro.accessoryView = [self credits];
    [self.intro addButtonWithTitle:@"Restore Warnings…"];
    [self refresh];
    // Keep the main alert nonmodal so AppKit leaves menu commands enabled.
    [self.intro.window center];
    [self.intro.window makeKeyAndOrderFront:nil];
    [NSApp activate];
}
@end

int main() {
    @autoreleasepool {
        [NSApplication sharedApplication];
        [NSApp setActivationPolicy:NSApplicationActivationPolicyRegular];
        NSProcessInfo.processInfo.processName = @"Bar Humbug";
        __attribute__((objc_precise_lifetime)) WarningPanel *panel = [WarningPanel new];
        NSApp.delegate = panel;
        NSMenu *menu = [NSMenu new];
        NSMenu *appMenu = [[NSMenu alloc] initWithTitle:@"Bar Humbug"];
        [menu addItemWithTitle:@"Bar Humbug" action:NULL keyEquivalent:@""].submenu = appMenu;
        [appMenu addItemWithTitle:@"Open Project on GitHub" action:@selector(openProject:) keyEquivalent:@""].target = panel;
        [appMenu addItem:NSMenuItem.separatorItem];
        [appMenu addItemWithTitle:@"Quit Bar Humbug" action:@selector(terminate:) keyEquivalent:@"q"].target = NSApp;
        NSApp.mainMenu = menu;
        target = [NSHomeDirectory()
            stringByAppendingPathComponent:@"Library/Group "
                                           @"Containers/group.com.apple.controlcenter/Library/"
                                           @"Preferences/group.com.apple.controlcenter"];
        [NSApp run];
        return 0;
    }
}
