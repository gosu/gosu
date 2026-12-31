cmake_minimum_required(VERSION 3.28.3)

project(TextInput)

add_executable(TextInputExample
        TextInput.cpp)

# Gosu's own examples have to be built into the parent directory so that they
# can find the shared 'media' directory.
# You do not have to do this in your own Gosu projects.
get_filename_component(PARENT_DIR ${CMAKE_CURRENT_SOURCE_DIR} PATH CACHE)
set_target_properties(TextInputExample PROPERTIES RUNTIME_OUTPUT_DIRECTORY ${PARENT_DIR})

if (NOT TARGET Gosu::Gosu)
    find_package(Gosu REQUIRED)
endif ()
target_link_libraries(TextInputExample Gosu::Gosu)

# Copy SDL3.dll next to the EXE so that Windows can find it (does nothing on other platforms).
# https://cmake.org/cmake/help/latest/manual/cmake-generator-expressions.7.html#genex:TARGET_RUNTIME_DLLS
add_custom_command(TARGET TextInputExample POST_BUILD
        COMMAND ${CMAKE_COMMAND} -E copy -t $<TARGET_FILE_DIR:TextInputExample> $<TARGET_RUNTIME_DLLS:TextInputExample>
        COMMAND_EXPAND_LISTS)
