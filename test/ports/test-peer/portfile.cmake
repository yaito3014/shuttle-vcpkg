file(WRITE "${CURRENT_PACKAGES_DIR}/include/peer.hpp" "constexpr int peer = 21;\n")
file(
  WRITE "${CURRENT_PACKAGES_DIR}/share/Peer/PeerConfig.cmake"
  [[
add_library(Peer::Peer INTERFACE IMPORTED)
target_include_directories(Peer::Peer INTERFACE "${CMAKE_CURRENT_LIST_DIR}/../../include")
]]
)
file(WRITE "${CURRENT_PACKAGES_DIR}/share/${PORT}/copyright" "Test fixture\n")
