#import <Carbon/Carbon.h>
#import "LightControl.h"
#import "Transport.h"

static void waitFor(double t) {
    NSDate *limit = [NSDate dateWithTimeIntervalSinceNow:t];
    while (limit.timeIntervalSinceNow > 0) {
        NSEvent *e = [NSApp nextEventMatchingMask:NSEventMaskAny
                                        untilDate:limit
                                           inMode:NSDefaultRunLoopMode
                                          dequeue:YES];
        if (e)
            [NSApp sendEvent:e];
    }
}

static int testKey(int direction) {
    for (int n = 0; n < 2; n++) {
        EventRef e;
        EventHotKeyID hot = {'XLgt', direction < 0 ? 1 : 2};
        if (CreateEvent(NULL, kEventClassKeyboard, n ? kEventHotKeyReleased : kEventHotKeyPressed,
                        GetCurrentEventTime(), 0, &e) != noErr)
            return 1;
        SetEventParameter(e, kEventParamDirectObject, typeEventHotKeyID, sizeof(hot), &hot);
        OSStatus result = SendEventToEventTarget(e, GetApplicationEventTarget());
        ReleaseEvent(e);
        if (result) {
            printf("event returned %d\n", result);
            return 2;
        }
    }
    return 0;
}

int main(int argc, const char **argv) {
    @autoreleasepool {
        setbuf(stdout, NULL);
        [NSApplication sharedApplication];
        [NSApp setActivationPolicy:NSApplicationActivationPolicyProhibited];
        [NSApp finishLaunching];
        BOOL liveTest = argc == 2 && strcmp(argv[1], "--hardware") == 0;
        LightControl *c = [LightControl new];
        c.feedback = ^(NSString *s) {
            printf("hotkey feedback=%s\n", s.UTF8String);
        };
        [c enableKeys:liveTest];
        [c rescan];
        waitFor(1.4);
        NSString *uuid = nil;
        for (NSScreen *screen in NSScreen.screens) {
            uuid = screenIdentifier(screen);
            if (uuid)
                break;
        }
        if (!uuid) {
            fprintf(stderr, "No external display found.\n");
            [c stop];
            return 2;
        }
        BrightnessReading original = readBrightness(uuid, 0);
        printf("device=%s hardware=%d/%d registered=%i\n", c.summary.UTF8String, original.current,
               original.maximum, c.shortcutsActive);
        if (!liveTest) {
            BOOL ok = c.ready && original.maximum > 0;
            [c stop];
            return !ok;
        }
        if (!c.ready || !c.shortcutsActive || original.maximum != 100 || original.current < 10 ||
            original.current != c.percent) {
            fprintf(stderr,
                    "Cannot run hardware test. Check display scale, brightness and shortcuts.\n");
            [c stop];
            return 1;
        }
        int err = 0;
        @try {
            err += testKey(-1);
            waitFor(0.67);
            int after = readBrightness(uuid, 100).current;
            printf("down: %d ui=%d\n", after, c.percent);
            if (after != original.current - 5 || after != c.percent)
                err++;
            err += testKey(1);
            waitFor(0.67);
            after = readBrightness(uuid, 100).current;
            printf("up: %d ui=%d\n", after, c.percent);
            if (after != original.current || after != c.percent)
                err++;
            NSSlider *slider = nil;
            for (NSView *view in c.controls.subviews)
                if ([view isKindOfClass:NSSlider.class])
                    slider = (NSSlider *)view;
            if (!slider || !slider.enabled)
                err++;
            for (int i = 1; i <= 3; i++) {
                slider.intValue = original.current - i;
                [slider sendAction:slider.action to:slider.target];
            }
            waitFor(.8);
            after = readBrightness(uuid, 100).current;
            printf("slider: %d ui=%d\n", after, c.percent);
            if (after != original.current - 3 || after != c.percent)
                err++;
            slider.intValue = original.current;
            [slider sendAction:slider.action to:slider.target];
            waitFor(.65);
            after = readBrightness(uuid, 100).current;
            printf("slider restore: %d ui=%d\n", after, c.percent);
            if (after != original.current || after != c.percent)
                err++;
            [c enableKeys:NO];
            if (c.shortcutsActive)
                err++;
            [c enableKeys:YES];
            if (!c.shortcutsActive)
                err++;
        } @finally {
            [c stop];
            if (c.shortcutsActive)
                err++;
            int now = readBrightness(uuid, 100).current;
            if (now != original.current) {
                printf("restoring hardware\n");
                setBrightness(uuid, original.current, 100);
                usleep(300000);
                now = readBrightness(uuid, 100).current;
            }
            if (now != original.current)
                err++;
            printf("final=%d errors=%d\n", now, err);
        }
        return err;
    }
}
