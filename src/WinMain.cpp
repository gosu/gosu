#include <Gosu/Platform.hpp>
#if defined(GOSU_IS_WIN)

#include <cstdlib> // for __argc, __argv
#include <exception>
#include <windows.h>

int main(int argc, char* argv[]);

int WINAPI WinMain(HINSTANCE, HINSTANCE, LPSTR, int)
{
    try {
        // The C runtime has already parsed the command line for us:
        // https://learn.microsoft.com/en-us/cpp/c-runtime-library/argc-argv-wargv
        return main(__argc, __argv);
    } catch (const std::exception& e) {
        ::MessageBoxA(0, e.what(), "Error", MB_OK | MB_ICONERROR);
        return EXIT_FAILURE;
    }
}

#endif
