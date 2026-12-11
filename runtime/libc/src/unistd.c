// getentropy() of unistd.h, from the word of random numbers.
#include <errno.h>
#include <nice.h>
#include <unistd.h>

int getentropy(void *buf, size_t len)
{
    if (len > 256) {
        errno = EINVAL;
        return -1;
    }
    unsigned w = nice_random();
    if (w == 0) {
        errno = ENOSYS;
        return -1;
    }
    unsigned char *p = buf;
    for (size_t i = 0; i < len; i++) {
        if (i % 4 == 0 && i != 0)
            w = nice_random();
        p[i] = (unsigned char)(w >> 8 * (i % 4));
    }
    return 0;
}
