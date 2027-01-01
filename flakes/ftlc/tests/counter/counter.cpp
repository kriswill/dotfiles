#include "counter.h"
#include "format.h"

std::string count_down(int from) {
    std::string out;
    while (from > 0) out += word(from--);
    return out + "from " __FILE__;
}
