require_relative "test_helper"

class ApiTest < Minitest::Test
  def test_strategies_are_listed_in_a_fixed_order
    assert_equal [:descent, :racc, :lrama], Ppism::STRATEGIES
  end

  # Lrama's parser is C, which only mruby-ppism has.
  def test_cruby_has_the_strategies_written_in_ruby
    assert_equal [:descent, :racc], Ppism.available_parsers
  end

  def test_unavailable_strategy_raises_not_implemented
    assert_raises(NotImplementedError) { Ppism.parse("1;", parser: :lrama) }
  end
end
