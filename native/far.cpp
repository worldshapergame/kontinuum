// Places, stones and strokes at every size.
//
// A place in the cosmos is three long numbers: metres, with 128 bits before the point and up to 3,968 bits behind it. Only as many of them are used as the eye needs now.
// Stone is a list of parts. A part is a ball that is pushed along a line, and it adds stone or takes stone away. The planet is the first part, the sun the second, and every
// stroke of the hand is one or more. Waves lie on every surface, from a size near that of the part down without end, each half as long as the one before.
// Nothing of this is stored but the parts: any place can be asked "how far is the stone from here?", and the answer is always the same.
//
// The graphics chip has only short numbers. So everything it needs is worked out here for the place of the eye, exactly, and handed over as differences from there.
// Whole numbers only wherever an answer has to be the same on every computer. No C++ library: this file is also built by phones.
#include "far.h"
#include <math.h>
#include <pthread.h>
#include <stddef.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <unistd.h>

typedef uint64_t u64;
typedef unsigned __int128 u128;
typedef int64_t i64;
typedef uint32_t u32;

#include "far_numbers.h"       // Long numbers, the waves that lie on every stone, and the parts that the stone is made of.
#include "far_eyes.h"          // Where the eye is, and how far every part is from there, exactly.
#include "far_chip.h"          // What the graphics chip gets: short numbers, seen from the eye.
#include "far_hand.h"          // The stone at any place near the eye, and the strokes of the hand.
#include "far_file.h"          // The first day of a kosmos, and its file.
