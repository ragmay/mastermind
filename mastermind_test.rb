# frozen_string_literal: true

require 'minitest/autorun'
require_relative 'mastermind'

class MastermindTest < Minitest::Test
  def fb(guess, secret)
    Mastermind.feedback(guess.chars, secret.chars)
  end

  def test_all_exact
    assert_equal [4, 0], fb('RGBY', 'RGBY')
  end

  def test_no_match
    assert_equal [0, 0], fb('RRRR', 'GGGG')
  end

  def test_all_colors_wrong_position
    assert_equal [0, 4], fb('RGBY', 'GRYB')
  end

  def test_mix_exact_and_partial
    # R is exact (pos. 0); G is in the secret but in the wrong position.
    assert_equal [1, 1], fb('RGBY', 'ROGO')
  end

  def test_duplicates_in_guess_not_overcounted
    # The secret has only one R, the guess has two.
    assert_equal [1, 0], fb('RRGG', 'RYYY')
  end

  def test_duplicates_partial
    assert_equal [0, 1], fb('RRGG', 'YYYR')
  end

  # Knuth's algorithm guarantees cracking any code in <= 5 moves.
  def test_solves_within_five_for_sample_codes
    samples = [%w[R R R R], %w[R G B Y], %w[P O Y B], %w[G G R R], %w[B Y O P]]
    samples.each do |secret|
      solved_in = silence { solve(secret) }

      assert solved_in, "failed to crack #{secret.join}"
      assert solved_in <= 5, "#{secret.join} cracked in #{solved_in} (> 5)"
    end
  end

  private

  # Runs the solver against a secret; returns the turn it cracked it on, or nil.
  def solve(secret)
    solver = Mastermind::ComputerGuesser.new(delay: 0)
    history = []

    (1..Mastermind::MAX_TURNS).find do |_turn|
      guess = solver.make_guess(history)
      exact, partial = Mastermind.feedback(guess, secret)
      history << [guess, [exact, partial]]
      exact == Mastermind::CODE_LENGTH
    end
  end

  # Silences the solver's stdout chatter during a block.
  def silence
    orig = $stdout
    $stdout = File.open(File::NULL, 'w')
    yield
  ensure
    $stdout.close
    $stdout = orig
  end
end
