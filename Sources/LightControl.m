#import "LightControl.h"
#import "Transport.h"
#import <Carbon/Carbon.h>

static NSImage *symbol(NSString *name, NSString *description, CGFloat size) {
    NSImage *icon = [NSImage imageWithSystemSymbolName:name accessibilityDescription:description];
    return [icon imageWithSymbolConfiguration:[NSImageSymbolConfiguration
                                                  configurationWithPointSize:size
                                                                      weight:NSFontWeightRegular]];
}

static NSTextField *label(CGFloat x, CGFloat y, CGFloat w, CGFloat h, NSFont *font) {
    NSTextField *f = [NSTextField labelWithString:@""];
    f.frame = NSMakeRect(x, y, w, h);
    f.font = font;
    f.lineBreakMode = NSLineBreakByTruncatingTail;
    f.usesSingleLineMode = YES;
    return f;
}

static NSImageView *iconView(NSString *name, NSString *description, NSRect frame, CGFloat size) {
    NSImageView *i = [NSImageView imageViewWithImage:symbol(name, description, size)];
    i.frame = frame;
    i.contentTintColor = NSColor.secondaryLabelColor;
    return i;
}

@interface LightControl () {
    dispatch_queue_t _queue;
    NSString *_uuid, *_detail;
    int _value, _scale;
    // Reject stale replies after switching screens (generation) or moving the slider (revision).
    NSUInteger _generation, _revision;
    BOOL _reading, _writing, _stopped, _keysWanted;
    NSTextField *_title, *_amount, *_hint;
    NSSlider *_slider;
    EventHotKeyRef _down, _up;
    EventHandlerRef _handler;
    NSTimer *_repeat;
    int _held;
}

- (void)key:(int)direction pressed:(BOOL)pressed;
- (void)refreshValue;
@end

static OSStatus handleKey(EventHandlerCallRef next, EventRef e, void *context) {
    EventHotKeyID k = {0};
    if (GetEventParameter(e, kEventParamDirectObject, typeEventHotKeyID, NULL, sizeof k, NULL, &k) !=
            noErr ||
        k.signature != 'XLgt' || (k.id != 1 && k.id != 2))
        return eventNotHandledErr;
    [(__bridge LightControl *)context key:k.id == 1 ? -1 : 1
                                  pressed:GetEventKind(e) == kEventHotKeyPressed];
    return noErr;
}

@implementation LightControl

- (instancetype)init {
    if (!(self = [super init]))
        return nil;
    _queue = dispatch_queue_create("io.github.shindo687.ExternalLight.ddc", DISPATCH_QUEUE_SERIAL);
    _controls = [[NSView alloc] initWithFrame:NSMakeRect(0, 0, 284, 88)];
    [_controls addSubview:iconView(@"display", @"外接显示器", NSMakeRect(13, 60, 21, 18), 14)];
    _title = label(39, 59, 170, 20, [NSFont systemFontOfSize:14 weight:NSFontWeightSemibold]);
    _amount =
        label(212, 59, 56, 20, [NSFont monospacedDigitSystemFontOfSize:14 weight:NSFontWeightMedium]);
    _amount.alignment = NSTextAlignmentRight;
    _hint = label(15, 5, 257, 18, [NSFont systemFontOfSize:12]);
    _hint.textColor = NSColor.secondaryLabelColor;
    _slider = [NSSlider sliderWithValue:0 minValue:0 maxValue:100 target:self action:@selector(slide:)];
    _slider.continuous = YES;
    _slider.frame = NSMakeRect(36, 27, 210, 26);
    _slider.accessibilityLabel = @"外接显示器硬件亮度";
    for (NSView *v in @[
             _title, _amount, _slider, _hint,
             iconView(@"sun.min.fill", @"调暗", NSMakeRect(12, 29, 19, 22), 12),
             iconView(@"sun.max.fill", @"调亮", NSMakeRect(249, 28, 24, 24), 16)
         ])
        [_controls addSubview:v];
    EventTypeSpec events[] = {{kEventClassKeyboard, kEventHotKeyPressed},
                              {kEventClassKeyboard, kEventHotKeyReleased}};
    InstallApplicationEventHandler(handleKey, 2, events, (__bridge void *)self, &_handler);
    [self render];
    return self;
}

- (BOOL)ready {
    return _scale > 0 && !_stopped;
}

- (BOOL)shortcutsActive {
    return _up && _down;
}

- (int)percent {
    return self.ready ? (int)lround(_value * 100.0 / _scale) : -1;
}

- (NSString *)summary {
    if (!self.ready)
        return _detail ?: @"等待外接显示器";
    return [NSString stringWithFormat:@"%@ · 亮度 %d%%", _displayName, self.percent];
}

- (void)render {
    _title.stringValue = _displayName ?: @"外接显示器";
    _amount.stringValue = self.ready ? [NSString stringWithFormat:@"%d%%", self.percent] : @"—";
    _slider.enabled = self.ready;
    _slider.doubleValue = MAX(self.percent, 0);
    if (_detail)
        _hint.stringValue = _detail;
    else if (self.shortcutsActive)
        _hint.stringValue = @"⌃⌥↓ 调暗　 ⌃⌥↑ 调亮　 ·　 每次 5%";
    else if (_keysWanted && self.ready)
        _hint.stringValue = @"快捷键已被占用，可拖动滑块";
    else
        _hint.stringValue = self.ready ? @"拖动滑块调节硬件亮度" : @"等待外接显示器";
}

- (void)endHold {
    [_repeat invalidate];
    _repeat = nil;
    _held = 0;
}

- (void)removeKeys {
    [self endHold];
    if (_down) {
        UnregisterEventHotKey(_down);
        _down = NULL;
    }
    if (_up) {
        UnregisterEventHotKey(_up);
        _up = NULL;
    }
}

- (void)enableKeys:(BOOL)requested {
    _keysWanted = requested;
    if (!self.ready || !requested)
        [self removeKeys];
    else if (_handler && !self.shortcutsActive) {
        UInt32 mod = controlKey | optionKey;
        UInt32 lo = kVK_DownArrow;
        UInt32 hi = kVK_UpArrow;
        if (RegisterEventHotKey(lo, mod, (EventHotKeyID){'XLgt', 1}, GetApplicationEventTarget(), 0,
                                &_down) != noErr ||
            RegisterEventHotKey(hi, mod, (EventHotKeyID){'XLgt', 2}, GetApplicationEventTarget(), 0,
                                &_up) != noErr)
            [self removeKeys];
    }
    [self render];
}

- (void)key:(int)direction pressed:(BOOL)pressed {
    if (!pressed) {
        if (_held == direction)
            [self endHold];
        return;
    }
    if (!self.ready || !self.shortcutsActive || _held == direction)
        return;
    [self endHold];
    _held = direction;
    [self step:direction];
    __weak LightControl *weakSelf = self;
    __block int ticks = 0;
    _repeat = [NSTimer timerWithTimeInterval:0.145
                                     repeats:YES
                                       block:^(NSTimer *timer) {
                                           LightControl *owner = weakSelf;
                                           if (!owner || ++ticks > 21) {
                                               [owner endHold];
                                               [timer invalidate];
                                               return;
                                           }
                                           [owner step:direction];
                                       }];
    _repeat.fireDate = [NSDate dateWithTimeIntervalSinceNow:0.44];
    [NSRunLoop.mainRunLoop addTimer:_repeat forMode:NSRunLoopCommonModes];
}

- (void)rescan {
    if (_stopped)
        return;
    NSScreen *target = nil;
    NSString *chosen = nil;
    for (NSScreen *s in NSScreen.screens) {
        NSString *identifier = screenIdentifier(s);
        if (identifier) {
            target = s;
            chosen = identifier;
            break;
        }
    }
    BOOL changed = ![_uuid isEqual:chosen];
    if (changed) {
        _generation++;
        _revision++;
        _uuid = chosen;
        _displayName = [target.localizedName copy];
        _scale = 0;
        _reading = NO;
        _writing = NO;
        _detail = _uuid ? @"正在读取硬件亮度…" : @"等待外接显示器";
        [self enableKeys:_keysWanted];
        if (_stateChanged)
            _stateChanged();
    }
    if (_uuid)
        [self refreshValue];
}

- (void)willOpen {
    [self rescan];
}

- (void)refreshValue {
    if (!_uuid || _stopped || _reading || _writing)
        return;
    NSString *device = _uuid;
    NSUInteger generation = _generation, rev = _revision;
    int scale = _scale;
    _reading = YES;
    dispatch_async(_queue, ^{
        BrightnessReading result = readBrightness(device, scale);
        dispatch_async(dispatch_get_main_queue(), ^{
            if (generation != self->_generation || self->_stopped)
                return;
            self->_reading = NO;
            if (rev != self->_revision)
                return;
            self->_scale = result.maximum;
            self->_value = MAX(result.current, 0);
            self->_detail = result.maximum ? nil : @"无法读取亮度，请检查 DDC/CI 和连接线";
            [self enableKeys:self->_keysWanted];
            if (self.stateChanged)
                self.stateChanged();
        });
    });
}

- (void)slide:(NSSlider *)slider {
    [self changeTo:(int)lround(slider.doubleValue * _scale / 100.0)];
}

- (void)step:(int)direction {
    if (!self.ready)
        return;
    [self changeTo:_value + direction * MAX(1, (int)lround(_scale * 0.05))];
    if (_feedback)
        _feedback([NSString stringWithFormat:@"%d%%", self.percent]);
}

- (void)changeTo:(int)target {
    if (!self.ready)
        return;
    int desired = MIN(_scale, MAX(0, target));
    if (desired != _value) {
        _value = desired;
        _revision++;
        _detail = nil;
        if (!_writing)
            [self sendValue];
    }
    [self render];
}

- (void)sendValue {
    if (_stopped || !_uuid || !self.ready)
        return;
    _writing = YES;
    NSUInteger generation = _generation, rev = _revision;
    NSString *device = _uuid;
    int value = _value, scale = _scale;
    dispatch_async(_queue, ^{
        BOOL success = setBrightness(device, value, scale);
        // Avoid flooding the monitor while dragging. Only the last pending value matters.
        usleep(60000);
        dispatch_async(dispatch_get_main_queue(), ^{
            if (self->_generation != generation || self->_stopped)
                return;
            self->_writing = NO;
            if (rev != self->_revision) {
                [self sendValue];
                return;
            }
            if (!success) {
                self->_detail = @"调节失败，正在重新读取…";
                if (self.feedback)
                    self.feedback(@"!");
                [self render];
            }
            [self refreshValue];
        });
    });
}

- (void)stop {
    _stopped = YES;
    _generation++;
    [self removeKeys];
    if (_handler) {
        RemoveEventHandler(_handler);
        _handler = NULL;
    }
}

@end
