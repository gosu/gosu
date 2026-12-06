require_relative 'test_helper'

require "yard"

# Gosu's documentation lives in lib/ next to the implementation. Let YARD parse it so that we can
# compare the documented interface with the real one.
YARD::Registry.clear
YARD::Logger.instance.level = YARD::Logger::ERROR
# compat.rb is not part of the documentation (see .yardopts): It would override the documented methods.
YARD.parse(Dir[File.expand_path("../lib/**/*.rb", __dir__)].reject { |file| file.end_with?("/compat.rb") })

# Whether a YARD object or any of its parents (like the GosuFFI module or backward compatibility code)
# is marked as @private.
def private_object?(object)
  object.is_a?(YARD::CodeObjects::Base) and (object.has_tag?(:private) or private_object?(object.namespace))
end

# Returns all YARD objects of the given type that are part of the documented interface.
def documented(type)
  YARD::Registry.all(type).reject { |object| object.visibility != :public or private_object?(object) }
end

# This undoes the hack in lib/gosu/constants.rb where constants like :KB_F1…KB_F12 are defined to keep the
# generated rdoc short. Given this constant, it would return [:KB_F1, ..., :KB_F12].
def unpack_range(constant)
  case constant
  when /^GP_(\d+)_(.+)…GP_(\d+)_(.+)$/
    # Special case: GP_0_BUTTON_0…GP_3_BUTTON_15 needs to be unpacked into 4 * 16 constants.
    ($1..$3).map { |n| ($2..$4).map { |suffix| :"GP_#{n}_#{suffix}" } }
  when /^KB_F(\d+)…KB_F(\d+)$/
    # Special case: The range from "F1" to "F12" is not what we want: "F9".succ == "G0".
    ($1..$2).map { |n| :"KB_F#{n}"}
  when /^(.+)…(.+)$/
    ($1..$2).map { |c| c.to_sym }
  else
    [constant]
  end
end

class TestInterface < Minitest::Test
  DOCUMENTED_CONSTANTS = (documented(:constant) + documented(:class) + documented(:module))
                           .select { |object| object.namespace.path == "Gosu" }
                           .map { |object| unpack_range(object.name) }.flatten

  def test_all_constants_exist
    DOCUMENTED_CONSTANTS.each do |constant|
      # There should be no deprecated constants in the docs
      assert_silent do
        assert Gosu.const_defined?(constant), "Expected constant Gosu::#{constant}"
      end
    end
  end
  
  def test_constant_types
    DOCUMENTED_CONSTANTS.each do |constant|
      case constant
      when /(KB_|GP_|MS_)/, /_VERSION/
        expected_class = Integer
      when :VERSION, :LICENSES
        expected_class = String
      else
        next
      end

      assert_kind_of expected_class, Gosu.const_get(constant),
        "Gosu::#{constant} must be #{expected_class}, but is #{Gosu.const_get(constant).class}"
    end
  end
  
  def test_no_extra_constants
    Gosu.constants.each do |constant|
      next if constant == :Button # backwards compatibility
      next if constant == :SampleInstance # backwards compatibility
      next if constant =~ /Kb|Gp|Ms/ # backwards compatibility
      next if constant == :GOSU_COPYRIGHT_NOTICE # backwards compatibility
      next if constant == :DEPRECATION_STACKTRACE_LINES # implementation detail for backwards compatibility
      next if constant == :MAX_TEXTURE_SIZE # not sure if we still need this :/

      assert DOCUMENTED_CONSTANTS.include?(constant), "Unexpected Gosu::#{constant}"
    end
  end
  
  def test_methods_exist
    documented(:method).each do |object|
      real_module = Object.const_get(object.namespace.path)
      if object.constructor?
        assert real_module.private_method_defined?(:initialize, false), "#{object.path} missing"
      elsif object.scope == :class
        assert real_module.respond_to?(object.name), "#{object.path} missing"
      else
        assert real_module.public_method_defined?(object.name), "#{object.path} missing"
      end
    end
  end

  # Every string argument in Gosu must accept numbers and nil (= empty string) for backwards
  # compatibility.
  # https://www.reddit.com/r/gosu/comments/5t79pu/expected_argument_1_of_type_stdstring_const_but
  # This could easily be deprecated later...
  def test_everything_is_a_string
    font = Gosu::Font.new(20)
    assert_equal font.text_width(1234), font.text_width("1234")
    assert_equal font.text_width(nil), font.text_width("")
  end
end
