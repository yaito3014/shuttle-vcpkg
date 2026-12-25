# shuttle-vcpkg

A vcpkg backend for [Shuttle](https://github.com/yaito3014/shuttle).
Shuttle selects dependencies and asks vcpkg to install them. Consumers
use ordinary CMake `find_package()` and `target_link_libraries()` calls.
