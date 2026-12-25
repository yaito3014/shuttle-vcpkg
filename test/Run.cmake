cmake_minimum_required(VERSION 3.24)
set(src "${CMAKE_CURRENT_LIST_DIR}")
string(RANDOM nonce)
set(work "${CMAKE_CURRENT_BINARY_DIR}/test ${nonce}")
file(COPY "${src}/consumer" "${src}/ports" DESTINATION "${work}")
set(ENV{VCPKG_OVERLAY_PORTS} "${work}/ports")
set(ENV{VCPKG_BINARY_SOURCES} "clear")
set(ENV{VCPKG_DISABLE_METRICS} "1")
set(workspace "${work}/consumer")
set(plugin "-DSHUTTLE_PLUGINS=${src}/../ShuttleVcpkg.cmake")
set(cache "-DSHUTTLE_CACHE_DIR=${work}/cache")
set(tool "${CMAKE_COMMAND}" "${plugin}" "${cache}" "-DSHUTTLE_WORKSPACE=${workspace}")
set(script -P "${shuttle}/cmake/ShuttleTool.cmake")
set(
  configure
  "${CMAKE_COMMAND}"
  -S
  "${workspace}"
  -G
  Ninja
  -DCMAKE_BUILD_TYPE=Release
  "-DCMAKE_PROJECT_TOP_LEVEL_INCLUDES=${shuttle}/cmake/ShuttleProvider.cmake"
  "${plugin}"
)

function(run)
  execute_process(COMMAND ${ARGV} COMMAND_ERROR_IS_FATAL ANY)
endfunction()

function(expect_error reason)
  execute_process(COMMAND ${ARGN} RESULT_VARIABLE result ERROR_VARIABLE error OUTPUT_QUIET)
  string(REGEX REPLACE "[ \r\n\t]+" " " error "${error}")
  if(result STREQUAL "0" OR NOT error MATCHES "${reason}")
    message(FATAL_ERROR "Expected '${reason}', got ${result}: ${error}")
  endif()
endfunction()

function(check_install root expected)
  file(GLOB headers "${root}/vcpkg/*/installed/x64-linux/include/widget.hpp")
  list(LENGTH headers count)
  if(NOT count EQUAL expected)
    message(FATAL_ERROR "Expected ${expected} installed widget headers under ${root}, found ${headers}")
  endif()
endfunction()

run(${tool} -DSHUTTLE_ACTION=PLAN ${script})
file(READ "${workspace}/workspace.json" manifest)
string(REPLACE "1.0.0" "1.0.1" mismatch "${manifest}")
file(WRITE "${workspace}/workspace.json" "${mismatch}")
expect_error("expected 1.0.1" ${tool} -DSHUTTLE_ACTION=PLAN ${script})
string(REPLACE "test-widget" "test-widget;--head" invalid "${manifest}")
file(WRITE "${workspace}/workspace.json" "${invalid}")
expect_error("invalid port" ${tool} -DSHUTTLE_ACTION=PLAN ${script})
string(REPLACE "extra" "extra;--head" invalid "${manifest}")
file(WRITE "${workspace}/workspace.json" "${invalid}")
expect_error("invalid feature" ${tool} -DSHUTTLE_ACTION=PLAN ${script})
string(REPLACE "test-peer" "test-widget" duplicate "${manifest}")
file(WRITE "${workspace}/workspace.json" "${duplicate}")
expect_error("duplicate request" ${tool} -DSHUTTLE_ACTION=PLAN ${script})
file(WRITE "${workspace}/workspace.json" "${manifest}")
expect_error("does not support READ_ONLY" ${tool} -DSHUTTLE_ACTION=PLAN -DSHUTTLE_CACHE_READ_ONLY=ON ${script})
expect_error("does not support OFFLINE" ${tool} -DSHUTTLE_ACTION=PLAN -DSHUTTLE_OFFLINE=ON ${script})
run(${tool} -DSHUTTLE_ACTION=CREATE ${script})
run(${tool} -DSHUTTLE_ACTION=VERIFY ${script})
check_install("${work}/cache" 0)
run(${configure} -B "${work}/fresh" "-DSHUTTLE_CACHE_DIR=${work}/fresh-cache")
run("${CMAKE_COMMAND}" --build "${work}/fresh")
check_install("${work}/fresh-cache" 1)
run(${tool} -DSHUTTLE_ACTION=PREFETCH ${script})
check_install("${work}/cache" 1)
file(WRITE "${work}/stale/DetailConfig.cmake" "message(FATAL_ERROR \"Loaded a stale config\")\n")
run(
  ${configure}
  -B
  "${work}/reuse"
  "${cache}"
  "-DDetail_DIR=${work}/stale"
)
run("${CMAKE_COMMAND}" --build "${work}/reuse")
check_install("${work}/cache" 1)

file(GLOB status "${work}/cache/vcpkg/*/installed/vcpkg/status")
file(READ "${status}" installed)
string(REGEX REPLACE "Abi: [0-9a-f]+" "Abi: deadbeef" corrupt "${installed}")
file(WRITE "${status}" "${corrupt}")
expect_error("installed ABI differs" ${tool} -DSHUTTLE_ACTION=PREFETCH ${script})

file(WRITE "${work}/foreign.cmake" "message(FATAL_ERROR \"Loaded a foreign config\")\n")
string(REPLACE "\"Peer\"" "\"Missing\"" missing "${manifest}")
file(WRITE "${workspace}/workspace.json" "${missing}")
expect_error(
  "no installed CMake config for Missing"
  ${configure}
  -B
  "${work}/missing"
  "-DSHUTTLE_CACHE_DIR=${work}/fresh-cache"
  "-Dconfig_Missing=${work}/foreign.cmake"
)
file(WRITE "${workspace}/workspace.json" "${manifest}")

set(detail_port "${work}/ports/test-detail/portfile.cmake")
file(READ "${detail_port}" recipe)
string(REPLACE "DetailConfig.cmake" "detail-config.cmake" recipe "${recipe}")
file(WRITE "${detail_port}" "${recipe}")
expect_error("changed pin" ${tool} -DSHUTTLE_ACTION=VERIFY ${script})

run(
  ${configure}
  -B
  "${work}/lowercase"
  "${cache}"
  "-DDetail_DIR:PATH=${work}/stale"
)
run("${CMAKE_COMMAND}" --build "${work}/lowercase")
file(STRINGS "${work}/lowercase/CMakeCache.txt" cached REGEX "^Detail_DIR:PATH=")
if(NOT cached STREQUAL "Detail_DIR:PATH=${work}/stale")
  message(FATAL_ERROR "vcpkg changed the caller's cached Detail_DIR")
endif()
