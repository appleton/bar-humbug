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
static int run(BOOL restore) {
    NSString *path = [target stringByAppendingString:@".plist"];
    NSString *dir = [path stringByDeletingLastPathComponent];
    NSAlert *intro = [NSAlert new];
    NSString *action = restore ? @"Restore Warnings" : @"Hide Warnings";
    intro.messageText = restore ? @"Restore menu bar warnings?" : @"Hide menu bar warnings?";
    intro.informativeText = [NSString stringWithFormat:
        @"%@\n\nClick %@ to open the folder picker. Confirm Control Center’s Preferences folder "
        @"to apply the change. You can cancel before saving.",
        restore ? @"Bar Humbug will let macOS show the System & App Protection Override Live "
                  @"Activity or white icon again when apps use that access."
                : @"Bar Humbug will hide the System & App Protection Override Live Activity and "
                  @"white icon. Apps keep their permissions. Reopen Bar Humbug to restore the warnings.",
        action];
    [intro addButtonWithTitle:[action stringByAppendingString:@"…"]];
    [intro addButtonWithTitle:@"Cancel"];
    if ([intro runModal] != NSAlertFirstButtonReturn)
        return 1;

    NSOpenPanel *panel = [NSOpenPanel openPanel];
    panel.message = @"Select Control Center’s Preferences folder to update menu bar settings.";
    panel.prompt = action;
    panel.canChooseDirectories = YES;
    panel.canChooseFiles = NO;
    panel.canCreateDirectories = NO;
    panel.directoryURL = [NSURL fileURLWithPath:dir isDirectory:YES];
    if ([panel runModal] != NSModalResponseOK) {
        return 1;
    }
    if (![panel.URL.path.stringByStandardizingPath isEqual:dir.stringByStandardizingPath]) {
        return 9;
    }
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
int main() {
    @autoreleasepool {
        [NSApplication sharedApplication];
        [NSApp setActivationPolicy:NSApplicationActivationPolicyRegular];
        [NSApp finishLaunching];
        [NSApp activate];
        target = [NSHomeDirectory()
            stringByAppendingPathComponent:@"Library/Group "
                                           @"Containers/group.com.apple.controlcenter/Library/"
                                           @"Preferences/group.com.apple.controlcenter"];
        BOOL restore = warningsHidden();
        int result = run(restore);
        if (result == 1)
            return 0;
        if (!result && !setVisibility(restore))
            result = 8;
        NSAlert *alert = [NSAlert new];
        alert.messageText = result ? @"Couldn’t finish updating preferences" : @"Preferences saved";
        alert.informativeText =
            result
                ? [NSString stringWithFormat:
                                @"Error %d. %@", result,
                                result == 8
                                    ? @"The menu list was updated but a visibility setting failed."
                                : result == 7 ? @"Could not verify the menu list after writing."
                                              : @"No settings were changed. Check folder access "
                                                @"and the macOS version."]
                : (restore ? @"macOS can show warnings again when apps use this access."
                           : @"Reopen Bar Humbug to restore the warnings.");
        [alert runModal];
        return result;
    }
}
