#import "Transport.h"
#import <signal.h>

NSString *screenIdentifier(NSScreen *screen) {
    CGDirectDisplayID screenID = [screen.deviceDescription[@"NSScreenNumber"] unsignedIntValue];
    if (!screenID || CGDisplayIsBuiltin(screenID) || !CGDisplayIsOnline(screenID))
        return nil;
    CFUUIDRef uuid = CGDisplayCreateUUIDFromDisplayID(screenID);
    if (!uuid)
        return nil;
    NSString *result = CFBridgingRelease(CFUUIDCreateString(NULL, uuid));
    CFRelease(uuid);
    return result;
}

// The bundled m1ddc process isolates private IOKit calls. Only allow luminance commands,
// with an explicit UUID so the fallback/default display cannot be changed after unplug.
static NSString *ddc(NSString *uuid, NSString *action, int value) {
    if (!uuid.length || ![[NSUUID alloc] initWithUUIDString:uuid])
        return nil;
    NSTask *proc = [NSTask new];
    proc.executableURL = [NSBundle.mainBundle URLForAuxiliaryExecutable:@"m1ddc"];
    if (!proc.executableURL)
        return nil;
    NSMutableArray *args =
        [@[ @"display", [@"uuid=" stringByAppendingString:uuid], action, @"luminance" ] mutableCopy];
    if ([action isEqualToString:@"set"])
        [args addObject:@(value).stringValue];
    proc.arguments = args;
    NSPipe *pipe = [NSPipe pipe];
    proc.standardOutput = pipe;
    proc.standardError = NSFileHandle.fileHandleWithNullDevice;
    dispatch_semaphore_t finished = dispatch_semaphore_create(0);
    proc.terminationHandler = ^(NSTask *p) {
        dispatch_semaphore_signal(finished);
    };
    if (![proc launchAndReturnError:NULL])
        return nil;
    if (dispatch_semaphore_wait(finished, dispatch_time(DISPATCH_TIME_NOW, 3 * NSEC_PER_SEC))) {
        if (proc.running)
            [proc terminate];
        if (dispatch_semaphore_wait(finished, dispatch_time(DISPATCH_TIME_NOW, NSEC_PER_SEC / 2)) &&
            proc.running)
            kill(proc.processIdentifier, SIGKILL);
        return nil;
    }
    if (proc.terminationStatus != 0 || proc.terminationReason != NSTaskTerminationReasonExit)
        return nil;
    NSString *response = [[NSString alloc] initWithData:pipe.fileHandleForReading.readDataToEndOfFile
                                               encoding:NSUTF8StringEncoding];
    return [response stringByTrimmingCharactersInSet:NSCharacterSet.whitespaceAndNewlineCharacterSet];
}

static int number(NSString *value) {
    if (!value.length || value.length > 5 ||
        [value rangeOfCharacterFromSet:NSCharacterSet.decimalDigitCharacterSet.invertedSet].location !=
            NSNotFound)
        return -1;
    NSInteger n = value.integerValue;
    return n <= UINT16_MAX ? (int)n : -1;
}

BrightnessReading readBrightness(NSString *uuid, int knownMaximum) {
    int raw = number(ddc(uuid, @"get", 0));
    if (raw >= 0) {
        int maximum = knownMaximum > 0 ? knownMaximum : number(ddc(uuid, @"max", 0));
        if (maximum > 0 && raw <= maximum)
            return (BrightnessReading){raw, maximum};
    }
    return (BrightnessReading){-1, 0};
}

BOOL setBrightness(NSString *uuid, int value, int maximum) {
    if (maximum <= 0 || maximum > UINT16_MAX || value < 0 || value > maximum)
        return NO;
    return [ddc(uuid, @"set", value) isEqualToString:[NSString stringWithFormat:@"Writing %d", value]];
}
