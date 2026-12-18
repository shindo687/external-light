#import "Transport.h"

static int tests = 0;

static void check(BOOL result, const char *name) {
    if (!result) {
        fprintf(stderr, "FAIL: %s\n", name);
        exit(1);
    }
    tests++;
}

int main(void) {
    @autoreleasepool {
        NSString *uuid = @"00000000-0000-4000-8000-000000000001";
        unsetenv("MOCK_CURRENT");
        unsetenv("MOCK_MAXIMUM");
        unsetenv("MOCK_ACK");
        BrightnessReading b = readBrightness(uuid, 0);
        check(b.current == 55 && b.maximum == 100, "read current and maximum");
        check(readBrightness(@"not-a-uuid", 0).maximum == 0, "reject malformed UUID");
        check(readBrightness(@"00000000-0000-4000-8000-000000000002", 0).maximum == 0, "helper failure");
        check(!setBrightness(nil, 50, 100), "no unqualified writes");
        check(setBrightness(uuid, 0, 100), "write lower bound");
        check(setBrightness(uuid, 100, 100), "write upper bound");
        check(!setBrightness(uuid, -1, 100), "reject negative brightness");
        check(!setBrightness(uuid, 101, 100), "reject above maximum");
        check(!setBrightness(uuid, 1, 65536), "reject overflowing scale");
        setenv("MOCK_ACK", "99", 1);
        check(!setBrightness(uuid, 50, 100), "reject mismatched write response");
        setenv("MOCK_MAXIMUM", "0", 1);
        check(!readBrightness(uuid, 0).maximum, "reject zero maximum");
        check(readBrightness(uuid, 120).current == 55, "reuse a known scale");
        setenv("MOCK_CURRENT", "0", 1);
        check(readBrightness(uuid, 100).current == 0, "distinguish zero from failure");
        for (NSString *bad in @[ @"", @"-1", @"1.5", @"12x", @"101", @"65536", @"000000" ]) {
            setenv("MOCK_CURRENT", bad.UTF8String, 1);
            check(!readBrightness(uuid, 100).maximum, "reject malformed or out-of-range response");
        }
        printf("%d transport checks passed.\n", tests);
        return 0;
    }
}
