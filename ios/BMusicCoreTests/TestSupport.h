#pragma once

#import <Foundation/Foundation.h>

#include <string>
#include <string_view>

inline NSString* S(std::string_view text) {
    NSString* made = [[NSString alloc] initWithBytes:text.data() length:text.size() encoding:NSUTF8StringEncoding];
    return made != nil ? made : @"<invalid UTF-8>";
}

#define XCTAssertEqualStrings(a, b) XCTAssertEqualObjects(S(a), S(b))
