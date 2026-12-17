# Run from the build directory after ISCC has produced the privileged payload.
cmake_minimum_required(VERSION 3.25)
find_program(WINDRES windres REQUIRED)
find_program(CXX g++ REQUIRED)
set(package_dir "${CMAKE_CURRENT_BINARY_DIR}/cpack_artifacts")
set(engine "${package_dir}/Sunshine.Engine.exe")
file(SHA256 "${engine}" engine_digest)
file(STRINGS sunshine_installer.iss version_define REGEX "^#define MyAppVersion " ENCODING UTF-8)
if(NOT version_define MATCHES "^#define MyAppVersion \"([^\"]+)\"$")
    message(FATAL_ERROR "Cannot read the packaged Sunshine version")
endif()
set(setup_version "${CMAKE_MATCH_1}")
get_filename_component(root "${CMAKE_CURRENT_LIST_DIR}/../../.." ABSOLUTE)
configure_file("${CMAKE_CURRENT_LIST_DIR}/setup.rc.in" setup.rc @ONLY)
execute_process(COMMAND "${WINDRES}" --codepage=65001 -O coff -i setup.rc -o setup.res
                COMMAND_ERROR_IS_FATAL ANY)
execute_process(COMMAND "${CXX}" -std=c++20 -Os -static -s -municode -mwindows -Wall -Wextra
                "${CMAKE_CURRENT_LIST_DIR}/setup.cpp" setup.res -o "${package_dir}/Sunshine.exe"
                -lcomctl32 -lole32 -luuid -lshell32 -lbcrypt -lshlwapi
                COMMAND_ERROR_IS_FATAL ANY)
