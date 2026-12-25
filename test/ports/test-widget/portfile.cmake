if("extra" IN_LIST FEATURES)
  file(WRITE "${CURRENT_PACKAGES_DIR}/include/widget.hpp" "constexpr int widget = 21;\n")
endif()
file(
  WRITE "${CURRENT_PACKAGES_DIR}/share/Widget/WidgetConfig.cmake"
  [[
include(CMakeFindDependencyMacro)
find_dependency(Detail CONFIG)
add_library(Widget::Widget INTERFACE IMPORTED)
target_link_libraries(Widget::Widget INTERFACE Detail::Detail)
target_include_directories(Widget::Widget INTERFACE "${CMAKE_CURRENT_LIST_DIR}/../../include")
]]
)
file(WRITE "${CURRENT_PACKAGES_DIR}/share/${PORT}/copyright" "Test fixture\n")
