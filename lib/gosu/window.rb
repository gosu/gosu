module Gosu
  ##
  # Main class that serves as the foundation of a standard
  # Gosu application. Manages initialization of all of Gosu's core components
  # and provides timing functionality.
  #
  # Note that all coordinates, even the mouse position, are in client coordinates, relative to the window’s top left corner.
  # This means that the mouse position can be negative or larger than the window size.
  #
  # @note There should really only be one instance of this class at a time. This may or may not change later.
  class Window
    %w(update draw needs_redraw? needs_cursor? capture_cursor? hit_test gain_focus lose_focus
       button_down button_up gamepad_connected gamepad_disconnected drop close).each do |callback|
      define_method "protected_#{callback}" do |*args|
        begin
          # If there has been an exception, don't do anything as to not make matters worse.
          if defined?(@__exception)
            false
          else
            # Treat exceptions from TextInput#filter and Gosu.gl(z) like exceptions from the callbacks themselves.
            @text_input&.__raise_filter_exception
            GosuFFI.check_last_gl_error

            # Let the GC clean up deferred Gosu.gl(z) blocks before the next draw.
            $gosu_gl_blocks = nil if callback == "draw"
            result = send(callback, *args)
            # Conveniently turn the return value into a boolean result (for needs_cursor? etc).
            callback.end_with?("?") ? !!result : result
          end
        rescue Exception => e
          # Exit the message loop naturally, then re-throw during the next tick.
          @__exception = e
          close!
          false
        end
      end
    end

    ##
    # Creates a new window with the requested size.
    #
    # Resizable fullscreen windows always use the full desktop resolution.
    # Windows that are larger than the desktop resolution will be shrunk.
    #
    # @overload initialize(width, height, fullscreen: false, update_interval: 16.666666, resizable: false, borderless: false)
    # @overload initialize(width, height, fullscreen, update_interval = 16.666666, resizable = false, borderless = false)
    #
    # @param width [Integer] the desired window width.
    # @param height [Integer] the desired window height.
    # @param fullscreen [true, false] whether to present the window in fullscreen mode.
    # @param update_interval [Float] the interval between frames, in milliseconds.
    # @param resizable [true, false] whether the window can be resized by the user. Not useful if the window is either fullscreen or borderless.
    # @param borderless [true, false] whether the window should hide all its window chrome. Does not affect fullscreen windows.
    def initialize(width, height, _fullscreen = nil, _update_interval = nil, _resizable = nil, _borderless = nil,
                   fullscreen: false, update_interval: 16.66666667, resizable: false, borderless: false)
      fullscreen = _fullscreen if _fullscreen
      update_interval = _update_interval if _update_interval
      resizable = _resizable if _resizable
      borderless = _borderless if _borderless

      window_flags = GosuFFI.window_flags(fullscreen: fullscreen, resizable: resizable, borderless: borderless)

      __window = GosuFFI.Gosu_Window_create(width, height, window_flags, update_interval)
      GosuFFI.check_last_error
      @memory_pointer = FFI::AutoPointer.new(__window, GosuFFI.method(:Gosu_Window_destroy))
      @text_input = nil

      {
        update: [],
        draw: [],
        button_down: [:id],
        button_up: [:id],
        gamepad_connected: [:id],
        gamepad_disconnected: [:id],
        drop: [:filename],
        needs_redraw?: [],
        needs_cursor?: [],
        close: [],
        gain_focus: [],
        lose_focus: [],
      }.each do |callback, args|
        callback_safename = callback.to_s.sub("?", "")

        instance_eval("@__#{callback_safename}_proc = proc { |#{[:data, args].flatten.join(",")}| protected_#{callback}(#{args.join(",")}) }")
        GosuFFI.send(:"Gosu_Window_set_#{callback_safename}", __pointer, instance_variable_get(:"@__#{callback_safename}_proc"), nil)
        GosuFFI.check_last_error
      end

      self
    end

    # Returns FFI pointer of C side Gosu::Window
    # @private
    def __pointer
      @memory_pointer
    end

    # @!group Callbacks

    ##
    # This method is called once every {#update_interval} milliseconds while the window is being shown. Your application's main logic should go here.
    #
    # @return [void]
    def update
    end

    ##
    # This method is called after every update and whenever the OS wants the window to repaint itself. Your application's rendering code should go here.
    #
    # @return [void]
    #
    # @see #needs_redraw?
    def draw
    end

    ##
    # This method is called before {#update} if a button is pressed while the window has focus.
    #
    # By default, this will toggle fullscreen mode if the user presses Alt+Enter (Windows,
    # Linux), cmd+F (macOS), or F11 (on all operating systems).
    # To support these shortcuts in your application, make sure to call super in your
    # implementation.
    #
    # @return [void]
    # @param id [Integer] the button's platform-defined id.
    #
    # @see #button_up
    # @see Gosu.button_down?
    def button_down(id)
      GosuFFI.Gosu_Window_default_button_down(__pointer, id)
      GosuFFI.check_last_error
    end

    ##
    # This method is called before {#update} if a button is released while the window has focus.
    #
    # @return [void]
    # @param (see #button_down)
    #
    # @see #button_down
    # @see Gosu.button_down?
    def button_up(id)
    end

    ##
    # Called when a gamepad is connected.
    # If a gamepad is momentarily disconnected and then reconnected, before another gamepad, it will have the same index.
    #
    # @param index [Integer] index for looking up gamepad.
    #
    # @see Gosu.gamepad_name
    def gamepad_connected(index)
    end

    ##
    # Called when a gamepad is disconnected.
    #
    # @param index [Integer] index for looking up gamepad.
    #
    # @see #gamepad_connected
    # @see Gosu.gamepad_name
    def gamepad_disconnected(index)
    end

    ##
    # Called when a file is dropped onto the window.
    #
    # @param filename [String] the filename of the dropped file. When multiple files are dropped, this method will be called several times.
    def drop(filename)
    end

    ##
    # This method can be overridden to give the game a chance to opt out of a call to {#draw}; however, the operating system can still force a redraw for any reason.
    #
    # @return [true, false] whether the window needs to be redrawn.
    #
    # @see #draw
    def needs_redraw?
      true
    end

    ##
    # This method can be overridden to control the visibility of the system cursor over your window.
    # The base class implementation returns true.
    #
    # @return [true, false] whether the system cursor should be shown.
    def needs_cursor?
      true
    end

    # @private
    def capture_cursor?
      false
    end

    ##
    # This method is called whenever the user tries to close the window, e.g. by clicking the [x]
    # button in the window's title bar.
    # If you do not want the window to close immediately, you should override this method and
    # call the {#close!} when needed.
    #
    # @return [void]
    def close
      close!
    end

    ##
    # Called when the window gains focus.
    def gain_focus
    end

    ##
    # Called when the windows loses focus.
    def lose_focus
    end

    # @!endgroup

    def caption
      GosuFFI.check_last_error(GosuFFI.Gosu_Window_caption(__pointer))
    end

    def caption=(text)
      GosuFFI.Gosu_Window_set_caption(__pointer, text)
      GosuFFI.check_last_error
    end

    # @!attribute [rw] caption
    #   @return [String] the window's caption, usually displayed in the title bar.

    ##
    # @return [true, false] whether this is a fullscreen window.
    def fullscreen?
      GosuFFI.check_last_error(GosuFFI.Gosu_Window_is_fullscreen(__pointer))
    end

    ##
    # Toggles between windowed mode and fullscreen.
    def fullscreen=(boolean)
      GosuFFI.Gosu_Window_resize(__pointer, width, height, !!boolean)
      GosuFFI.check_last_error
    end

    ##
    # @return [true, false] whether this window is resizable.
    def resizable?
      GosuFFI.check_last_error(GosuFFI.Gosu_Window_is_resizable(__pointer))
    end

    ##
    # Toggles between resizable and fixed modes.
    def resizable=(boolean)
      GosuFFI.Gosu_Window_set_resizable(__pointer, !!boolean)
      GosuFFI.check_last_error
    end

    ##
    # @return [true, false] whether this window is borderless.
    def borderless?
      GosuFFI.check_last_error(GosuFFI.Gosu_Window_is_borderless(__pointer))
    end

    ##
    # Toggles between borderless mode and having window chrome.
    def borderless=(boolean)
      GosuFFI.Gosu_Window_set_borderless(__pointer, !!boolean)
      GosuFFI.check_last_error
    end

    def text_input
      @text_input || nil
    end

    def text_input=(text_input)
      if not text_input.nil? and not text_input.is_a? Gosu::TextInput
        raise ArgumentError, "text_input must be nil or a Gosu::TextInput"
      end

      @text_input = text_input

      GosuFFI.Gosu_Window_set_text_input(__pointer, text_input&.__pointer)
      GosuFFI.check_last_error
    end

    # @!attribute [rw] text_input
    #   The currently active {TextInput}. If not nil, all keyboard input will be handled by this object.
    #
    #   @return [TextInput?] the currently active text input, if any.

    def update_interval
      GosuFFI.check_last_error(GosuFFI.Gosu_Window_update_interval(__pointer))
    end

    def update_interval=(double)
      GosuFFI.Gosu_Window_set_update_interval(__pointer, double)
      GosuFFI.check_last_error
    end

    # @!attribute [rw] update_interval
    #   @return [Float] the interval between calls to {#update}, in milliseconds.

    def width
      GosuFFI.check_last_error(GosuFFI.Gosu_Window_width(__pointer))
    end

    def width=(int)
      GosuFFI.Gosu_Window_resize(__pointer, int, height, fullscreen?)
      GosuFFI.check_last_error
    end

    def height
      GosuFFI.check_last_error(GosuFFI.Gosu_Window_height(__pointer))
    end

    def height=(int)
      GosuFFI.Gosu_Window_resize(__pointer, width, int, fullscreen?)
      GosuFFI.check_last_error
    end

    # @!attribute [rw] width
    #   The window's width, in pixels. This only counts the drawable area and does not include any borders or decorations added by the window manager.
    #
    #   @return [Integer] the window's width, in pixels.

    # @!attribute [rw] height
    #   The window's height, in pixels. This only counts the drawable area and does not include any borders or decorations added by the window manager.
    #
    #   @return [Integer] the window's height, in pixels.

    def mouse_x
      GosuFFI.check_last_error(GosuFFI.Gosu_Window_mouse_x(__pointer))
    end

    def mouse_x=(double)
      GosuFFI.Gosu_Window_set_mouse_x(__pointer, double)
      GosuFFI.check_last_error
    end

    def mouse_y
      GosuFFI.check_last_error(GosuFFI.Gosu_Window_mouse_y(__pointer))
    end

    def mouse_y=(double)
      GosuFFI.Gosu_Window_set_mouse_y(__pointer, double)
      GosuFFI.check_last_error
    end

    # @!attribute [rw] mouse_x
    #   @return [Float] the mouse pointer's window-based X coordinate.

    # @!attribute [rw] mouse_y
    #   @return [Float] the mouse pointer's window-based Y coordinate.

    ##
    # Enters a modal loop where the Window is visible on screen and receives calls to draw, update etc.
    #
    # @return [void]
    def show
      GosuFFI.check_last_error GosuFFI.Gosu_Window_show(__pointer)

      raise_pending_exception
    end

    ##
    # EXPERIMENTAL - MAY DISAPPEAR WITHOUT WARNING.
    #
    # Performs a single step in the main loop.
    # This can be useful for integrating Gosu with other libraries that have their own main loop, e.g. Ruby/Tk.
    #
    # See: https://www.libgosu.org/cgi-bin/mwf/topic_show.pl?tid=1218
    #
    # If you find a good way to use {#tick}, please let us know on the forum and we can make this a part of Gosu's stable interface.
    # Thank you!
    #
    # @return [true, false] whether the {Window} should still be shown after this tick
    def tick
      value = GosuFFI.check_last_error(GosuFFI.Gosu_Window_tick(__pointer))

      raise_pending_exception

      value
    end

    private def raise_pending_exception
      raise remove_instance_variable(:@__exception) if defined?(@__exception)

      # Blocks passed to Gosu.gl(z) are called after Window#draw, so they may have failed after the last callback.
      begin
        GosuFFI.check_last_gl_error
      rescue Exception
        close!
        raise
      end
    end

    ##
    # Tells the window to end the current run loop as soon as possible.
    #
    # @return [void]
    def close!
      GosuFFI.Gosu_Window_close_immediately(__pointer)
      GosuFFI.check_last_error
    end

    ##
    # Returns a pointer to the underlying SDL_Window, which can be used to integrate Gosu with other libraries via FFI.
    #
    # @return [FFI::Pointer]
    def sdl_window
      GosuFFI.check_last_error(GosuFFI.Gosu_Window_sdl_window(__pointer))
    end
  end
end
