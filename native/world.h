// What native/world.cpp and native/file.cpp share, and what they need from the thin layer below them (native/gpu.c).
#pragma once
#include "big.h"

namespace world {
struct Piece { Place a, b; int size; bool add; bool starts; };       // one piece of a stroke, as the file keeps it. starts: a new stroke begins here
size_t pieces();
Piece piece(size_t i);
void add_piece(const Piece &p);
void clear_pieces();
Place &free_place(int i);                                           // 64 to 95
void place_changed(int i);
int unit_of(int i);
void set_unit(int i, int U);
int grid_of(int size);                                              // the ends of a piece are whole multiples of 2^this
}
extern "C" void *gpu_shared(int32_t at, int64_t *size);             // memory that the processor and the graphics chip both see
