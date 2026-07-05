# frozen_string_literal: true

# Command-line Mastermind.
#
# Rules: the secret code is 4 pegs from 6 colors, duplicates allowed.
# The guesser has 12 turns. After each guess feedback is given:
#   ● (exact)   — right color in the right position;
#   ○ (partial) — right color in the wrong position.
#
# The human can choose a role: guess the computer's code, or set their own
# code for the computer to crack (Knuth's algorithm — five-guess).

module Mastermind
  COLORS = %w[R G B Y O P].freeze # Red Green Blue Yellow Orange Purple
  CODE_LENGTH = 4
  MAX_TURNS = 12

  COLOR_NAMES = {
    'R' => 'Red', 'G' => 'Green', 'B' => 'Blue',
    'Y' => 'Yellow', 'O' => 'Orange', 'P' => 'Purple'
  }.freeze

  # Compares a guess against the secret and returns [exact, partial].
  # Classic Mastermind logic with correct handling of duplicates.
  def self.feedback(guess, secret)
    exact = guess.each_index.count { |i| guess[i] == secret[i] }

    # From the non-exact positions, count the color overlap.
    secret_left = Hash.new(0)
    guess_left  = Hash.new(0)
    guess.each_index do |i|
      next if guess[i] == secret[i]

      secret_left[secret[i]] += 1
      guess_left[guess[i]] += 1
    end

    partial = guess_left.sum { |color, n| [n, secret_left[color]].min }
    [exact, partial]
  end

  # All 6**4 = 1296 possible codes.
  def self.all_codes
    COLORS.product(*Array.new(CODE_LENGTH - 1, COLORS))
  end

  # Formats the feedback pegs for display.
  def self.format_feedback(exact, partial)
    pegs = ('●' * exact) + ('○' * partial)
    pegs = '—' if pegs.empty?
    format('%-4<pegs>s  (exact: %<exact>d, partial: %<partial>d)',
           pegs: pegs, exact: exact, partial: partial)
  end

  # --- Players that produce and submit guesses. ---

  # The human guesses the code set by the computer (or another player).
  class HumanGuesser
    def make_guess(_history)
      loop do
        print "Your guess (4 letters from #{COLORS.join}, e.g. RGBY): "
        input = (gets || '').strip.upcase.chars
        return input if valid?(input)

        puts "Invalid input. Need exactly #{CODE_LENGTH} characters from #{COLORS.join}."
      end
    end

    private

    def valid?(input)
      input.length == CODE_LENGTH && input.all? { |c| COLORS.include?(c) }
    end
  end

  # The computer cracks the human's code using Knuth's algorithm (minimax).
  class ComputerGuesser
    # delay: pause between guesses for dramatic effect (set 0 in tests).
    def initialize(delay: 0.4)
      @candidates = Mastermind.all_codes # codes still consistent with feedback
      @all_codes  = Mastermind.all_codes
      @first      = true
      @delay      = delay
    end

    def make_guess(history)
      # Narrow the candidates using the latest feedback.
      unless history.empty?
        last_guess, (exact, partial) = history.last
        @candidates.select! do |code|
          Mastermind.feedback(last_guess, code) == [exact, partial]
        end
      end

      guess = next_guess
      sleep @delay
      puts "Computer tries: #{guess.join}"
      guess
    end

    private

    def next_guess
      # Knuth's classic opening move for 6 colors.
      if @first
        @first = false
        return %w[R R G G]
      end
      return @candidates.first if @candidates.size <= 2

      minimax_guess
    end

    # Pick the guess that minimizes the largest remaining group.
    def minimax_guess
      best_guess = nil
      best_score = Float::INFINITY

      @all_codes.each do |guess|
        worst = guess_worst_case(guess)
        # Prefer guesses that could still be the answer themselves.
        next unless worst < best_score ||
                    (worst == best_score && @candidates.include?(guess) &&
                     !@candidates.include?(best_guess))

        best_score = worst
        best_guess = guess
      end
      best_guess
    end

    # Largest number of candidates that could remain after this guess.
    def guess_worst_case(guess)
      buckets = Hash.new(0)
      @candidates.each { |code| buckets[Mastermind.feedback(guess, code)] += 1 }
      buckets.values.max
    end
  end

  # Sources of the secret code.
  class RandomMaker
    def secret
      Array.new(CODE_LENGTH) { COLORS.sample }
    end
  end

  class HumanMaker
    def secret
      loop do
        print "Set a code (4 letters from #{COLORS.join}): "
        input = (gets || '').strip.upcase.chars
        return input if input.length == CODE_LENGTH && input.all? { |c| COLORS.include?(c) }

        puts 'Invalid input, try again.'
      end
    end
  end

  # Runs a single game: maker, guesser, and the turn loop.
  class Game
    def initialize(maker:, guesser:, reveal_secret: false)
      @maker = maker
      @guesser = guesser
      @reveal_secret = reveal_secret
    end

    def play
      secret = @maker.secret
      puts "Secret code is set (#{secret.join}).\n\n" if @reveal_secret
      history = []

      winning_turn = (1..MAX_TURNS).find do |turn|
        play_turn(turn, secret, history) == CODE_LENGTH
      end

      if winning_turn
        puts "🎉 Code #{secret.join} cracked in #{winning_turn} turns!"
      else
        puts "💥 Out of turns. The secret code was: #{secret.join}"
      end
    end

    private

    # Plays one turn and records it; returns the number of exact matches.
    def play_turn(turn, secret, history)
      puts "--- Turn #{turn} of #{MAX_TURNS} ---"
      guess = @guesser.make_guess(history)
      exact, partial = Mastermind.feedback(guess, secret)
      history << [guess, [exact, partial]]

      puts "#{guess.join}  →  #{Mastermind.format_feedback(exact, partial)}\n\n"
      exact
    end
  end

  # Entry point: role-selection menu and game launch.
  class CLI
    def self.run
      puts '=== MASTERMIND ==='
      puts "Colors: #{COLOR_NAMES.map { |k, v| "#{k}=#{v}" }.join(', ')}"
      puts

      case role_choice
      when '1'
        Game.new(maker: RandomMaker.new, guesser: HumanGuesser.new).play
      when '2'
        Game.new(maker: HumanMaker.new, guesser: ComputerGuesser.new).play
      end
    end

    def self.role_choice
      loop do
        puts 'Choose a role:'
        puts '  1 — guess the computer\'s code'
        puts '  2 — set a code for the computer to guess'
        print '> '
        choice = (gets || '').strip
        return choice if %w[1 2].include?(choice)

        puts "Enter 1 or 2.\n\n"
      end
    end
  end
end

Mastermind::CLI.run if __FILE__ == $PROGRAM_NAME
