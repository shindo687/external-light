#import <AppKit/AppKit.h>

// Positive scale for confirmed readings only. All operations run on one background queue.
typedef struct {
    int current, maximum;
} BrightnessReading;

NSString *screenIdentifier(NSScreen *screen);
BrightnessReading readBrightness(NSString *uuid, int knownMaximum);
BOOL setBrightness(NSString *uuid, int value, int maximum);
