# stashcc — C++ client for stash.cc.cd / klien C++ untuk stash.cc.cd.
# Header-only interface library; the only dependency is libcurl.
# Library interface header-only; satu-satunya dependency adalah libcurl.
cmake_minimum_required(VERSION 3.18)
project(stashcc VERSION 1.0.0 LANGUAGES CXX)

find_package(CURL REQUIRED)

add_library(stashcc INTERFACE)
add_library(stashcc::stashcc ALIAS stashcc)

target_include_directories(stashcc INTERFACE
    $<BUILD_INTERFACE:${CMAKE_CURRENT_SOURCE_DIR}/include>
    $<INSTALL_INTERFACE:include>)
target_compile_features(stashcc INTERFACE cxx_std_17)
target_link_libraries(stashcc INTERFACE CURL::libcurl)
