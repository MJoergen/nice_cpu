// nice_frame_wait (DEVICES.md §1.11): two waits for the frame counter to
// change, each of which returns a count after the one before it, and not
// after the counter's own. The counter counts the host's time here, so a
// wait passes more than one frame when the host is busy, and the checks
// are of the order of the counts, not of their values. main returns the
// number of checks that fail, 0. It is not kept for the cores of hdl/
// (Makefile), which have no frame counter: there it never ends.
#include <nice.h>
#include <stdio.h>

int main(void)
{
    int fails = 0;
    unsigned before = nice_peek(NICE_FRAMES);
    unsigned a = nice_frame_wait();
    unsigned b = nice_frame_wait();
    fails += (int)(a - before) <= 0;
    fails += (int)(b - a) <= 0;
    fails += (int)(nice_peek(NICE_FRAMES) - b) < 0;
    printf("done\n");
    return fails;
}
