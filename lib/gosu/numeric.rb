##
# Small additions to Numeric to make it easier to integrate Gosu with
# libraries that use radians, like Chipmunk.
class ::Numeric
  ##
  # Converts degrees to radians.
  #
  # @return [Float] radians.
  def degrees_to_radians
    self * Math::PI / 180.0
  end

  ##
  # Converts radians to degrees.
  #
  # @return [Float] degrees.
  def radians_to_degrees
    self * 180.0 / Math::PI
  end

  ##
  # Converts a Gosu-compatible angle to radians using the formula <tt>(self - 90) * Math::PI / 180.0</tt>.
  #
  # @return [Float] radians.
  def gosu_to_radians
    (self - 90) * Math::PI / 180.0
  end

  ##
  # Converts radians to a Gosu-compatible angle using the formula <tt>self * 180.0 / Math::PI + 90</tt>.
  #
  # @return [Float] degrees.
  def radians_to_gosu
    self * 180.0 / Math::PI + 90
  end
end
