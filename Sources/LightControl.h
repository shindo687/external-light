#import <AppKit/AppKit.h>

@interface LightControl : NSObject
@property (nonatomic, readonly) BOOL ready;
@property (nonatomic, readonly) BOOL shortcutsActive;
@property (nonatomic, copy) void (^stateChanged)(void);
@property (nonatomic, copy) void (^feedback)(NSString *);
@property (nonatomic, readonly) NSView *controls;
@property (nonatomic, readonly) NSString *displayName;
@property (nonatomic, readonly) NSString *summary;
@property (nonatomic, readonly) int percent;
- (void)rescan;
- (void)willOpen;
- (void)enableKeys:(BOOL)requested;
- (void)stop;
@end
