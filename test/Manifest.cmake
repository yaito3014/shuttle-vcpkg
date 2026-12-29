cmake_minimum_required(VERSION 3.24)
set(src "${CMAKE_CURRENT_LIST_DIR}")
string(RANDOM nonce)
set(work "${CMAKE_CURRENT_BINARY_DIR}/manifest ${nonce}")
set(project "${work}/project")
file(COPY "${src}/manifest/" DESTINATION "${project}")
unset(ENV{VCPKG_OVERLAY_PORTS})
set(ENV{VCPKG_BINARY_SOURCES} "clear")
set(ENV{VCPKG_DISABLE_METRICS} "1")
include("${src}/Common.cmake")

# The baseline selects test-detail 2.0.0. Only the manifest's override selects 1.0.0.
set(registry "${work}/registry")
function(add_port name version)
  file(COPY "${src}/ports/${name}/" DESTINATION "${registry}/ports/${name}/${version}")
  file(READ "${registry}/ports/${name}/${version}/vcpkg.json" port)
  string(JSON port SET "${port}" version "\"${version}\"")
  file(WRITE "${registry}/ports/${name}/${version}/vcpkg.json" "${port}")
endfunction()
add_port(test-detail 1.0.0)
add_port(test-detail 2.0.0)
add_port(test-peer 2.0.0)
add_port(test-widget 1.0.0)
set(newer "${registry}/ports/test-detail/2.0.0/portfile.cmake")
file(READ "${newer}" recipe)
string(REPLACE "detail = 21" "detail = 22" recipe "${recipe}")
file(WRITE "${newer}" "${recipe}")
set(baseline "{}")
foreach(entry IN ITEMS "test-detail;1.0.0;2.0.0" "test-peer;2.0.0" "test-widget;1.0.0")
  list(POP_FRONT entry name)
  set(versions "")
  foreach(version IN LISTS entry)
    list(APPEND versions "{\"version\": \"${version}\", \"path\": \"$/ports/${name}/${version}\"}")
  endforeach()
  list(JOIN versions ", " versions)
  file(WRITE "${registry}/versions/t-/${name}.json" "{\"versions\": [${versions}]}")
  list(GET entry -1 version)
  string(JSON baseline SET "${baseline}" "${name}" "{\"baseline\": \"${version}\", \"port-version\": 0}")
endforeach()
file(WRITE "${registry}/versions/baseline.json" "{\"default\": ${baseline}}")

set(plugin "-DSHUTTLE_PLUGINS=${src}/../ShuttleVcpkg.cmake")
set(cache "-DSHUTTLE_CACHE_DIR=${work}/cache")
set(tool "${CMAKE_COMMAND}" "${plugin}" "${cache}" "-DSHUTTLE_WORKSPACE=${project}")
set(script -P "${shuttle}/cmake/ShuttleTool.cmake")
set(plan ${tool} -DSHUTTLE_ACTION=PLAN ${script})
file(READ "${project}/workspace.json" workspace)
file(READ "${project}/vcpkg.json" manifest)

function(expect_workspace_error reason)
  string(JSON changed SET "${workspace}" ${ARGN})
  file(WRITE "${project}/workspace.json" "${changed}")
  expect_error("${reason}" ${plan})
  file(WRITE "${project}/workspace.json" "${workspace}")
endfunction()

set(
  request
  dependencies
  Widget
  candidates
  0
  request
)
expect_workspace_error("declare features of test-widget in .*vcpkg.json" ${request} [[{"port": "test-widget", "features": ["extra"]}]])
expect_workspace_error("add missing-port to .*vcpkg.json" ${request} [[{"port": "missing-port"}]])
expect_workspace_error(
  "expected 1.0.1"
  dependencies
  Widget
  candidates
  0
  version
  [["1.0.1"]]
)
expect_workspace_error("manifest must name a vcpkg.json file" backends vcpkg manifest [["workspace.json"]])
expect_workspace_error("manifest must name a vcpkg.json file" backends vcpkg manifest [[true]])
expect_workspace_error("no manifest at .*absent/vcpkg.json" backends vcpkg manifest [["absent/vcpkg.json"]])
file(WRITE "${project}/peer/CMakeLists.txt" "add_library(test-peer::test-peer INTERFACE IMPORTED GLOBAL)\n")
expect_workspace_error("conflicting ownership of test-peer" dependencies test-peer [[{"candidates": [{"kind": "local", "path": "peer"}]}]])

run(${tool} -DSHUTTLE_ACTION=CREATE ${script})
string(JSON unrelated SET "${manifest}" description "\"Does not affect the selection\"")
file(WRITE "${project}/vcpkg.json" "${unrelated}")
run(${tool} -DSHUTTLE_ACTION=VERIFY ${script})
string(JSON newer SET "${manifest}" overrides 0 version "\"2.0.0\"")
file(WRITE "${project}/vcpkg.json" "${newer}")
expect_error("changed pin" ${tool} -DSHUTTLE_ACTION=VERIFY ${script})
file(WRITE "${project}/vcpkg.json" "${manifest}")
run(${tool} -DSHUTTLE_ACTION=PREFETCH ${script})

set(build "${work}/build")
run(
  "${CMAKE_COMMAND}"
  -S
  "${project}"
  -B
  "${build}"
  -G
  Ninja
  "-DCMAKE_PROJECT_TOP_LEVEL_INCLUDES=${shuttle}/cmake/ShuttleProvider.cmake"
  "${plugin}"
  "${cache}"
)
run("${CMAKE_COMMAND}" --build "${build}")
foreach(input IN ITEMS vcpkg.json vcpkg-configuration.json)
  file(READ "${project}/${input}" contents)
  # Ninja compares timestamps, which can be coarse.
  execute_process(COMMAND "${CMAKE_COMMAND}" -E sleep 1)
  file(WRITE "${project}/${input}" "${contents}\n")
  execute_process(COMMAND "${CMAKE_COMMAND}" --build "${build}" OUTPUT_VARIABLE log COMMAND_ERROR_IS_FATAL ANY)
  if(NOT log MATCHES "Configured the manifest consumer")
    message(FATAL_ERROR "Changing ${input} did not reconfigure the build: ${log}")
  endif()
endforeach()
