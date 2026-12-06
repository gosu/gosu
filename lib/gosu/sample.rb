module Gosu
  ##
  # A sample is a short sound that is completely loaded in memory, can be
  # played multiple times at once and offers very flexible playback
  # parameters. Use samples for everything that's not music.
  #
  # @see Gosu::Song
  class Sample
    ##
    # Loads a sample from a file.
    #
    # @param filename [String] the path to load the sample from.
    def initialize(filename)
      __sample = GosuFFI.check_last_error(GosuFFI.Gosu_Sample_create(filename))
      @memory_pointer = FFI::AutoPointer.new(__sample, GosuFFI.method(:Gosu_Sample_destroy))
      self
    end

    # @private
    def __pointer
      @memory_pointer
    end

    ##
    # Plays the sample without panning.
    #
    # @return [Channel]
    # @param volume [Float] see {Channel#volume=}
    # @param speed [Float] see {Channel#speed=}
    # @param looping [true, false] whether the sample should play in a loop. If you pass true, be sure to store the return value of this method so that you can later stop the looping sound.
    #
    # @see #play_pan
    def play(volume = 1, speed = 1, looping = false)
      __channel = GosuFFI.Gosu_Sample_play(__pointer, volume, speed, looping)
      GosuFFI.check_last_error
      Gosu::Channel.new(__channel)
    end

    ##
    # Plays the sample with panning.
    #
    # @return [Channel]
    # @param pan [Float] see {Channel#pan=}
    # @param volume [Float] see {Channel#volume=}
    # @param speed [Float] see {Channel#speed=}
    # @param looping [true, false] whether the sample should play in a loop. If you pass true, be sure to store the return value of this method so that you can later stop the looping sound.
    #
    # @see #play
    def play_pan(pan = 0, volume = 1, speed = 1, looping = false)
      __channel = GosuFFI.Gosu_Sample_play_pan(__pointer, pan, volume, speed, looping)
      GosuFFI.check_last_error
      Gosu::Channel.new(__channel)
    end
  end
end
