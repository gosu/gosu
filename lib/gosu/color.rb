module Gosu
  ##
  # Represents an ARGB color value with 8 bits for each channel.
  # Colors can be used interchangeably with integer literals of the form 0xAARRGGBB in all Gosu APIs.
  class Color
    include Comparable

    # Returns an OpenGL integer constant that identifies the RGBA color format that Gosu uses (GL_RGBA).
    # This is the format of {Gosu::Image#to_blob}. Note that it is not the same shorthand format as used for color
    # constants (0xAARRGGBB), where the alpha channel comes first for historical reasons.
    GL_FORMAT = 0x1908

    # @!group Creating colors.

    # This method is equivalent to calling `Color.new`, but the name makes the parameter order explicit.
    #
    # @return (see #initialize)
    # @overload argb(argb)
    # @overload argb(a, r, g, b)
    #
    # @see #initialize
    # @see rgba
    def self.argb(*args)
      Gosu::Color.new(*args)
    end

    ##
    # @return (see #initialize)
    #
    # @overload rgba(rgba)
    #   @param rgba [Integer] an integer of the form 0xRRGGBBAA.
    #
    # @overload rgba(r, g, b, a)
    #   @param r [Integer] the color's red channel in the range [0; 255].
    #   @param g [Integer] the color's green channel in the range [0; 255].
    #   @param b [Integer] the color's blue channel in the range [0; 255].
    #   @param a [Integer] the color's alpha channel in the range [0; 255].
    #
    # @see #initialize
    # @see argb
    def self.rgba(*args)
      case args.size
      when 1
        rgba = args.first
        alpha = (rgba & 0xff) << 24
        rgb = (rgba >> 8) & 0xff_ffff
        Gosu::Color.new(alpha | rgb)
      when 4
        r, g, b, a = args
        Gosu::Color.new(a, r, g, b)
      else
        raise ArgumentError
      end
    end

    ##
    # Creates an opaque color.
    #
    # @return (see #initialize)
    # @param r [Integer] the color's red channel in the range [0; 255].
    # @param g [Integer] the color's green channel in the range [0; 255].
    # @param b [Integer] the color's blue channel in the range [0; 255].
    #
    # @see #initialize
    def self.rgb(r, g, b)
      Gosu::Color.new(255, r, g, b)
    end

    # Converts an HSV triplet to a color with the alpha channel set to a given value.
    #
    # @return (see from_hsv)
    # @param a [Integer] the color's opacity in the range [0; 255].
    # @param h [Float] the color's hue in the range [0.0; 360.0).
    # @param s [Float] the color's saturation in the range [0.0; 1.0].
    # @param v [Float] the color's value in the range [0.0; 1.0].
    #
    # @see from_hsv
    def self.from_ahsv(a, h, s, v)
      __color = GosuFFI.Gosu_Color_create_from_ahsv(a.clamp(0.0, 255.0), h % 360.0, s.clamp(0.0, 1.0), v.clamp(0.0, 1.0))
      GosuFFI.check_last_error
      Gosu::Color.new(__color)
    end

    # Converts an HSV triplet to an opaque color.
    #
    # @return [Color] a color corresponding to the HSV triplet.
    # @param h [Float] the color's hue in the range [0.0; 360.0).
    # @param s [Float] the color's saturation in the range [0.0; 1.0].
    # @param v [Float] the color's value in the range [0.0; 1.0].
    #
    # @see from_ahsv
    def self.from_hsv(h, s, v)
      __color = GosuFFI.Gosu_Color_create_from_hsv(h % 360.0, s.clamp(0.0, 1.0), v.clamp(0.0, 1.0))
      GosuFFI.check_last_error
      Gosu::Color.new(__color)
    end

    ##
    # @overload initialize(argb)
    #   @param argb [Integer] an integer of the form 0xAARRGGBB.
    #
    # @overload initialize(a, r, g, b)
    #   @param a [Integer] the color's alpha channel in the range [0; 255].
    #   @param r [Integer] the color's red channel in the range [0; 255].
    #   @param g [Integer] the color's green channel in the range [0; 255].
    #   @param b [Integer] the color's blue channel in the range [0; 255].
    #
    # @see from_hsv
    # @see from_ahsv
    # @see rgba
    # @see argb
    def initialize(*args)
      case args.size
      when 1
        @__color = GosuFFI.Gosu_Color_create(args.first)
        GosuFFI.check_last_error
      when 4
        @__color = GosuFFI.Gosu_Color_create_argb(args[0].clamp(0, 255), args[1].clamp(0, 255), args[2].clamp(0, 255), args[3].clamp(0, 255))
        GosuFFI.check_last_error
      else
        raise ArgumentError
      end
      self
    end

    # @!endgroup

    def alpha
      GosuFFI.check_last_error(GosuFFI.Gosu_Color_alpha(@__color))
    end

    def alpha=(value)
      @__color = GosuFFI.check_last_error(GosuFFI.Gosu_Color_set_alpha(@__color, value.clamp(0, 255)))
    end

    # @!attribute [rw] alpha
    #   @return [Integer] the color's alpha channel.

    def red
      GosuFFI.check_last_error(GosuFFI.Gosu_Color_red(@__color))
    end

    def red=(value)
      @__color = GosuFFI.check_last_error(GosuFFI.Gosu_Color_set_red(@__color, value.clamp(0, 255)))
    end

    # @!attribute [rw] red
    #   @return [Integer] the color's red channel.

    def green
      GosuFFI.check_last_error(GosuFFI.Gosu_Color_green(@__color))
    end

    def green=(value)
      @__color = GosuFFI.check_last_error(GosuFFI.Gosu_Color_set_green(@__color, value.clamp(0, 255)))
    end

    # @!attribute [rw] green
    #   @return [Integer] the color's green channel.

    def blue
      GosuFFI.check_last_error(GosuFFI.Gosu_Color_blue(@__color))
    end

    def blue=(value)
      @__color = GosuFFI.check_last_error(GosuFFI.Gosu_Color_set_blue(@__color, value.clamp(0, 255)))
    end

    # @!attribute [rw] blue
    #   @return [Integer] the color's blue channel.

    def value
      GosuFFI.check_last_error(GosuFFI.Gosu_Color_value(@__color))
    end

    def value=(value)
      @__color = GosuFFI.check_last_error(GosuFFI.Gosu_Color_set_value(@__color, value.clamp(0.0, 1.0)))
    end

    # @!attribute [rw] value
    #   @return [Float] the color's value in the range [0.0; 1.0].

    def saturation
      GosuFFI.check_last_error(GosuFFI.Gosu_Color_saturation(@__color))
    end

    def saturation=(value)
      @__color = GosuFFI.check_last_error(GosuFFI.Gosu_Color_set_saturation(@__color, value.clamp(0.0, 1.0)))
    end

    # @!attribute [rw] saturation
    #   @return [Float] the color's saturation in the range [0.0; 1.0].

    def hue
      GosuFFI.check_last_error(GosuFFI.Gosu_Color_hue(@__color))
    end

    def hue=(value)
      @__color = GosuFFI.check_last_error(GosuFFI.Gosu_Color_set_hue(@__color, value % 360.0))
    end

    # @!attribute [rw] hue
    #   @return [Float] the color's hue in the range [0.0; 360.0).

    ##
    # @return [Integer] a 32-bit representation of the color in 0xAARRGGBB format.
    def argb
      GosuFFI.check_last_error(GosuFFI.Gosu_Color_argb(@__color))
    end

    ##
    # Returns a copy of this color with a different alpha channel.
    # This is useful for modifying the frozen color constants, e.g. `Gosu::Color::RED.with_alpha(128)`.
    #
    # @return [Color] a copy of the color with the given alpha channel.
    # @param alpha [Integer] the new alpha channel in the range [0; 255].
    def with_alpha(alpha)
      color = dup
      color.alpha = alpha
      color
    end

    # Returns a 32-bit representation of the color suitable for use with OpenGL calls.
    # This color is stored in a fixed format in memory and its integer value may vary depending on your system's byte order.
    #
    # @return [Integer] a 32-bit OpenGL color.
    def gl
      GosuFFI.check_last_error(GosuFFI.Gosu_Color_gl(@__color))
    end

    ##
    # @return [Integer] a 32-bit representation of the color in 0xAARRGGBB format.
    def to_i
      @__color
    end

    # Colors can be compared to other colors and to integers of the form 0xAARRGGBB.
    #
    # @return [Integer, nil]
    def <=>(other)
      if other.is_a? Color
        to_i <=> other.to_i
      elsif other.is_a? Numeric
        to_i <=> other
      else
        nil
      end
    end

    alias hash to_i

    # @return [true, false] whether both colors are equal.
    def eql?(other)
      self == other
    end

    NONE = Gosu::Color.argb(0x00_000000).freeze
    BLACK = Gosu::Color.argb(0xff_000000).freeze
    GRAY = Gosu::Color.argb(0xff_808080).freeze
    WHITE = Gosu::Color.argb(0xff_ffffff).freeze
    AQUA = Gosu::Color.argb(0xff_00ffff).freeze
    RED = Gosu::Color.argb(0xff_ff0000).freeze
    GREEN = Gosu::Color.argb(0xff_00ff00).freeze
    BLUE = Gosu::Color.argb(0xff_0000ff).freeze
    YELLOW = Gosu::Color.argb(0xff_ffff00).freeze
    FUCHSIA = Gosu::Color.argb(0xff_ff00ff).freeze
    CYAN = Gosu::Color.argb(0xff_00ffff).freeze
  end
end
