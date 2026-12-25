file(WRITE "${CURRENT_PACKAGES_DIR}/include/detail.hpp" "constexpr int detail = 21;\n")
file(
  WRITE "${CURRENT_PACKAGES_DIR}/share/Detail/DetailConfig.cmake"
  [[
add_library(Detail::Detail INTERFACE IMPORTED)
target_include_directories(Detail::Detail INTERFACE "${CMAKE_CURRENT_LIST_DIR}/../../include")
]]
)
file(WRITE "${CURRENT_PACKAGES_DIR}/share/${PORT}/copyright" "Test fixture\n")
