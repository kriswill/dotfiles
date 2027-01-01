#include <stdio.h>
#include <string.h>
#include <zlib.h>

int main(void) {
    const char text[] = "round trip";
    Bytef packed[64];
    char back[64];
    uLongf packed_size = sizeof packed, size = sizeof back;
    if (compress(packed, &packed_size, (const Bytef*)text, sizeof text) != Z_OK) return 1;
    if (uncompress((Bytef*)back, &size, packed, packed_size) != Z_OK) return 1;
    return puts(back) < 0;
}
