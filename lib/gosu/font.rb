module Gosu
  ##
  # A Font can be used to draw text on a Window object very flexibly.
  # Fonts are ideal for small texts that change regularly.
  # For large, static texts you should use {Gosu::Image.from_text}.
  class Font
    ##
    # Load a font from the system fonts or a file.
    #
    # @param height [Integer] the height of the font, in pixels.
    # @param name [String] the name of a system font, or a path to a TrueType Font (TTF) file. A path must contain at least one '/' or '.' character to distinguish it from a system font.
    # @param bold [true, false]
    # @param italic [true, false]
    # @param underline [true, false]
    def initialize(height, name: Gosu.default_font_name, bold: false, italic: false, underline: false)
      __font = GosuFFI.Gosu_Font_create(height, name, GosuFFI.font_flags(bold, italic, underline), 0)
      GosuFFI.check_last_error
      @memory_pointer = FFI::AutoPointer.new(__font, GosuFFI.method(:Gosu_Font_destroy))
      self
    end

    # @private
    def __pointer
      @memory_pointer
    end

    ##
    # The font's name. This may be the name of a system font or a filename.
    #
    # @return [String] the font's name.
    def name
      GosuFFI.check_last_error(GosuFFI.Gosu_Font_name(__pointer))
    end

    ##
    # @return [Integer] the font's height in pixels.
    def height
      # We can cache this, font sizes never change in Gosu.
      @height ||= GosuFFI.check_last_error(GosuFFI.Gosu_Font_height(__pointer))
    end

    ##
    # Returns the width of a single line of text, in pixels, if it were drawn.
    #
    # @return [Float] the width of the text, in pixels.
    # @param text [String]
    # @param scale_x [Float] the horizontal scaling factor.
    def text_width(text, scale_x = 1)
      GosuFFI.check_last_error(GosuFFI.Gosu_Font_text_width(__pointer, text.to_s)) * scale_x
    end

    ##
    # Like {#text_width}, but supports the following markup tags: `<b>bold</b>`, `<i>italic</i>`, `<c=rrggbb>colors</c>`.
    def markup_width(markup, scale_x = 1)
      GosuFFI.check_last_error(GosuFFI.Gosu_Font_markup_width(__pointer, markup.to_s)) * scale_x
    end

    # @!group Drawing text

    ##
    # Draws a single line of text with its top left corner at (x, y).
    #
    # @return [void]
    # @param text [String]
    # @param x [Number] the X coordinate
    # @param y [Number] the Y coordinate
    # @param z [Number] the Z-order.
    # @param scale_x [Float] the horizontal scaling factor.
    # @param scale_y [Float] the vertical scaling factor.
    # @param color [Color, Integer]
    # @param mode [:default, :additive] the blending mode to use.
    #
    # @see #draw_text_rel
    # @see Gosu::Image.from_text
    # @see https://github.com/gosu/gosu/wiki/Basic-Concepts#drawing-with-colours Drawing with colors, explained in the Gosu Wiki
    # @see https://github.com/gosu/gosu/wiki/Basic-Concepts#z-ordering Z-ordering explained in the Gosu Wiki
    def draw_text(text, x, y, z, scale_x = 1, scale_y = 1, color = Gosu::Color::WHITE, mode = :default)
      GosuFFI.check_last_error if not
        GosuFFI.Gosu_Font_draw_text(__pointer, text.to_s, x, y, z, scale_x, scale_y,
                                    GosuFFI.color_to_uint32(color), GosuFFI.blend_mode(mode))
    end

    ##
    # Like {#draw_text}, but supports the following markup tags: `<b>bold</b>`, `<i>italic</i>`, `<c=rrggbb>colors</c>`.
    def draw_markup(markup, x, y, z, scale_x = 1, scale_y = 1, color = Gosu::Color::WHITE, mode = :default)
      GosuFFI.check_last_error if not
        GosuFFI.Gosu_Font_draw_markup(__pointer, markup.to_s, x, y, z, scale_x, scale_y,
                                      GosuFFI.color_to_uint32(color), GosuFFI.blend_mode(mode))
    end

    ##
    # Draws a single line of text relative to (x, y).
    #
    # The text is aligned to the drawing location according to the `rel_x` and `rel_y` parameters: a value of 0.0 corresponds to top and left, while 1.0 corresponds to bottom and right. A value of 0.5 naturally corresponds to the center of the text.
    #
    # All real numbers are valid alignment values and will be interpolated (or extrapolated) accordingly.
    #
    # @return [void]
    # @param rel_x [Float] the horizontal alignment.
    # @param rel_y [Float] the vertical alignment.
    # @param (see #draw_text)
    #
    # @see #draw_text
    # @see https://github.com/gosu/gosu/wiki/Basic-Concepts#drawing-with-colours Drawing with colors, explained in the Gosu Wiki
    # @see https://github.com/gosu/gosu/wiki/Basic-Concepts#z-ordering Z-ordering explained in the Gosu Wiki
    def draw_text_rel(text, x, y, z, rel_x, rel_y, scale_x = 1, scale_y = 1, color = Gosu::Color::WHITE, mode = :default)
      GosuFFI.check_last_error if not
        GosuFFI.Gosu_Font_draw_text_rel(__pointer, text.to_s, x, y, z, rel_x, rel_y, scale_x, scale_y,
                                        GosuFFI.color_to_uint32(color), GosuFFI.blend_mode(mode))
    end

    ##
    # Like {#draw_text_rel}, but supports the following markup tags: `<b>bold</b>`, `<i>italic</i>`, `<c=rrggbb>colors</c>`.
    def draw_markup_rel(markup, x, y, z, rel_x, rel_y, scale_x = 1, scale_y = 1, color = Gosu::Color::WHITE, mode = :default)
      GosuFFI.check_last_error if not
        GosuFFI.Gosu_Font_draw_markup_rel(__pointer, markup.to_s, x, y, z, rel_x, rel_y, scale_x, scale_y,
                                          GosuFFI.color_to_uint32(color), GosuFFI.blend_mode(mode))
    end

    # @!endgroup

    ##
    # Overrides the image for a character.
    #
    # @note For any given character, this method MUST NOT be called more than once, and MUST NOT be called if a string containing the character has already been drawn.
    #
    # @return [void]
    # @param codepoint [String] the character to replace.
    # @param image [Image] the image to use for the character.
    def []=(codepoint, image)
      GosuFFI.FF_COMBINATIONS.times do |font_flags|
        GosuFFI.Gosu_Font_set_image(__pointer, codepoint, font_flags, image.__pointer)
        GosuFFI.check_last_error
      end
    end
  end
end
