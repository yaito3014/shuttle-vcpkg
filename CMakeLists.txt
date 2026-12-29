cmake_minimum_required(VERSION 3.24)
project(shuttle_vcpkg LANGUAGES NONE)

include(CTest)
if(BUILD_TESTING)
  set(SHUTTLE_ROOT "${CMAKE_CURRENT_SOURCE_DIR}/../shuttle" CACHE PATH "Shuttle checkout or installed SDK directory")
  add_test(NAME shuttle-vcpkg.integration COMMAND "${CMAKE_COMMAND}" "-Dshuttle=${SHUTTLE_ROOT}" -P "${CMAKE_CURRENT_SOURCE_DIR}/test/Run.cmake")
  add_test(NAME shuttle-vcpkg.manifest COMMAND "${CMAKE_COMMAND}" "-Dshuttle=${SHUTTLE_ROOT}" -P "${CMAKE_CURRENT_SOURCE_DIR}/test/Manifest.cmake")
endif()
