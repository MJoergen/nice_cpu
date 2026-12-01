// nice_frame_wait (DEVICES.md §1.11): two waits for the frame counter to
// change, each of which returns the count after the one before it. main
// returns the number of checks that fail, 0. It is not kept for the cores
// of hdl/ (Makefile), which have no frame counter: there it never ends.
#include <nice.h>
#include <stdio.h>

int main(void)
{
    int fails = 0;
    unsigned before = nice_peek(NICE_FRAMES);
    unsigned a = nice_frame_wait();
    unsigned b = nice_frame_wait();
    fails += a == before;
    fails += b != a + 1;
    fails += nice_peek(NICE_FRAMES) != b;
    printf("done\n");
    return fails;
}
