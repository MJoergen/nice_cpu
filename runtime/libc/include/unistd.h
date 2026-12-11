#ifndef _UNISTD_H
#define _UNISTD_H

#include <stddef.h>

// Fills the len bytes at buf from the word of random numbers of
// DEVICES.md §15, and returns 0. It fails, returns -1, and sets errno to
// EINVAL for a len of more than 256, or to ENOSYS on a system without the
// generator, whose word reads 0.
int getentropy(void *buf, size_t len);

#endif
