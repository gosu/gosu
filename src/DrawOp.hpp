#pragma once

#include "GraphicsImpl.hpp"
#include "RenderState.hpp"
#include "TexChunk.hpp"
#include <Gosu/Color.hpp>
#include <Gosu/GraphicsBase.hpp>
#include <Gosu/Shader.hpp>
#include <algorithm>
#include <cassert>

// FIXME because windows is... complicated. :(
#include <SDL3/SDL_opengl.h>
#include <memory>
#include <stdexcept>

namespace Gosu
{
    struct DrawOp
    {
        // For sorting before drawing the queue.
        ZPos z;

        RenderState render_state;
        // Only set if render_state.tex_name != NO_TEXTURE
        GLfloat top = 0, left = 0, bottom = 0, right = 0;
        // Used to keep TexChunk rectangles on shared textures alive until the end of the frame.
        std::shared_ptr<const Rect> rect_handle;

        // TODO: Merge with Gosu::ArrayVertex.
        struct Vertex
        {
            float x = 0, y = 0;
            Color c;
            Vertex() {}
            Vertex(float x, float y, Color c) : x(x), y(y), c(c) {}
        };
        Vertex vertices[4];

        // Number of vertices used, or: complement index of code block
        int vertices_or_block_index;

        void perform(const DrawOp* next) const
        {
            // This should not be called on GL code ops.
            assert (vertices_or_block_index >= 2);
            assert (vertices_or_block_index <= 4);

            static const unsigned MAX_AUTOGROUP = 24;

            static int sprite_counter = 0;
            static float sprite_vertices[12 * MAX_AUTOGROUP];
            static float sprite_texcoords[12 * MAX_AUTOGROUP];
            static unsigned sprite_colors[6 * MAX_AUTOGROUP];

            static GLuint vao;
            static GLuint bo_vert, bo_uv, bo_color;
            static Shader shader;

            GOSU_LOAD_GL_EXT(glGenVertexArrays, PFNGLGENVERTEXARRAYSPROC);
            GOSU_LOAD_GL_EXT(glBindVertexArray, PFNGLBINDVERTEXARRAYPROC);
            GOSU_LOAD_GL_EXT(glGenBuffers, PFNGLGENBUFFERSPROC);
            GOSU_LOAD_GL_EXT(glBindBuffer, PFNGLBINDBUFFERPROC);
            GOSU_LOAD_GL_EXT(glBufferData, PFNGLBUFFERDATAPROC);
            GOSU_LOAD_GL_EXT(glEnableVertexAttribArray, PFNGLENABLEVERTEXATTRIBARRAYPROC);
            GOSU_LOAD_GL_EXT(glVertexAttribPointer, PFNGLVERTEXATTRIBPOINTERPROC);

            // iPhone specific setup
            static bool is_setup = false;
            if (!is_setup) {
                glGenVertexArrays(1, &vao);
                GLuint buffs[3];
                glGenBuffers(3, buffs);
                bo_vert = buffs[0]; bo_uv = buffs[1]; bo_color = buffs[2];
                shader.build();
                // Sets up pointers and enables states needed for using vertex arrays and textures
                // glVertexPointer(2, GL_FLOAT, 0, sprite_vertices);
                // glEnableClientState(GL_VERTEX_ARRAY);
                // glTexCoordPointer(2, GL_FLOAT, 0, sprite_texcoords);
                // glEnableClientState(GL_TEXTURE_COORD_ARRAY);
                // // TODO: See if I can somehow change the format of the color pointer, or maybe
                // // change the internal color representation on iOS.
                // glColorPointer(4, GL_UNSIGNED_BYTE, 0, sprite_colors);
                // glEnableClientState(GL_COLOR_ARRAY);

                is_setup = true;
            }

            if (render_state.texture) {
                sprite_texcoords[sprite_counter * 12 +  0] = left;
                sprite_texcoords[sprite_counter * 12 +  1] = top;
                sprite_texcoords[sprite_counter * 12 +  2] = right;
                sprite_texcoords[sprite_counter * 12 +  3] = top;
                sprite_texcoords[sprite_counter * 12 +  4] = left;
                sprite_texcoords[sprite_counter * 12 +  5] = bottom;

                sprite_texcoords[sprite_counter * 12 +  6] = right;
                sprite_texcoords[sprite_counter * 12 +  7] = top;
                sprite_texcoords[sprite_counter * 12 +  8] = left;
                sprite_texcoords[sprite_counter * 12 +  9] = bottom;
                sprite_texcoords[sprite_counter * 12 + 10] = right;
                sprite_texcoords[sprite_counter * 12 + 11] = bottom;
            }

            for (int i = 0; i < 3; ++i) {
                sprite_vertices[sprite_counter * 12 + i * 2 + 0] = vertices[i].x;
                sprite_vertices[sprite_counter * 12 + i * 2 + 1] = vertices[i].y;
                sprite_colors[sprite_counter * 6 + i]            = vertices[i].c.abgr();
            }
            for (int i = 0; i < 3; ++i) {
                sprite_vertices[sprite_counter * 12 + 6 + i * 2 + 0] = vertices[i + 1].x;
                sprite_vertices[sprite_counter * 12 + 6 + i * 2 + 1] = vertices[i + 1].y;
                sprite_colors[sprite_counter * 6 + 3 + i]            = vertices[i + 1].c.abgr();
            }

            ++sprite_counter;
            if (sprite_counter == MAX_AUTOGROUP || next == 0
                || !(next->render_state == render_state)) {
                shader.bind();
                glBindVertexArray(vao);

                // Upload data to gpu
                glBindBuffer(GL_ARRAY_BUFFER, bo_vert);
                glBufferData(GL_ARRAY_BUFFER, 12 * MAX_AUTOGROUP * sizeof(float), sprite_vertices, GL_DYNAMIC_DRAW);
                GLint v = shader.attribute_location("attr_position");
                // assert(v >= 0);
                glEnableVertexAttribArray(v);
                glVertexAttribPointer(v, 3, GL_FLOAT, GL_FALSE, 0, nullptr);

                glBindBuffer(GL_ARRAY_BUFFER, bo_uv);
                glBufferData(GL_ARRAY_BUFFER, 12 * MAX_AUTOGROUP * sizeof(float), sprite_texcoords, GL_DYNAMIC_DRAW);
                v = shader.attribute_location("attr_texcoord");
                // assert(v >= 0);
                glVertexAttribPointer(v, 2, GL_FLOAT, GL_FALSE, 0, nullptr);
                glEnableVertexAttribArray(v);

                glBindBuffer(GL_ARRAY_BUFFER, bo_color);
                glBufferData(GL_ARRAY_BUFFER, 6 * MAX_AUTOGROUP * sizeof(float), sprite_colors, GL_DYNAMIC_DRAW);
                v = shader.attribute_location("attr_color");
                // assert(v >= 0);
                glVertexAttribPointer(v, 4, GL_FLOAT, GL_FALSE, 0, nullptr);
                glEnableVertexAttribArray(v);

                glDrawArrays(GL_TRIANGLES, 0, 6 * sprite_counter);
                sprite_counter = 0;

                glBindVertexArray(0);
                shader.unbind();
            }
        }

        void compile_to(VertexArrays& vas) const
        {
            // Copy vertex data and apply & forget about the transform.
            // This is important because the pointed-to transform will be gone by the next
            // frame anyway.
            ArrayVertex result[4];
            for (int i = 0; i < 4; ++i) {
                // Triangles are turned into quads by repeating the last vertex.
                // This allows us to use the same array for both triangles and quads.
                // (This is also why draw_line does not work inside macros right now.)
                const Vertex& vertex = vertices[std::min(i, vertices_or_block_index - 1)];
                double x = vertex.x;
                double y = vertex.y;
                render_state.transform->apply(x, y);
                result[i].vertices[0] = static_cast<float>(x);
                result[i].vertices[1] = static_cast<float>(y);
                result[i].vertices[2] = 0;
                result[i].color       = vertex.c.abgr();
            }
            RenderState va_render_state = render_state;
            va_render_state.transform   = 0;

            result[0].tex_coords[0] = left;
            result[0].tex_coords[1] = top;
            result[1].tex_coords[0] = right;
            result[1].tex_coords[1] = top;
            result[2].tex_coords[0] = right;
            result[2].tex_coords[1] = bottom;
            result[3].tex_coords[0] = left;
            result[3].tex_coords[1] = bottom;

            if (vas.empty() || vas.back().render_state != va_render_state) {
                vas.emplace_back().render_state = va_render_state;
            }

            vas.back().vertices.insert(vas.back().vertices.end(), result, result + 4);
        }
    };
}
