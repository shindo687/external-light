#import <AppKit/AppKit.h>
#import <math.h>

// Draw at 1024 pt, scaling the same geometry to every macOS icon resolution.
static void drawIcon(void) {
    NSBezierPath *background = [NSBezierPath bezierPathWithRoundedRect:NSMakeRect(94, 94, 836, 836)
                                                               xRadius:190
                                                               yRadius:190];
    NSColor *bottom = [NSColor colorWithSRGBRed:.94 green:.30 blue:.05 alpha:1];
    NSColor *top = [NSColor colorWithSRGBRed:1 green:.76 blue:.15 alpha:1];
    NSGradient *gradient = [[NSGradient alloc] initWithStartingColor:bottom endingColor:top];
    [gradient drawInBezierPath:background angle:75];
    [NSColor.whiteColor set];
    [[NSBezierPath bezierPathWithOvalInRect:NSMakeRect(370, 370, 284, 284)] fill];
    NSBezierPath *rays = [NSBezierPath bezierPath];
    rays.lineCapStyle = NSLineCapStyleRound;
    rays.lineWidth = 51;
    for (int i = 0; i < 8; i++) {
        double a = i * M_PI / 4;
        [rays moveToPoint:NSMakePoint(512 + 213 * cos(a), 512 + 213 * sin(a))];
        [rays lineToPoint:NSMakePoint(512 + 282 * cos(a), 512 + 282 * sin(a))];
    }
    [rays stroke];
}

int main(void) {
    @autoreleasepool {
        for (int pt = 16; pt <= 512; pt *= 2) {
            for (int scale = 1; scale <= 2; scale++) {
                int size = pt * scale;
                NSBitmapImageRep *out =
                    [[NSBitmapImageRep alloc] initWithBitmapDataPlanes:NULL
                                                            pixelsWide:size
                                                            pixelsHigh:size
                                                         bitsPerSample:8
                                                       samplesPerPixel:4
                                                              hasAlpha:YES
                                                              isPlanar:NO
                                                        colorSpaceName:NSCalibratedRGBColorSpace
                                                           bytesPerRow:0
                                                          bitsPerPixel:0];
                [NSGraphicsContext saveGraphicsState];
                NSGraphicsContext.currentContext =
                    [NSGraphicsContext graphicsContextWithBitmapImageRep:out];
                CGContextScaleCTM(NSGraphicsContext.currentContext.CGContext, size / 1024.,
                                  size / 1024.);
                drawIcon();
                [NSGraphicsContext restoreGraphicsState];
                NSString *name = [NSString stringWithFormat:@"Light.iconset/icon_%dx%d%@.png", pt, pt,
                                                            scale == 1 ? @"" : @"@2x"];
                if (![[out representationUsingType:NSBitmapImageFileTypePNG
                                        properties:@{}] writeToFile:name atomically:YES])
                    return 1;
            }
        }
        return 0;
    }
}
