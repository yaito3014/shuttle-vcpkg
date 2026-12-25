# shuttle-vcpkg

A vcpkg backend for [Shuttle](https://github.com/yaito3014/shuttle).
Shuttle selects dependencies and asks vcpkg to install them. Consumers
use ordinary CMake `find_package()` and `target_link_libraries()` calls.

## Try it with nlohmann_json

Use CMake 3.24 or newer, [Shuttle](https://github.com/yaito3014/shuttle)
v0.6.3, a C++ compiler, Ninja, and a bootstrapped vcpkg checkout. Set
`VCPKG_ROOT` to the checkout or put `vcpkg` on PATH. The backend uses
`depend-info --format=json`, the experimental NuGet ABI report and
`x-package-info`. CI tests the vcpkg tool release 2026-10-29.

Save this `workspace.json` beside your project's `CMakeLists.txt`.
Choose a target triplet that matches your compiler and platform.

```json
{
  "$schema": "https://yaito3014.github.io/shuttle/latest/workspace-v2.json",
  "schema_version": 2,
  "backends": {"vcpkg": {"triplet": "x64-linux"}},
  "dependencies": {
    "nlohmann_json": {
      "candidates": [
        {
          "kind": "backend",
          "backend": "vcpkg",
          "request": {"port": "nlohmann-json", "features": ["diagnostics"]}
        }
      ]
    }
  }
}
```

For an existing target named `app`, add these lines after `add_executable`.

```cmake
find_package(nlohmann_json CONFIG REQUIRED)
target_link_libraries(app PRIVATE nlohmann_json::nlohmann_json)
```

Pass the absolute path to your trusted copy of the plugin. Use the same
absolute cache directory for commands that should share an install.

```sh
plugin=/path/to/shuttle-vcpkg/ShuttleVcpkg.cmake
cache="$PWD/build/cache"
shuttle configure -B build/app -G Ninja -DCMAKE_BUILD_TYPE=Release \
  "-DSHUTTLE_PLUGINS=$plugin" "-DSHUTTLE_CACHE_DIR=$cache"
cmake --build build/app
```

The first compatible package request runs one `vcpkg install` for all
selected ports. vcpkg can restore cached binaries and build missing
packages. Install trees, build trees and package staging stay under
`SHUTTLE_CACHE_DIR/vcpkg`. Downloads and binary caching follow your vcpkg
settings. Only use trusted checkouts, triplets, overlays and caches.

## Port selection

- The dependency key is the CMake package name. Set `target` on the
  dependency if the public target differs from `Name::Name`.
- Each request names one `port` and optionally a `features` array. Combine
  features in a single request per port. Standard vcpkg feature rules apply.
- The backend uses classic mode with the active checkout and environment
  overlays. Use absolute paths for `VCPKG_OVERLAY_PORTS` and
  `VCPKG_OVERLAY_TRIPLETS`. Set `host_triplet` alongside `triplet` to
  override vcpkg's host default.
- To require an exact upstream version, set `version` on the candidate.
  Shuttle checks the selected version before installation. Change the
  checkout or overlay to select a different version.

## Lock and prefetch

Run these optional commands from the workspace root with the same plugin,
cache and vcpkg environment.

```sh
shuttle plan "-DSHUTTLE_PLUGINS=$plugin" "-DSHUTTLE_CACHE_DIR=$cache"
shuttle lock "-DSHUTTLE_PLUGINS=$plugin" "-DSHUTTLE_CACHE_DIR=$cache"
shuttle verify "-DSHUTTLE_PLUGINS=$plugin" "-DSHUTTLE_CACHE_DIR=$cache"
shuttle prefetch "-DSHUTTLE_PLUGINS=$plugin" "-DSHUTTLE_CACHE_DIR=$cache"
```

Planning uses a separate empty install tree to collect the complete
dependency graph and build ABIs via a dry run. It can probe the compiler
and acquire vcpkg tools. The lock covers versions, port revisions,
triplets and ABIs for direct, transitive and host dependencies. A compiler,
tool or overlay change can invalidate the lock. Preserve the checkout and
overlays to reproduce the selection. Prefetch installs the batch and checks
installed ABIs against the plan. Configuration checks them again before
loading CMake targets.

## Current limits

Use ports that supply CMake configs under `share/<directory>` and imported
targets. Ports that require vcpkg toolchain wrappers or only supply Find
modules are outside this first version. A config that calls
`find_dependency` on another direct Shuttle selection in the same batch
can re-enter the provider. Declare only the top-level package in that case.
Shuttle offline and read-only cache modes are unsupported because vcpkg
can acquire tools and write metadata during planning.

## Run the integration test

The Linux test uses local overlay ports, an isolated installation and a
C++23 consumer. Point `SHUTTLE_ROOT` at a Shuttle checkout or the installed
`share/Shuttle` directory.

```sh
cmake -S . -B build -DSHUTTLE_ROOT=/path/to/shuttle
ctest --test-dir build --output-on-failure
```
