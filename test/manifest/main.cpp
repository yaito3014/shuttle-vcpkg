#include <detail.hpp>
#include <widget.hpp>

static_assert(widget + detail == 42, "expected the overridden test-detail version");

int main() {}
