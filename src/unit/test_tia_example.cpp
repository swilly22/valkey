/*
 * Copyright (c) Valkey Contributors
 * All rights reserved.
 * SPDX-License-Identifier: BSD-3-Clause
 */

#include "generated_wrappers.hpp"

extern "C" {
#include "sds.h"
}

TEST(TiaExample, SdsCatLen) {
    sds s = sdsnew("ab");
    s = sdscat(s, "cd");
    EXPECT_EQ(sdslen(s), 4u);
    sdsfree(s);
}
