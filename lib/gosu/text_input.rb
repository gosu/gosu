module Gosu
  ##
  # A TextInput is an invisible object that handles input using the operating system's input manager.
  #
  # At its most basic, you only need to set {Gosu::Window#text_input} to an instance of this class. The TextInput will then handle all keyboard input until {Gosu::Window#text_input} is set to `nil`. Any text the user has typed is available through {#text}.
  #
  # This class is purely back-end and does not come with a GUI; drawing the input field is up to you, the programmer. The best way to do that is left completely open. TextInput only aims to provide a foundation for you to build your own GUI.
  #
  # @see Gosu::Window#text_input
  # @see file:examples/TextInput.rb
  class TextInput
    def initialize
      __text_input = GosuFFI.Gosu_TextInput_create()
      GosuFFI.check_last_error
      @memory_pointer = FFI::AutoPointer.new(__text_input, GosuFFI.method(:Gosu_TextInput_destroy))

      @__filter_proc = proc { |data, text| protected_filter(text) }
      GosuFFI.Gosu_TextInput_set_filter(__pointer, @__filter_proc, nil)
      GosuFFI.check_last_error

      self
    end

    # @private
    def __pointer
      @memory_pointer
    end

    def text
      GosuFFI.check_last_error(GosuFFI.Gosu_TextInput_text(__pointer))
    end

    def text=(string)
      GosuFFI.Gosu_TextInput_set_text(__pointer, string.to_s)
      GosuFFI.check_last_error
    end

    # @!attribute [rw] text
    #   @return [String] the text that the user has typed.

    def caret_pos
      GosuFFI.check_last_error(GosuFFI.Gosu_TextInput_caret_pos(__pointer))
    end

    def caret_pos=(int)
      GosuFFI.Gosu_TextInput_set_caret_pos(__pointer, int)
      GosuFFI.check_last_error
    end

    # @!attribute [rw] caret_pos
    #   @return [Integer] the position of the editing caret.

    def selection_start
      GosuFFI.check_last_error(GosuFFI.Gosu_TextInput_selection_start(__pointer))
    end

    def selection_start=(int)
      GosuFFI.Gosu_TextInput_set_selection_start(__pointer, int)
      GosuFFI.check_last_error
    end

    # @!attribute [rw] selection_start
    #   @return [Integer] the starting position of the currently selected text.

    ##
    # This method is an overridable filter that is applied to all newly entered text. This allows for restricting input characters or format, automatic macro or abbreviation expansion and so on.
    #
    # The return value of this method will be inserted at the current caret position.
    #
    # The default implementation returns its argument unchanged.
    #
    # @return [String] the string to be inserted.
    # @param text [String] the text typed by the user.
    #
    # @example Forcing input to all uppercase, alphanumeric characters.
    #   input = TextInput.new
    #   def input.filter(text_in)
    #     text_in.upcase.gsub(/[^A-Z0-9]/, '')
    #   end
    def filter(text)
      return text
    end

    ##
    # Replaces the current selection (if any) and inserts the given string at the current caret position.
    # The filter method will not be applied before appending the string.
    #
    # @return [void]
    # @param text [String]
    def insert_text(text)
      GosuFFI.Gosu_TextInput_insert_text(__pointer, text)
      GosuFFI.check_last_error
    end

    ##
    # Deletes the current selection, if any, or the previous character.
    #
    # @return [void]
    def delete_backward
      GosuFFI.Gosu_TextInput_delete_backward(__pointer)
      GosuFFI.check_last_error
    end

    ##
    # Deletes the current selection, if any, or the next character.
    #
    # @return [void]
    def delete_forward
      GosuFFI.Gosu_TextInput_delete_forward(__pointer)
      GosuFFI.check_last_error
    end

    # Ensures that filter_result is set on C side before filter callback returns
    private def protected_filter(text)
      string = begin
        filter(text)
      rescue Exception => e
        # We cannot use Ruby exceptions (internally: longjmp) in C++ callbacks.
        # Reject the input and remember the exception. Window will re-raise it.
        @__exception = e
        ""
      end
      GosuFFI.Gosu_TextInput_set_filter_result(__pointer, string)
    end

    # Raises and forgets the last exception from #filter, if any.
    # @private
    def __raise_filter_exception
      raise remove_instance_variable(:@__exception) if defined?(@__exception)
    end
  end
end
