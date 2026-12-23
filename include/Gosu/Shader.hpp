#pragma once

#include <Gosu/Gosu.hpp>
// FIXME: We shouldn't need to include it this way?
#include "../src/OpenGLContext.hpp"
#include <string>
#include <cassert>

namespace Gosu {
  class Shader {
    // FIXME: These MUST BE immutable but strings and C... :'(
    static std::string INTERNAL_VERTEX_SHADER;
    static std::string INTERNAL_FRAGMENT_SHADER;

    public:
      Shader(std::string name = "INTERNAL", std::string vertex_shader = INTERNAL_VERTEX_SHADER, std::string fragment_shader = INTERNAL_FRAGMENT_SHADER, bool required = true);
      ~Shader();
      bool build();
      std::string &name() { return m_name; }
      void use();
      void bind();
      void unbind();
      GLint attribute_location(std::string name);
      GLint uniform_location(std::string name);
      GLenum error();
      std::string& error_message();
    private:
      std::string m_name, m_vertex_shader, m_fragment_shader;
      bool m_required;
      GLuint m_program_id = 0;
      GLenum m_error = 0;
      std::string m_error_message = "";
  };
}
