#import "LightControl.h"
#import "Transport.h"
#import <ServiceManagement/ServiceManagement.h>

@interface ExternalLight : NSObject <NSApplicationDelegate, NSMenuDelegate>
@property (nonatomic, strong) LightControl *light;
@property (nonatomic, strong) NSStatusItem *item;
@property (nonatomic, strong) NSMenuItem *toggle, *autoStart;
@end

@implementation ExternalLight

- (NSMenuItem *)add:(NSString *)name action:(SEL)action {
    NSMenuItem *item = [_item.menu addItemWithTitle:name action:action keyEquivalent:@""];
    item.target = self;
    return item;
}

- (void)applicationDidFinishLaunching:(NSNotification *)n {
    _light = [LightControl new];
    _item = [NSStatusBar.systemStatusBar statusItemWithLength:NSVariableStatusItemLength];
    _item.button.image = [NSImage imageWithSystemSymbolName:@"sun.max.fill"
                                   accessibilityDescription:@"外屏亮度"];
    _item.button.imagePosition = NSImageLeading;
    _item.button.font = [NSFont monospacedDigitSystemFontOfSize:12 weight:NSFontWeightMedium];
    _item.menu = [[NSMenu alloc] initWithTitle:@"外屏亮度"];
    _item.menu.delegate = self;
    NSMenuItem *card = [[NSMenuItem alloc] initWithTitle:@"亮度" action:NULL keyEquivalent:@""];
    card.view = _light.controls;
    [_item.menu addItem:card];
    [_item.menu addItem:NSMenuItem.separatorItem];
    _toggle = [self add:@"启用快捷键　⌃⌥↓ / ⌃⌥↑" action:@selector(toggleKeys:)];
    [self add:@"重新检测显示器" action:@selector(scan)];
    _autoStart = [self add:@"登录时启动" action:@selector(toggleLogin:)];
    [_item.menu addItem:NSMenuItem.separatorItem];
    [self add:@"退出外屏亮度" action:@selector(quit:)];
    __weak ExternalLight *weakSelf = self;
    _light.feedback = ^(NSString *value) {
        [weakSelf show:value];
    };
    _light.stateChanged = ^{
        [weakSelf refresh];
    };
    [_light enableKeys:![NSUserDefaults.standardUserDefaults boolForKey:@"DisableKeys"]];
    [_light rescan];
    [self refresh];
    [NSNotificationCenter.defaultCenter addObserver:self
                                           selector:@selector(wake:)
                                               name:NSApplicationDidChangeScreenParametersNotification
                                             object:nil];
    for (NSString *key in @[
             NSWorkspaceDidWakeNotification, NSWorkspaceScreensDidWakeNotification,
             NSWorkspaceSessionDidBecomeActiveNotification
         ])
        [NSWorkspace.sharedWorkspace.notificationCenter addObserver:self
                                                           selector:@selector(wake:)
                                                               name:key
                                                             object:nil];
    [self performSelector:@selector(retry) withObject:nil afterDelay:3.0];
}

- (void)show:(NSString *)value {
    [NSObject cancelPreviousPerformRequestsWithTarget:self selector:@selector(hide) object:nil];
    _item.button.title = [@" " stringByAppendingString:value];
    [self performSelector:@selector(hide) withObject:nil afterDelay:1.5];
}

- (void)hide {
    _item.button.title = @"";
}

- (void)wake:(NSNotification *)n {
    [NSObject cancelPreviousPerformRequestsWithTarget:self selector:@selector(scan) object:nil];
    [NSObject cancelPreviousPerformRequestsWithTarget:self selector:@selector(retry) object:nil];
    [self performSelector:@selector(scan) withObject:nil afterDelay:0.35];
    [self performSelector:@selector(retry) withObject:nil afterDelay:3.0];
    [self performSelector:@selector(retry) withObject:nil afterDelay:7.0];
}

- (void)retry {
    if (!_light.ready)
        [self scan];
}

- (void)scan {
    [_light rescan];
}

- (void)refresh {
    _item.button.toolTip = [@"外屏亮度 · " stringByAppendingString:_light.summary];
    _item.button.appearsDisabled = !_light.ready;
    _toggle.state = [NSUserDefaults.standardUserDefaults boolForKey:@"DisableKeys"]
                        ? NSControlStateValueOff
                        : NSControlStateValueOn;
    SMAppServiceStatus status = SMAppService.mainAppService.status;
    _autoStart.title =
        status == SMAppServiceStatusRequiresApproval ? @"在系统设置中允许登录时启动…" : @"登录时启动";
    _autoStart.state =
        status == SMAppServiceStatusEnabled ? NSControlStateValueOn : NSControlStateValueOff;
}

- (void)toggleKeys:(NSMenuItem *)sender {
    BOOL enable = sender.state == NSControlStateValueOff;
    [NSUserDefaults.standardUserDefaults setBool:!enable forKey:@"DisableKeys"];
    [_light enableKeys:enable];
    [self refresh];
}

- (void)toggleLogin:(id)sender {
    SMAppService *service = SMAppService.mainAppService;
    NSError *error = nil;
    if (service.status == SMAppServiceStatusRequiresApproval)
        [SMAppService openSystemSettingsLoginItems];
    else if (service.status == SMAppServiceStatusEnabled)
        [service unregisterAndReturnError:&error];
    else
        [service registerAndReturnError:&error];
    if (error)
        [[NSAlert alertWithError:error] runModal];
    [self refresh];
}

- (void)menuWillOpen:(NSMenu *)menu {
    [_light willOpen];
    [self refresh];
}

- (BOOL)applicationShouldHandleReopen:(NSApplication *)app hasVisibleWindows:(BOOL)flag {
    [_item.button performClick:nil];
    return NO;
}

- (void)quit:(id)sender {
    [NSApp terminate:nil];
}

- (void)applicationWillTerminate:(NSNotification *)notification {
    [NSObject cancelPreviousPerformRequestsWithTarget:self];
    [NSWorkspace.sharedWorkspace.notificationCenter removeObserver:self];
    [NSNotificationCenter.defaultCenter removeObserver:self];
    [_light stop];
}

@end

int main(int argc, const char **argv) {
    @autoreleasepool {
        if (argc == 2 && strcmp(argv[1], "--status") == 0) {
            for (NSScreen *s in NSScreen.screens) {
                NSString *uuid = screenIdentifier(s);
                if (!uuid)
                    continue;
                BrightnessReading b = readBrightness(uuid, 0);
                int other = 0;
                for (NSRunningApplication *app in [NSRunningApplication
                         runningApplicationsWithBundleIdentifier:NSBundle.mainBundle.bundleIdentifier]) {
                    if (app.processIdentifier != getpid() && !app.terminated)
                        other++;
                }
                printf("%s: %d/%d loginEnabled=%d otherInstances=%d\n", s.localizedName.UTF8String,
                       b.current, b.maximum,
                       SMAppService.mainAppService.status == SMAppServiceStatusEnabled, other);
                return !b.maximum;
            }
            return 2;
        }
        NSApplication *app = NSApplication.sharedApplication;
        [app setActivationPolicy:NSApplicationActivationPolicyAccessory];
        __attribute__((objc_precise_lifetime)) ExternalLight *delegate = [ExternalLight new];
        app.delegate = delegate;
        [app run];
        return 0;
    }
}
