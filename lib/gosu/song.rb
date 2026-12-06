module Gosu
  ##
  # Songs are less flexible than samples in that only one can be played at a time, with no panning or speed control.
  #
  # @see Gosu::Sample
  class Song
    ##
    # Returns the song currently being played (even if it's paused), or nil if no song is playing.
    #
    # @return [Gosu::Song?] the currently playing song.
    def self.current_song
      ptr = GosuFFI.Gosu_Song_current_song()
      GosuFFI.check_last_error
      unless ptr.null?
        @@current_song
      else
        nil
      end
    end

    ##
    # Loads a song from a file.
    #
    # @param filename [String] the path to load the song from.
    def initialize(filename)
      __song = GosuFFI.Gosu_Song_create(filename)
      GosuFFI.check_last_error
      @memory_pointer = FFI::AutoPointer.new(__song, GosuFFI.method(:Gosu_Song_destroy))
      self
    end

    # @private
    def __pointer
      @memory_pointer
    end

    ##
    # Starts or resumes playback of the song.
    #
    # If another song is currently playing, it will be stopped and this song will be set as the current song.
    #
    # If `looping` is false, the current song will be set to `nil` when this song finishes.
    #
    # @return [void]
    # @param looping [true, false] whether the song should play in a loop.
    def play(looping = false)
      @@current_song = self
      GosuFFI.Gosu_Song_play(__pointer, looping)
      GosuFFI.check_last_error
    end

    ##
    # @return [true, false] whether the song is playing.
    def playing?
      GosuFFI.check_last_error(GosuFFI.Gosu_Song_playing(__pointer))
    end

    ##
    # Pauses playback of the song. The current song is unchanged.
    #
    # @return [void]
    def pause
      GosuFFI.Gosu_Song_pause(__pointer)
      GosuFFI.check_last_error
    end

    # Returns true if this song is the current song and playback is paused.
    #
    # @return [true, false] whether the song is paused.
    def paused?
      GosuFFI.check_last_error(GosuFFI.Gosu_Song_paused(__pointer))
    end

    ##
    # Stops playback if this song is the current song. The current song is set to `nil`.
    #
    # @return [void]
    def stop
      GosuFFI.Gosu_Song_stop(__pointer)
      GosuFFI.check_last_error
    end

    def volume
      GosuFFI.check_last_error(GosuFFI.Gosu_Song_volume(__pointer))
    end

    def volume=(value)
      GosuFFI.Gosu_Song_set_volume(__pointer, value)
      GosuFFI.check_last_error
    end

    # @!attribute [rw] volume
    #   @return [Float] the song's playback volume.
  end
end
