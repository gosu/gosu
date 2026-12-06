module Gosu
  ##
  # Holds information about the underlying OpenGL texture and UV coordinates of an image.
  #
  # Can be retrieved from some images to use them in OpenGL operations.
  #
  # @see Gosu::Image#gl_tex_info
  class GLTexInfo < FFI::ManagedStruct
    layout :tex_name, :uint32,
           :left, :double,
           :right, :double,
           :top, :double,
           :bottom, :double

    ##
    # @return [Integer] OpenGL texture id
    def tex_name
      self[:tex_name]
    end

    ##
    # @return [Float] the U coordinate of the left edge of the image.
    def left
      self[:left]
    end

    ##
    # @return [Float] the U coordinate of the right edge of the image.
    def right
      self[:right]
    end

    ##
    # @return [Float] the V coordinate of the top edge of the image.
    def top
      self[:top]
    end

    ##
    # @return [Float] the V coordinate of the bottom edge of the image.
    def bottom
      self[:bottom]
    end

    # @private
    def self.release(pointer)
      GosuFFI.Gosu_Image_gl_tex_info_destroy(pointer)
    end
  end
end
