module Gosu
  # All methods are declared as module_function so that they can be called
  # without the `Gosu.` prefix after `include Gosu` (a common pattern).

  ##
  # @return [Integer] the current framerate, in frames per second.
  module_function def fps
    GosuFFI.check_last_error(GosuFFI.Gosu_fps())
  end

  # @!group Manipulating the current drawing context

  ##
  # Flushes all drawing operations to OpenGL so that Z-ordering can start anew. This is useful for drawing multiple layers that may not have knowledge of each other's Z-ordering, e.g., drawing a HUD on top of the game world or ensuring that a custom cursor is always drawn above everything else.
  #
  # @return [void]
  module_function def flush
    GosuFFI.Gosu_flush()
    GosuFFI.check_last_error
    GosuFFI.check_last_gl_error
  end

  # @!endgroup

  ##
  # @note For long-running games, this counter will eventually wrap around to 0 again.
  #
  # @return [Integer] the number of milliseconds elapsed.
  module_function def milliseconds
    GosuFFI.check_last_error(GosuFFI.Gosu_milliseconds())
  end

  ##
  # @return [String] the name of a neutral font that is available on the current platform.
  #
  # @see Gosu::Font
  # @see Gosu::Image.from_text
  module_function def default_font_name
    GosuFFI.check_last_error(GosuFFI.Gosu_default_font_name())
  end

  ##
  # Returns the user's preferred languages, most preferred first.
  # Expect values such as 'en_US', 'de_DE.UTF-8', 'ja', 'zh-Hans', etc.
  #
  # @return [Array<String>] the user's preferred languages.
  module_function def user_languages
    languages = []
    callback = proc { |data, string| languages << string if string }
    GosuFFI.Gosu_user_languages(callback, nil)
    GosuFFI.check_last_error(languages)
  end

  # @!group Manipulating the current drawing context

  ##
  # Runs the block in a clean OpenGL environment.
  #
  # If a Z-order is given, the block will be scheduled to run between Gosu drawing operations as normal; otherwise, all prior drawing operations will be flushed and the block will be executed immediately.
  #
  # @note Gosu does not provide access to the underlying OpenGL APIs. A gem like ruby-opengl is required to use custom OpenGL drawing code.
  #
  # @note Gosu rendering functions MUST NOT be used within the block, and {gl} MUST be used only within the call tree of {Window#draw}.
  #
  # @return [void]
  # @param z [Float] the Z-order.
  # @yield OpenGL code.
  #
  # @see Window#draw
  # @see https://github.com/gosu/gosu/wiki/Basic-Concepts#z-ordering Z-ordering explained in the Gosu Wiki
  module_function def gl(z = nil, &block)
    raise LocalJumpError, "no block given (yield)" unless block

    if z
      # When given a Z position, Gosu.gl will not call its block immediately, but enqueue it.
      # Ruby exceptions cannot propagate through the C++ code that calls it then, so remember
      # the first exception (and skip the remaining blocks) until Gosu::Window re-raises it.
      wrapped_block = proc do
        block.call unless $gosu_gl_exception
      rescue Exception => e
        $gosu_gl_exception = e
      end
      # To prevent the block from getting GC'd, store it in a global variable which is cleared after Window.draw.
      $gosu_gl_blocks ||= []
      $gosu_gl_blocks << wrapped_block

      GosuFFI.Gosu_gl_z(z, wrapped_block)
    else
      GosuFFI.Gosu_gl(block)
    end

    GosuFFI.check_last_error
  end

  ##
  # Records all drawing operations inside the block and returns the result as a new {Gosu::Image}.
  #
  # @return [Gosu::Image] the rendered drawing operations.
  # @param width [Integer] the width of the recorded image.
  # @param height [Integer] the height of the recorded image.
  # @param retro [true, false] if true, the resulting image will not be interpolated when it is scaled up or down.
  # @param tileable [true, false] if true, the resulting image will not have soft edges when scaled.
  # @yield rendering code.
  #
  # @see record
  # @see Gosu::Image
  module_function def render(width, height, retro: false, tileable: false, &block)
    raise LocalJumpError, "no block given (yield)" unless block

    # Ruby-FFI rescues exceptions in callbacks and re-raises them as soon as the FFI call returns.
    # (It only keeps the exception from the last callback, which is fine for blocks that are called
    # exactly once, like in Gosu.translate.)
    # Here, that would happen before the resulting image could be wrapped and later freed.
    # Remember the exception and raise it ourselves instead.
    exception = nil
    wrapped_block = proc do
      block.call
    rescue Exception => e
      exception = e
    end
    __image = GosuFFI.Gosu_render(width, height, wrapped_block, GosuFFI.image_flags(retro: retro, tileable: tileable))
    GosuFFI.check_last_error
    image = Gosu::Image.new(__image)
    raise exception if exception
    image
  end

  ##
  # Records all drawing operations inside the block as a macro (a special {Gosu::Image}) that can be reused later on.
  # This is useful for rendering larger groups of images (e.g. a tiled map in a game) and then rendering this group with a single call to {Gosu::Image#draw}.
  #
  # @note Because the returned object is not backed by a bitmap texture, there are restrictions on how it can be used. For example, you can not use any color other than {Gosu::Color::WHITE} when drawing the image.
  #
  # @note {draw_line}, {clip_to} and {gl} cannot currently be used inside the block.
  #
  # @note The width and height of the returned image will be the values you passed to {record}, regardless of the area you draw on.
  # It is important to pass accurate values if you plan on calling {Gosu::Image#draw_as_quad} or {Gosu::Image#draw_rot} on the result later.
  #
  # @return [Gosu::Image] the recorded drawing operations.
  # @param width [Integer] the width of the recorded image.
  # @param height [Integer] the height of the recorded image.
  # @yield rendering code.
  #
  # @see render
  # @see Gosu::Image
  module_function def record(width, height, &block)
    raise LocalJumpError, "no block given (yield)" unless block

    # See Gosu.render.
    exception = nil
    wrapped_block = proc do
      block.call
    rescue Exception => e
      exception = e
    end
    __image = GosuFFI.Gosu_record(width, height, wrapped_block)
    GosuFFI.check_last_error
    image = Gosu::Image.new(__image)
    raise exception if exception
    image
  end

  ##
  # Applies a free-form matrix transformation to everything drawn in the block.
  #
  # @return [void]
  # @param m0 [Float]
  # @param m1 [Float]
  # @param m2 [Float]
  # @param m3 [Float]
  # @param m4 [Float]
  # @param m5 [Float]
  # @param m6 [Float]
  # @param m7 [Float]
  # @param m8 [Float]
  # @param m9 [Float]
  # @param m10 [Float]
  # @param m11 [Float]
  # @param m12 [Float]
  # @param m13 [Float]
  # @param m14 [Float]
  # @param m15 [Float]
  # @yield rendering code.
  #
  # @see Window#draw
  # @see rotate
  # @see scale
  # @see translate
  module_function def transform(m0, m1, m2, m3, m4, m5, m6, m7, m8, m9, m10, m11, m12, m13, m14, m15, &block)
    raise LocalJumpError, "no block given (yield)" unless block

    GosuFFI.Gosu_transform(m0, m1, m2, m3, m4, m5, m6, m7, m8, m9, m10, m11, m12, m13, m14, m15, block)
    GosuFFI.check_last_error
  end

  ##
  # Offsets all drawing operations inside the block.
  #
  # @return [void]
  # @param x [Float] the X offset.
  # @param y [Float] the Y offset.
  # @yield rendering code.
  #
  # @see Window#draw
  # @see rotate
  # @see scale
  # @see transform
  module_function def translate(x, y, &block)
    raise LocalJumpError, "no block given (yield)" unless block

    GosuFFI.Gosu_translate(x, y, block)
    GosuFFI.check_last_error
  end

  ##
  # Rotates all drawing operations inside the block.
  #
  # @return [void]
  # @param angle [Float] the rotation angle.
  # @param around_x [Float] the X coordinate of the rotation origin.
  # @param around_y [Float] the Y coordinate of the rotation origin.
  # @yield rendering code.
  #
  # @see Window#draw
  # @see scale
  # @see translate
  # @see transform
  module_function def rotate(angle, around_x = 0, around_y = 0, &block)
    raise LocalJumpError, "no block given (yield)" unless block

    GosuFFI.Gosu_rotate(angle, around_x, around_y, block)
    GosuFFI.check_last_error
  end

  ##
  # Scales all drawing operations inside the block.
  #
  # @overload scale(scale_x, scale_y = scale_x) { ... }
  # @overload scale(scale_x, scale_y, around_x, around_y) { ... }
  #
  # @return [void]
  # @param scale_x [Float] the horizontal scaling factor.
  # @param scale_y [Float] the vertical scaling factor.
  # @param around_x [Float] the X coordinate of the scaling origin.
  # @param around_y [Float] the Y coordinate of the scaling origin.
  # @yield rendering code.
  #
  # @see Window#draw
  # @see rotate
  # @see translate
  # @see transform
  module_function def scale(scale_x, scale_y = scale_x, around_x = 0, around_y = 0, &block)
    raise LocalJumpError, "no block given (yield)" unless block

    GosuFFI.Gosu_scale(scale_x, scale_y, around_x, around_y, block)
    GosuFFI.check_last_error
  end

  ##
  # Masks the drawing area inside the block.
  #
  # @return [void]
  # @param x [Float] the X coordinate of the top left corner,.
  # @param y [Float] the Y coordinate of the top left corner.
  # @param width [Float] the width of the clipping area.
  # @param height [Float] the height of the clipping area.
  # @yield rendering code.
  #
  # @see Window#draw
  module_function def clip_to(x, y, width, height, &block)
    raise LocalJumpError, "no block given (yield)" unless block

    GosuFFI.Gosu_clip_to(x, y, width, height, block)
    GosuFFI.check_last_error
  end

  # @!endgroup

  ##
  # Returns whether the button `id` is currently pressed. Button states are updated once per tick, so repeated calls during the same tick will always yield the same result.
  #
  # @return [true, false] whether the button is currently pressed.
  # @param id [Integer] the button's platform-defined id.
  #
  # @see Window#button_down
  # @see Window#button_up
  module_function def button_down?(id)
    GosuFFI.check_last_error(GosuFFI.Gosu_button_down(id))
  end

  ##
  # Returns the value for the specified gamepad axis in the range -1.0..1.0 for joysticks and 0.0..1.0 for triggers.
  #
  # @example
  #   Gosu.axis(Gosu::GP_0_LEFT_STICK_Y_AXIS) #=> 0.75
  #
  # @return [Float]
  # @param id [Integer]
  module_function def axis(id)
    GosuFFI.check_last_error(GosuFFI.Gosu_axis(id))
  end

  ##
  # Returns the character a button usually produces, if any.
  #
  # @note For real text input, look at {TextInput} instead.
  #
  # @return [String?] the character the button usually produces.
  # @param id [Integer] the button's platform-defined id.
  #
  # @see char_to_button_id
  # @see Window#text_input
  # @see TextInput
  module_function def button_id_to_char(id)
    GosuFFI.check_last_error(GosuFFI.Gosu_button_id_to_char(id))
  end

  ##
  # Returns the button that usually produces a character, if any.
  #
  # @return [Integer?] the button that usually produces the character.
  # @param char [String] the character to query.
  #
  # @see button_id_to_char
  # @see Window#text_input
  # @see TextInput
  module_function def char_to_button_id(char)
    GosuFFI.check_last_error(GosuFFI.Gosu_button_char_to_id(char))
  end

  ##
  # Returns the name of a `Gosu::KB_*` constant. Returns nil if no name is found.
  #
  # @example
  #   Gosu.button_name(Gosu::KB_SPACE) #=> "Space"
  #
  # @return [String, nil]
  # @param id [Integer]
  module_function def button_name(id)
    GosuFFI.check_last_error(GosuFFI.Gosu_button_name(id))
  end

  ##
  # Returns the name for gamepad at `index` or nil if there is no connected at the specified index.
  #
  # @example
  #   Gosu.gamepad_name(0) #=> "PS4 Controller"
  #
  # @return [String, nil]
  # @param index [Integer]
  module_function def gamepad_name(index)
    GosuFFI.check_last_error(GosuFFI.Gosu_gamepad_name(index))
  end

  ##
  # Returns the contents of the clipboard as plain text, or an empty string if none is available.
  #
  # @return [String]
  module_function def clipboard
    GosuFFI.check_last_error(GosuFFI.Gosu_clipboard())
  end

  ##
  # Replaces the contents of the clipboard with the given string.
  #
  # @return [nil]
  def self.clipboard=(text)
    GosuFFI.Gosu_set_clipboard(text)
    GosuFFI.check_last_error
  end

  # @!group Drawing primitives

  ##
  # Draws a line from one point to another---inconsistently.
  #
  # @note OpenGL lines are not reliable at all and may have a missing pixel at the start or end point. Relying on your machine's behavior can only end in tears. Recommended for debugging purposes only.
  #
  # @return [void]
  # @param x1 [Float] the X coordinate of the start point.
  # @param y1 [Float] the Y coordinate of the start point.
  # @param c1 [Gosu::Color] the color of the start point.
  # @param x2 [Float] the X coordinate of the end point.
  # @param y2 [Float] the Y coordinate of the end point.
  # @param c2 [Gosu::Color] the color of the end point.
  # @param z [Float] the Z-order.
  # @param mode [:default, :additive] the blending mode to use.
  #
  # @see draw_triangle
  # @see draw_quad
  # @see https://github.com/gosu/gosu/wiki/Basic-Concepts#drawing-with-colours Drawing with colors, explained in the Gosu Wiki
  # @see https://github.com/gosu/gosu/wiki/Basic-Concepts#z-ordering Z-ordering explained in the Gosu Wiki
  module_function def draw_line(x1, y1, c1, x2, y2, c2, z = 0, mode = :default)
    GosuFFI.check_last_error if not
      GosuFFI.Gosu_draw_line(x1, y1, GosuFFI.color_to_uint32(c1), x2, y2, GosuFFI.color_to_uint32(c2), z, GosuFFI.blend_mode(mode))
  end

  ##
  # Draws a triangle.
  #
  # @return [void]
  # @param x1 [Float] the X coordinate of the first vertex.
  # @param y1 [Float] the Y coordinate of the first vertex.
  # @param c1 [Gosu::Color] the color of the first vertex.
  # @param x2 [Float] the X coordinate of the second vertex.
  # @param y2 [Float] the Y coordinate of the second vertex.
  # @param c2 [Gosu::Color] the color of the second vertex.
  # @param x3 [Float] the X coordinate of the third vertex.
  # @param y3 [Float] the Y coordinate of the third vertex.
  # @param c3 [Gosu::Color] the color of the third vertex.
  # @param z [Float] the Z-order.
  # @param mode [:default, :additive] the blending mode to use.
  #
  # @see draw_line
  # @see draw_rect
  # @see draw_quad
  # @see https://github.com/gosu/gosu/wiki/Basic-Concepts#drawing-with-colours Drawing with colors, explained in the Gosu Wiki
  # @see https://github.com/gosu/gosu/wiki/Basic-Concepts#z-ordering Z-ordering explained in the Gosu Wiki
  module_function def draw_triangle(x1, y1, c1, x2, y2, c2, x3, y3, c3, z = 0, mode = :default)
    GosuFFI.check_last_error if not
      GosuFFI.Gosu_draw_triangle(x1, y1, GosuFFI.color_to_uint32(c1), x2, y2, GosuFFI.color_to_uint32(c2),
                                 x3, y3, GosuFFI.color_to_uint32(c3), z, GosuFFI.blend_mode(mode))
  end

  ##
  # Draws a quad (actually two triangles).
  #
  # @return [void]
  # @param x1 [Float] the X coordinate of the first vertex.
  # @param y1 [Float] the Y coordinate of the first vertex.
  # @param c1 [Gosu::Color] the color of the first vertex.
  # @param x2 [Float] the X coordinate of the second vertex.
  # @param y2 [Float] the Y coordinate of the second vertex.
  # @param c2 [Gosu::Color] the color of the second vertex.
  # @param x3 [Float] the X coordinate of the third vertex.
  # @param y3 [Float] the Y coordinate of the third vertex.
  # @param c3 [Gosu::Color] the color of the third vertex.
  # @param x4 [Float] the X coordinate of the fourth vertex.
  # @param y4 [Float] the Y coordinate of the fourth vertex.
  # @param c4 [Gosu::Color] the color of the fourth vertex.
  # @param z [Float] the Z-order.
  # @param mode [:default, :additive] the blending mode to use.
  #
  # @see draw_line
  # @see draw_triangle
  # @see draw_rect
  # @see https://github.com/gosu/gosu/wiki/Basic-Concepts#drawing-with-colours Drawing with colors, explained in the Gosu Wiki
  # @see https://github.com/gosu/gosu/wiki/Basic-Concepts#order-of-corners The order of corners explained in the Gosu Wiki
  # @see https://github.com/gosu/gosu/wiki/Basic-Concepts#z-ordering Z-ordering explained in the Gosu Wiki
  module_function def draw_quad(x1, y1, c1, x2, y2, c2,
                                x3, y3, c3, x4, y4, c4,
                                z = 0, mode = :default)
    GosuFFI.check_last_error if not
      GosuFFI.Gosu_draw_quad(x1, y1, GosuFFI.color_to_uint32(c1), x2, y2, GosuFFI.color_to_uint32(c2),
                             x3, y3, GosuFFI.color_to_uint32(c3), x4, y4, GosuFFI.color_to_uint32(c4),
                             z, GosuFFI.blend_mode(mode))
  end

  ##
  # Draws a rectangle (actually a quad, or two triangles).
  #
  # @return [void]
  # @param x [Float] the X coordinate of the rectangle’s top left corner.
  # @param y [Float] the Y coordinate of the rectangle’s top left corner.
  # @param width [Float] the width of the rectangle.
  # @param height [Float] the height of the rectangle.
  # @param c [Gosu::Color] the color of the rectangle.
  # @param z [Float] the Z-order.
  # @param mode [:default, :additive] the blending mode to use.
  #
  # @see draw_line
  # @see draw_triangle
  # @see draw_quad
  # @see https://github.com/gosu/gosu/wiki/Basic-Concepts#drawing-with-colours Drawing with colors, explained in the Gosu Wiki
  # @see https://github.com/gosu/gosu/wiki/Basic-Concepts#order-of-corners The order of corners explained in the Gosu Wiki
  # @see https://github.com/gosu/gosu/wiki/Basic-Concepts#z-ordering Z-ordering explained in the Gosu Wiki
  module_function def draw_rect(x, y, width, height, c, z = 0, mode = :default)
    GosuFFI.check_last_error if not
      GosuFFI.Gosu_draw_rect(x, y, width, height, GosuFFI.color_to_uint32(c), z, GosuFFI.blend_mode(mode))
  end

  # @!endgroup

  ##
  # @return [Float] the X component of a vector of angle theta and magnitude r, or the horizontal distance covered by moving r pixels in the direction given by theta.
  # @param theta [Float]
  # @param r [Float]
  module_function def offset_x(theta, r)
    GosuFFI.check_last_error(GosuFFI.Gosu_offset_x(theta, r))
  end

  ##
  # @return [Float] the Y component of a vector of angle theta and magnitude r, or the vertical distance covered by moving r pixels in the direction given by theta.
  # @param theta [Float]
  # @param r [Float]
  module_function def offset_y(theta, r)
    GosuFFI.check_last_error(GosuFFI.Gosu_offset_y(theta, r))
  end

  ##
  # @return [Float] the distance from (x1, y1) to (x2, y2).
  # @param x1 [Float]
  # @param y1 [Float]
  # @param x2 [Float]
  # @param y2 [Float]
  module_function def distance(x1, y1, x2, y2)
    GosuFFI.check_last_error(GosuFFI.Gosu_distance(x1, y1, x2, y2))
  end

  ##
  # @return [Float] the angular distance from (x1, y1) to (x1, y2) in degrees, where 0.0 is up. Returns 0 if both points are equal.
  # @param x1 [Float]
  # @param y1 [Float]
  # @param x2 [Float]
  # @param y2 [Float]
  module_function def angle(x1, y1, x2, y2)
    GosuFFI.check_last_error(GosuFFI.Gosu_angle(x1, y1, x2, y2))
  end

  ##
  # @return [Float] the shortest angular distance from angle1 to angle2. This can be negative if counter-clockwise rotation would yield a shorter distance.
  # @param angle1 [Float]
  # @param angle2 [Float]
  module_function def angle_diff(angle1, angle2)
    GosuFFI.check_last_error(GosuFFI.Gosu_angle_diff(angle1, angle2))
  end

  ##
  # @return [Float] a random number in the range [min; max).
  # @param min [Float] the minimum value, inclusive.
  # @param max [Float] the maximum value, exclusive.
  module_function def random(min, max)
    GosuFFI.check_last_error(GosuFFI.Gosu_random(min, max))
  end

  ##
  # @return [Integer] the maximum width (in 'points') that is available for a non-fullscreen Window.
  # All windows larger than this size will automatically be shrunk to fit.
  # @param window [Gosu::Window, nil] The result describes the screen on which the window is shown, or the primary screen if no window is given.
  module_function def available_width(window = nil)
    if window.nil?
      GosuFFI.check_last_error(GosuFFI.Gosu_available_width(nil))
    else
      raise TypeError, "Instance of Gosu::Window or nil expected, got: #{window.class}" if not window.is_a? Gosu::Window
      GosuFFI.check_last_error(GosuFFI.Gosu_available_width(window.__pointer))
    end
  end

  ##
  # @return [Integer] the maximum height (in 'points') that is available for a non-fullscreen Window.
  # All windows larger than this size will automatically be shrunk to fit.
  # @param (see available_width)
  module_function def available_height(window = nil)
    if window.nil?
      GosuFFI.check_last_error(GosuFFI.Gosu_available_height(nil))
    else
      raise TypeError, "Instance of Gosu::Window or nil expected, got: #{window.class}" if not window.is_a? Gosu::Window
      GosuFFI.check_last_error(GosuFFI.Gosu_available_height(window.__pointer))
    end
  end

  ##
  # @return [Integer] the width (in pixels) of a screen.
  # @param (see available_width)
  module_function def screen_width(window = nil)
    if window.nil?
      GosuFFI.check_last_error(GosuFFI.Gosu_screen_width(nil))
    else
      raise TypeError, "Instance of Gosu::Window or nil expected, got: #{window.class}" if not window.is_a? Gosu::Window
      GosuFFI.check_last_error(GosuFFI.Gosu_screen_width(window.__pointer))
    end
  end

  ##
  # @return [Integer] the height (in pixels) of a screen.
  # @param (see available_width)
  module_function def screen_height(window = nil)
    if window.nil?
      GosuFFI.check_last_error(GosuFFI.Gosu_screen_height(nil))
    else
      raise TypeError, "Instance of Gosu::Window or nil expected, got: #{window.class}" if not window.is_a? Gosu::Window
      GosuFFI.check_last_error(GosuFFI.Gosu_screen_height(window.__pointer))
    end
  end

  # TODO: Move implementation from C++ to Ruby.
  # (Note: YARD fails to parse module_function methods whose body only contains a comment.)

  # @private
  module_function def enable_undocumented_retrofication
  end
end
