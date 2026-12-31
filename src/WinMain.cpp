#include <Gosu/Platform.hpp>
#if defined(GOSU_IS_WIN)

#include <cstdlib> // for __argc, __argv
#include <exception>
#include <windows.h>

// Opt into the modern look for message boxes:
// https://learn.microsoft.com/en-us/windows/win32/controls/cookbook-overview
#if defined(_MSC_VER)
#pragma comment(linker, "\"/manifestdependency:type='win32' " \
    "name='Microsoft.Windows.Common-Controls' version='6.0.0.0' " \
    "processorArchitecture='*' publicKeyToken='6595b64144ccf1df' language='*'\"")
#endif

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
