#include <Gosu/Shader.hpp>
#include <SDL3/SDL_opengl.h>

namespace Gosu {
  std::string Shader::INTERNAL_VERTEX_SHADER =
R"(#version 330 core

layout(location = 0) in vec3 attr_position;
layout(location = 1) in vec2 attr_texcoord;
layout(location = 2) in vec4 attr_color;

out vec3 vertex_position;
out vec2 vertex_texcoord;
out vec4 vertex_color;

void main() {
  vertex_position = attr_position;
  vertex_texcoord = attr_texcoord;
  // DEBUG: use attr_color once we got stuff renderering onscreen again.
  vertex_color = vec4(1.0, 1.0, 1.0, 1.0); //attr_color;

  gl_Position = vec4(attr_position, 1.0);
}
)";
  std::string Shader::INTERNAL_FRAGMENT_SHADER =
R"(#version 330 core

// in vec3 vertex_position;
in vec2 vertex_texcoord;
in vec4 vertex_color;

uniform sampler2D active_texture;
uniform bool has_texture;

out vec4 fragment_color;
void main() {
  if (has_texture) {
    fragment_color = vertex_color * texture(active_texture, vertex_texcoord);
  } else {
    fragment_color = vertex_color;
  }
}
)";
}

Gosu::Shader::Shader(std::string name, std::string vertex_shader, std::string fragment_shader, bool required)
{
  m_name = name;
  m_vertex_shader = vertex_shader;
  m_fragment_shader = fragment_shader;
  m_required = required;

  puts(m_name.c_str());
  puts(m_vertex_shader.c_str());
  puts(m_fragment_shader.c_str());
}

Gosu::Shader::~Shader()
{
  GOSU_LOAD_GL_EXT(glDeleteProgram, PFNGLDELETEPROGRAMPROC);

  glDeleteProgram(m_program_id);
}

bool Gosu::Shader::build()
{
  GOSU_LOAD_GL_EXT(glCreateShader, PFNGLCREATESHADERPROC);
  GOSU_LOAD_GL_EXT(glShaderSource, PFNGLSHADERSOURCEPROC);
  GOSU_LOAD_GL_EXT(glCompileShader, PFNGLCOMPILESHADERPROC);
  GOSU_LOAD_GL_EXT(glGetShaderiv, PFNGLGETSHADERIVPROC);
  GOSU_LOAD_GL_EXT(glGetShaderInfoLog, PFNGLGETSHADERINFOLOGPROC);
  GOSU_LOAD_GL_EXT(glCreateProgram, PFNGLCREATEPROGRAMPROC);
  GOSU_LOAD_GL_EXT(glAttachShader, PFNGLATTACHSHADERPROC);
  GOSU_LOAD_GL_EXT(glLinkProgram, PFNGLLINKPROGRAMPROC);
  GOSU_LOAD_GL_EXT(glGetProgramiv, PFNGLGETPROGRAMIVPROC);
  GOSU_LOAD_GL_EXT(glGetProgramInfoLog, PFNGLGETPROGRAMINFOLOGPROC);
  GOSU_LOAD_GL_EXT(glDeleteShader, PFNGLDELETESHADERPROC);

  int result, log_length;

  //--- VERTEX
  puts("COMPILING VERTEX SHADER...");
  GLuint vert_shader = glCreateShader(GL_VERTEX_SHADER);
  const char *vert_source = m_vertex_shader.c_str();
  glShaderSource(vert_shader, 1, &vert_source, nullptr);
  glCompileShader(vert_shader);

  glGetShaderiv(vert_shader, GL_COMPILE_STATUS, &result);
  glGetShaderiv(vert_shader, GL_INFO_LOG_LENGTH, &log_length);

  if (result == 0 || log_length > 0)
  {
    std::string error_buffer;
    error_buffer.resize(log_length);
    glGetShaderInfoLog(vert_shader, log_length, nullptr, &error_buffer[0]);
    puts(error_buffer.c_str());
    return false;
  }

  puts("VERTEX COMPLETE.");

  //--- FRAGMENT
  puts("COMPILING FRAGMENT SHADER...");
  GLuint frag_shader = glCreateShader(GL_FRAGMENT_SHADER);
  const char *frag_source = m_fragment_shader.c_str();
  glShaderSource(frag_shader, 1, &frag_source, nullptr);
  glCompileShader(frag_shader);

  glGetShaderiv(frag_shader, GL_COMPILE_STATUS, &result);
  glGetShaderiv(frag_shader, GL_INFO_LOG_LENGTH, &log_length);

  if (result == 0 || log_length > 0)
  {
    std::string error_buffer;
    error_buffer.resize(log_length);
    glGetShaderInfoLog(frag_shader, log_length, nullptr, &error_buffer[0]);
    puts(error_buffer.c_str());
    return false;
  }

  puts("VERTEX FRAGMENT COMPLETE.");

  puts("LINKING SHADER PROGRAM...");
  m_program_id = glCreateProgram();
  glAttachShader(m_program_id, vert_shader);
  glAttachShader(m_program_id, frag_shader);
  glLinkProgram(m_program_id);

  glGetProgramiv(m_program_id, GL_LINK_STATUS, &result);
  glGetProgramiv(m_program_id, GL_INFO_LOG_LENGTH, &log_length);

  if (result == 0 || log_length > 0)
  {
    std::string error_buffer;
    error_buffer.resize(log_length);
    puts("ERROR!!!");
    glGetProgramInfoLog(m_program_id, log_length, nullptr, &error_buffer[0]);
    puts(error_buffer.c_str());
    printf("PROGRAMID: %d\n", m_program_id);
    return false;
  }

  glDeleteShader(vert_shader);
  glDeleteShader(frag_shader);

  puts("SHADER LINKED AND READY!");

  return true;
}

void Gosu::Shader::use()
{
  use();
}

void Gosu::Shader::bind() {
  assert(m_program_id != 0);

  GOSU_LOAD_GL_EXT(glUseProgram, PFNGLUSEPROGRAMPROC);
  glUseProgram(m_program_id);
}

void Gosu::Shader::unbind() {
  GOSU_LOAD_GL_EXT(glUseProgram, PFNGLUSEPROGRAMPROC);
  glUseProgram(0);
}

GLint Gosu::Shader::attribute_location(std::string name)
{
  GOSU_LOAD_GL_EXT(glGetAttribLocation, PFNGLGETATTRIBLOCATIONPROC);

  return glGetAttribLocation(m_program_id, name.c_str());
}

GLint Gosu::Shader::uniform_location(std::string name)
{
  GOSU_LOAD_GL_EXT(glGetUniformLocation, PFNGLGETUNIFORMLOCATIONPROC);

  return glGetUniformLocation(m_program_id, name.c_str());
}

GLenum Gosu::Shader::error()
{
  return m_error;
}

std::string& Gosu::Shader::error_message()
{
  return m_error_message;
}
