require 'minitest/autorun'
require_relative '../lib/main'

class TestMain < Minitest::Test
  def test_greet
    assert_equal "Hello, Alice!", greet("Alice")
    assert_equal "Hello, Bob!", greet("Bob")
  end
  
  def test_greet_empty
    assert_equal "Hello, !", greet("")
  end
end
