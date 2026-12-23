#ifndef GOSU_OPENGLCONTEXT_HPP
#define GOSU_OPENGLCONTEXT_HPP

#include <Gosu/Platform.hpp>
#include <Gosu/Utility.hpp>

#if defined(GOSU_IS_IPHONE) && defined(GOSU_IS_OPENGLES)
#include <OpenGLES/ES1/gl.h>
#include <OpenGLES/ES1/glext.h>
#elif defined(GOSU_IS_OPENGLES)
#include <SDL3/SDL.h>
#include <SDL3/SDL_opengles2_gl2.h>
#include <SDL3/SDL_opengles2_gl2ext.h>
#else
#include <SDL3/SDL.h>
#include <SDL3/SDL_opengl.h>
#endif

#if defined(GOSU_IS_IPHONE) && defined(GOSU_IS_OPENGLES)
#define GOSU_LOAD_GL_EXT(fn, type) static auto fn = fn##OES
#define GOSU_GL_CONST(name) name##_OES
#define GOSU_GL_DEPTH_COMPONENT GL_DEPTH_COMPONENT16_OES
#else
#define GOSU_LOAD_GL_EXT(fn, type)                                                                 \
    static auto fn = reinterpret_cast<type>(SDL_GL_GetProcAddress(#fn));                           \
    if ((fn) == nullptr) {                                                                         \
        throw std::runtime_error("Unable to load " #fn);                                           \
    }
#define GOSU_GL_CONST(name) name
#define GOSU_GL_DEPTH_COMPONENT GL_DEPTH_COMPONENT
#endif

#include <mutex>

namespace Gosu
{
    /// Recursive lock/RAII class that makes an OpenGL context the current context, and prevents
    /// other threads from taking over the context until this instance is destroyed.
    class OpenGLContext : Noncopyable
    {
        std::unique_lock<std::mutex> m_lock;

    public:
        /// Makes an OpenGL context current. The very first call of this constructor may throw, all
        /// other calls can only block.
        explicit OpenGLContext(bool for_rendering_to_window = false);
        ~OpenGLContext();

#ifndef GOSU_IS_IPHONE
        // SDL does not allow creation of OpenGL contexts without creating an SDL_Window first.
        // Therefore, this class internally creates a global SDL_Window, and derives OpenGL contexts
        // from it. The Gosu::Window implementation can then show and hide this single SDL_Window
        // to simulate the window lifecycle.
        static SDL_Window* shared_sdl_window();
#endif
    };
}

#endif
