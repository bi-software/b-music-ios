#include "app/system/SystemColors.h"

#import <UIKit/UIKit.h>

#include <algorithm>
#include <cmath>

namespace SystemColors {

    State read() {
        State state;
        @autoreleasepool {
            UITraitCollection* traits = [UITraitCollection currentTraitCollection];
            state.darkKnown = true;
            state.dark = traits.userInterfaceStyle == UIUserInterfaceStyleDark;
            UIColor* accent = [[UIColor tintColor] resolvedColorWithTraitCollection:traits];
            CGFloat red = 0.0;
            CGFloat green = 0.0;
            CGFloat blue = 0.0;
            CGFloat alpha = 0.0;
            if ([accent getRed:&red green:&green blue:&blue alpha:&alpha]) {
                auto byte = [](CGFloat value) {
                    return (uint32_t) std::clamp((int) std::lround(value * 255.0), 0, 255);
                };
                state.accentKnown = true;
                state.accent = 0xFF000000u | (byte(red) << 16) | (byte(green) << 8) | byte(blue);
            }
        }
        return state;
    }
}
