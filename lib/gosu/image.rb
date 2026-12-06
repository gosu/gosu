module Gosu
  ##
  # Provides functionality for drawing rectangular images.
  class Image
    # @!group Creating and loading images

    ##
    # Creates a new image with the given dimensions and RGBA pixel data.
    #
    # @return [Gosu::Image]
    # @param width [Integer] Width of the image in pixels.
    # @param height [Integer] Height of the image in pixels.
    # @param rgba [String] A string containing raw binary image data, with either one byte ('uint8') or four bytes ('float') per RGBA component.
    # @param retro [true, false] if true, the image will not be interpolated when it is scaled up or down.
    # @param tileable [true, false] if true, the image will not have soft edges when scaled.
    def self.from_blob(width, height, rgba = "\0\0\0\0" * (width * height), retro: false, tileable: false)
      @struct ||= Struct.new(:columns, :rows, :to_blob)
      self.new(@struct.new(width, height, rgba), retro: retro, tileable: tileable)
    end

    ##
    # Creates a reusable image from one or more lines of text.
    #
    # @note The text is always rendered in white. To draw it in a different color, use the color parameter of {#draw}, et al.
    #
    # @return [Gosu::Image]
    # @param text [String]
    # @param line_height [Integer] the line height, in pixels.
    # @param font [String] the name of a system font, or a path to a TrueType Font (TTF) file. A path must contain at least one '/' character to distinguish it from a system font.
    # @param width [Integer] the width of the image, in pixels. Long lines will be automatically wrapped around to avoid overflow, but overlong words will be truncated. If this option is omitted, lines will not be wrapped, and :align and :spacing will be ignored as well.
    # @param spacing [Integer] the spacing between lines, in pixels.
    # @param align [:left, :right, :center, :justify] the text alignment.
    # @param bold [true, false]
    # @param italic [true, false]
    # @param underline [true, false]
    # @param retro [true, false] if true, the image will not be interpolated when it is scaled up or down.
    #
    # @see Gosu::Font
    # @see https://github.com/gosu/gosu/wiki/Basic-Concepts#drawing-with-colours Drawing with colors, explained in the Gosu Wiki
    def self.from_text(text, line_height, font: Gosu.default_font_name, width: -1, spacing: 0, align: :left,
                                            bold: false, italic: false, underline: false, retro: false)
      __image = GosuFFI.Gosu_Image_create_from_text(text.to_s, font, line_height, width, spacing,
                                                    GosuFFI.font_alignment_flags(align),
                                                    GosuFFI.font_flags(bold, italic, underline),
                                                    GosuFFI.image_flags(retro: retro))
      GosuFFI.check_last_error
      Gosu::Image.new(__image)
    end

    ##
    # Like {from_text}, but supports the following markup tags: `<b>bold</b>`, `<i>italic</i>`, `<c=rrggbb>colors</c>`.
    def self.from_markup(markup, line_height, font: Gosu.default_font_name, width: -1, spacing: 0, align: :left,
                                              bold: false, italic: false, underline: false, retro: false)
      __image = GosuFFI.Gosu_Image_create_from_markup(markup.to_s, font, line_height, width, spacing,
                                                      GosuFFI.font_alignment_flags(align),
                                                      GosuFFI.font_flags(bold, italic, underline),
                                                      GosuFFI.image_flags(retro: retro))
      GosuFFI.check_last_error
      Gosu::Image.new(__image)
    end

    ##
    # Loads an image from a file or an RMagick image, then divides the image into an array of equal-sized tiles.
    #
    # @note For Windows Bitmap (BMP) images, magenta (FF00FF, often called "magic pink" in this context) is treated as a chroma key and all pixels of that color are automatically rendered fully transparent.
    #
    # @return [Array<Gosu::Image>]
    # @param source [String, Gosu::Image, Magick::Image]
    # @param tile_width [Integer] If positive, this is the width of the individual tiles; if negative, the image is divided into -tile_width columns.
    # @param tile_height [Integer] If positive, this is the height of the individual tiles; if negative, the image is divided into -tile_height rows.
    # @param retro [true, false] if true, the image will not be interpolated when it is scaled up or down. When :retro it set, :tileable has no effect.
    # @param tileable [true, false] if true, the Image will not have soft edges when scaled
    #
    # @see https://github.com/gosu/gosu/wiki/Basic-Concepts#tileability Tileability explained in the Gosu Wiki
    def self.load_tiles(source, tile_width, tile_height, retro: false, tileable: false)
      flags = GosuFFI.image_flags(retro: retro, tileable: tileable)

      images = []
      callback = proc { |data, image| images << Gosu::Image.new(image) }

      if source.is_a? String
        GosuFFI.Gosu_Image_create_from_tiles(source, tile_width, tile_height, callback, nil, flags)
      else
        if source.is_a? Gosu::Image
          GosuFFI.Gosu_Image_create_tiles_from_image(source.__pointer, tile_width, tile_height, callback, nil, flags)
        else
          image = Gosu::Image.new(source, retro: retro, tileable: tileable)
          GosuFFI.Gosu_Image_create_tiles_from_image(image.__pointer, tile_width, tile_height, callback, nil, flags)
        end
      end

      GosuFFI.check_last_error

      return images
    end

    ##
    # Loads an image from a file or an RMagick image.
    #
    # @note For Windows Bitmap (BMP) images, magenta (FF00FF, often called "magic pink" in this context) is treated as a chroma key and all pixels of that color are automatically rendered fully transparent.
    #
    # @param source [String, Magick::Image] the filename or RMagick image to load from.
    # @param retro [true, false] if true, the image will not be interpolated when it is scaled up or down. When :retro it set, :tileable has no effect.
    # @param tileable [true, false] if true, the Image will not have soft edges when scaled
    # @param rect [Array] ([0, 0, image_width, image_height]) the source rectangle in the image
    #
    # @see load_tiles
    # @see from_text
    # @see https://github.com/gosu/gosu/wiki/Basic-Concepts#tileability Tileability explained in the Gosu Wiki
    def initialize(source, retro: false, tileable: false, rect: nil)
      if rect and rect.size != 4
        raise ArgumentError, "Expected 4-element array as rect"
      end

      flags = GosuFFI.image_flags(retro: retro, tileable: tileable)

      if source.is_a? String
        if rect
          __image = GosuFFI.Gosu_Image_create_from_rect(source, *rect, flags)
        else
          __image = GosuFFI.Gosu_Image_create(source, flags)
        end
        GosuFFI.check_last_error
      elsif source.is_a?(FFI::Pointer)
        __image = source
      elsif source.respond_to?(:to_blob) and
            source.respond_to?(:columns) and
            source.respond_to?(:rows)

        blob = source.to_blob { self.format = "RGBA"; self.depth = 8 }

        # This creates a copy of the Ruby string data, which shouldn't be necessary with CRuby.
        ptr = FFI::MemoryPointer.from_string(blob)
        rect ||= [0, 0, source.columns, source.rows]
        # Do not consider the terminating null byte part of the ptr length.
        __image = GosuFFI.Gosu_Image_create_from_blob(ptr, ptr.size - 1, source.columns, source.rows, *rect, flags)
        ptr.free

        GosuFFI.check_last_error
      else
        raise ArgumentError, "Expected String or RMagick::Image (or a type compatible with it)"
      end

      @managed_pointer = FFI::AutoPointer.new(__image, GosuFFI.method(:Gosu_Image_destroy))
      self
    end

    ##
    # Returns an image that is a smaller, rectangular view of this {Image}.
    #
    # This is a very fast operation, and no new textures will be allocated.
    # If you update this {Image} or the {#subimage} using {#insert}, the other {Image} will be affected as well.
    #
    # Caveats:
    # * If you stretch or rotate a {#subimage}, the pixels adjacent to it might bleed into it, as Gosu does not manage the 'tileability' of subimages.
    #
    # @return [Image?] an image that represents a portion of the containing image
    def subimage(left, top, width, height)
      __subimage = GosuFFI.Gosu_Image_create_from_subimage(__pointer, left, top, width, height)
      GosuFFI.check_last_error
      Gosu::Image.new(__subimage)
    end

    # @!endgroup

    # @private
    def __pointer
      @managed_pointer
    end

    ##
    # @return [Integer] the image's width, in pixels.
    def width
      # We can cache this, image sizes cannot change in Gosu.
      @width ||= GosuFFI.check_last_error(GosuFFI.Gosu_Image_width(__pointer))
    end

    ##
    # @return [Integer] the image's height, in pixels.
    def height
      # We can cache this, image sizes cannot change in Gosu.
      @height ||= GosuFFI.check_last_error(GosuFFI.Gosu_Image_height(__pointer))
    end

    # Together with to_blob, these make Gosu::Image compatible with RMagick::Image, so that an image
    # can be passed wherever an RMagick image is accepted, e.g. Gosu::Image.new(image).
    alias columns width
    alias rows height

    # @!group Drawing an image

    ##
    # Draws the image with its top left corner at (x, y).
    #
    # @return [void]
    # @param x [Float] the X coordinate.
    # @param y [Float] the Y coordinate.
    # @param z [Float] the Z-order.
    # @param scale_x [Float] the horizontal scaling factor.
    # @param scale_y [Float] the vertical scaling factor.
    # @param color [Gosu::Color, Integer]
    # @param mode [:default, :additive] the blending mode to use.
    #
    # @see #draw_rot
    # @see #draw_as_quad
    # @see https://github.com/gosu/gosu/wiki/Basic-Concepts#drawing-with-colours Drawing with colors, explained in the Gosu Wiki
    # @see https://github.com/gosu/gosu/wiki/Basic-Concepts#z-ordering Z-ordering explained in the Gosu Wiki
    def draw(x, y, z = 0, scale_x = 1, scale_y = 1, color = Gosu::Color::WHITE, mode = :default)
      if scale_x == 1 and scale_y == 1 and color.equal?(Gosu::Color::WHITE) and mode == :default
        # Use a fast-path method when most arguments have their default value.
        GosuFFI.check_last_error if not
          GosuFFI.Gosu_Image_draw_quick(__pointer, x, y, z)
      else
        GosuFFI.check_last_error if not
          GosuFFI.Gosu_Image_draw(__pointer, x, y, z, scale_x, scale_y,
                                  GosuFFI.color_to_uint32(color), GosuFFI.blend_mode(mode))
      end
    end

    ##
    # Draws the image rotated, with its rotational center at (x, y).
    #
    # @return [void]
    # @param angle [Float] the angle to rotate, in degrees.
    # @param center_x [Float] the relative horizontal rotation origin.
    # @param center_y [Float] the relative vertical rotation origin.
    # @param (see #draw)
    #
    # @see #draw
    # @see https://github.com/gosu/gosu/wiki/Basic-Concepts#drawing-with-colours Drawing with colors, explained in the Gosu Wiki
    # @see https://github.com/gosu/gosu/wiki/Basic-Concepts#z-ordering Z-ordering explained in the Gosu Wiki
    def draw_rot(x, y, z = 0, angle = 0, center_x = 0.5, center_y = 0.5, scale_x = 1, scale_y = 1, color = Gosu::Color::WHITE, mode = :default)
      if center_x == 0.5 and center_y == 0.5 and scale_x == 1 and scale_y == 1 and
         color.equal?(Gosu::Color::WHITE) and mode == :default
        # Use a fast-path method when most arguments have their default value.
        GosuFFI.check_last_error if not
          GosuFFI.Gosu_Image_draw_rot_quick(__pointer, x, y, z, angle)
      else
        GosuFFI.check_last_error if not
          GosuFFI.Gosu_Image_draw_rot(__pointer, x, y, z, angle, center_x, center_y, scale_x, scale_y,
                                      GosuFFI.color_to_uint32(color), GosuFFI.blend_mode(mode))
      end
    end

    ##
    # Draws the image as an arbitrary quad. This method can be used for advanced non-rectangular drawing techniques, e.g., faking perspective or isometric projection.
    #
    # @return [void]
    # @param (see Gosu.draw_quad)
    #
    # @see #draw
    # @see Gosu.draw_quad
    # @see https://github.com/gosu/gosu/wiki/Basic-Concepts#drawing-with-colours Drawing with colors, explained in the Gosu Wiki
    # @see https://github.com/gosu/gosu/wiki/Basic-Concepts#order-of-corners The order of corners explained in the Gosu Wiki
    # @see https://github.com/gosu/gosu/wiki/Basic-Concepts#z-ordering Z-ordering explained in the Gosu Wiki
    def draw_as_quad(x1, y1, c1, x2, y2, c2, x3, y3, c3, x4, y4, c4, z = 0, mode = :default)
      GosuFFI.check_last_error if not
        GosuFFI.Gosu_Image_draw_as_quad(__pointer,
                                        x1, y1, GosuFFI.color_to_uint32(c1), x2, y2, GosuFFI.color_to_uint32(c2),
                                        x3, y3, GosuFFI.color_to_uint32(c3), x4, y4, GosuFFI.color_to_uint32(c4),
                                        z, GosuFFI.blend_mode(mode))
    end

    # @!endgroup

    ##
    # Saves the image to a file. The file format is determined from the file extension.
    #
    # Useful for, e.g., pre-rendering text on a development machine where the necessary fonts are known to be available.
    #
    # @return [void]
    # @param filename [String] the path to save the file under.
    def save(filename)
      GosuFFI.Gosu_Image_save(__pointer, filename)
      GosuFFI.check_last_error
    end

    ##
    # Returns the associated texture contents as binary string of packed RGBA values, useful for use with RMagick (Magick::Image.from_blob).
    #
    #    magick_image = Magick::Image.from_blob(image.to_blob) {
    #      self.format = "RGBA"
    #      self.size = "#{image.width}x#{image.height}"
    #      self.depth = 8
    #    }.first
    #
    # @return [String] a binary string of packed RGBA values.
    def to_blob
      blob = GosuFFI.check_last_error(GosuFFI.Gosu_Image_to_blob(__pointer))
      blob.read_string(width * height * 4)
    end

    ##
    # Overwrites part of the image with the contents of another. If the source image is partially out of bounds, it will be clipped to fit.
    #
    # This can be used to e.g. overwrite parts of a landscape.
    #
    # @return [void]
    # @param source [Gosu::Image, String, Magick::Image] the image, filename or RMagick image to copy from.
    # @param x [Integer] the X coordinate of the top left corner.
    # @param y [Integer] the Y coordinate of the top left corner.
    def insert(source, x, y)
      image_ = nil
      if source.is_a?(Gosu::Image)
        image_ = source.__pointer
      elsif source.respond_to?(:to_str)
        image_ = Gosu::Image.new(source.to_str).__pointer
      elsif source.respond_to?(:to_blob) and
            source.respond_to?(:rows) and
            source.respond_to?(:columns)
        image_ = Gosu::Image.new(source).__pointer
      else
        raise "Unable to insert image!"
      end

      GosuFFI.Gosu_Image_insert(__pointer, image_, x, y)
      GosuFFI.check_last_error
    end

    ##
    # Returns an object that holds information about the underlying OpenGL texture and UV coordinates of the image.
    #
    # @note Some images may be too large to fit on a single texture; this method returns nil in those cases.
    #
    # @return [Gosu::GLTexInfo?] information about the underlying OpenGL texture.
    #
    # @see Gosu::GLTexInfo
    def gl_tex_info
      tex_info = GosuFFI.check_last_error(GosuFFI.Gosu_Image_gl_tex_info_create(__pointer))
      tex_info ? GLTexInfo.new(tex_info) : nil
    end
  end
end
