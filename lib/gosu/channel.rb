module Gosu
  ##
  # {Sample#play} returns a Channel that represents the sound currently being played.
  #
  # This object can be used to stop sounds dynamically, or to check whether they have finished.
  class Channel
    # @private
    def initialize(pointer)
      @managed_pointer = FFI::AutoPointer.new(pointer, GosuFFI.method(:Gosu_Channel_destroy))
      self
    end

    # @private
    def __pointer
      @managed_pointer
    end

    ##
    # @return [true, false] whether the sample is playing.
    def playing?
      GosuFFI.check_last_error(GosuFFI.Gosu_Channel_playing(__pointer))
    end

    ##
    # Pauses the sample, to be resumed afterwards.
    #
    # @note The sample will still occupy a playback channel while paused.
    #
    # @return [void]
    def pause
      GosuFFI.Gosu_Channel_pause(__pointer)
      GosuFFI.check_last_error
    end

    ##
    # @return [true, false] whether the sample is paused.
    def paused?
      GosuFFI.check_last_error(GosuFFI.Gosu_Channel_paused(__pointer))
    end

    ##
    # Resumes playback of the sample.
    #
    # @return [void]
    def resume
      GosuFFI.Gosu_Channel_resume(__pointer)
      GosuFFI.check_last_error
    end

    ##
    # Stops playback of this sample instance. After calling this method, the sample instance is useless and can be discarded.
    #
    # Calling `stop` after the sample has finished is harmless and has no effect.
    #
    # @return [void]
    def stop
      GosuFFI.Gosu_Channel_stop(__pointer)
      GosuFFI.check_last_error
    end

    ##
    # Sets the playback volume, in the range [0.0; 1.0], where 0 is completely silent and 1 is full volume. Values outside of this range will be clamped to [0.0; 1.0].
    #
    # @param value [Float]
    # @return [Float]
    def volume=(value)
      GosuFFI.Gosu_Channel_set_volume(__pointer, value)
      GosuFFI.check_last_error
    end

    ##
    # Sets the playback speed. A value of 2.0 will play the sample at 200% speed and one octave higher. A value of 0.5 will play the sample at 50% speed and one octave lower. The valid range of this property depends on the operating system, but values up to 8.0 should work.
    #
    # @param value [Float]
    # @return [Float]
    def speed=(value)
      GosuFFI.Gosu_Channel_set_speed(__pointer, value)
      GosuFFI.check_last_error
    end

    ##
    # Set the amount of panning, i.e. the position of the sound when using stereo speakers. 0.0 is the centre, negative values are to the left, positive values are to the right. If something happens on the edge of the screen, a good value for pan would be ±0.1.
    #
    # @param value [Float]
    # @return [Float]
    def pan=(value)
      GosuFFI.Gosu_Channel_set_pan(__pointer, value)
      GosuFFI.check_last_error
    end
  end
end
