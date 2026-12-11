// nice_random and getentropy (DEVICES.md §15). Run with --step-time, the
// emulator's word is a function of its steps, and the test prints "a
// generator": two reads differ and are not 0, getentropy fills 256 bytes,
// with a byte that is not 0 in each group of 4, as each word is not 0,
// and an odd length at an odd address, and leaves the bytes around them,
// and fails with EINVAL for 257. With --no-cycle-counter too, as
// random_none, the word is memory and reads 0, as on a system without
// the generator: the test prints "no generator", and getentropy fails
// with ENOSYS. The cores of hdl/ run it that way. main returns the number
// of checks that fail, 0.
#include <errno.h>
#include <nice.h>
#include <stdio.h>
#include <string.h>
#include <unistd.h>

int main(void)
{
    int fails = 0;
    unsigned char buf[260];
    unsigned w1 = nice_random();
    unsigned w2 = nice_random();

    errno = 0;
    fails += getentropy(buf, 257) != -1 || errno != EINVAL;
    fails += getentropy(buf, 0) != (w1 ? 0 : -1);

    if (w1 == 0) {
        printf("no generator\n");
        fails += w2 != 0;
        errno = 0;
        fails += getentropy(buf, 16) != -1 || errno != ENOSYS;
        return fails;
    }

    printf("a generator\n");
    fails += w2 == 0 || w2 == w1;
    memset(buf, 0, sizeof buf);
    fails += getentropy(buf, 256) != 0;
    for (int i = 0; i < 256; i += 4)
        fails += (buf[i] | buf[i + 1] | buf[i + 2] | buf[i + 3]) == 0;
    fails += buf[256] != 0;

    memset(buf, 0x55, sizeof buf);
    fails += getentropy(buf + 1, 7) != 0;
    fails += buf[0] != 0x55 || buf[8] != 0x55;
    fails += memcmp(buf + 1, "\x55\x55\x55\x55\x55\x55\x55", 7) == 0;
    return fails;
}
