# Runs with picorake (https://github.com/minishibakobo/picorake) and with rake.

require "etc"

ROOT = Dir.pwd
# picoruby, spinel and spinel-mrbgem live in vendor/ (git ignores it) at the
# commits in vendor.yml; the vendor task brings them there.
PICORUBY_DIR = "#{ROOT}/vendor/picoruby"
MRUBY_SRC = "#{PICORUBY_DIR}/mrbgems/picoruby-mruby/lib/mruby"

task default: %w[lint test]

desc "Check the code that CRuby runs with RuboCop's Lint"
task :lint do
  sh "bundle", "exec", "rubocop"
end

desc "Bring vendor/ (picoruby, spinel-mrbgem, spinel) to the commits in vendor.yml"
task :vendor do
  sh "ruby", "tools/vendor.rb"
end

desc "Build host mruby with mruby-ppism, then run every test"
task test: "mruby:build" do
  sh "bundle", "exec", "ruby", "-Itest", "test/run_all.rb"
end

namespace :mruby do
  # mruby's own build runs with CRuby's rake. The Gemfile gives it tsort,
  # which it requires and Ruby 4.1 has as a gem only.
  desc "Build host mruby with mruby-ppism into build/mruby"
  task build: "vendor" do
    sh({ "BUNDLE_GEMFILE" => "#{ROOT}/Gemfile", "MRUBY_CONFIG" => "#{ROOT}/build_config/host.rb",
         "MRUBY_BUILD_DIR" => "#{ROOT}/build/mruby" },
       "bundle", "exec", "rake", "-j#{Etc.nprocessors}", chdir: MRUBY_SRC)
  end
end

RACC_GRAMMAR = "grammar/perl_racc.y"
RACC_PARSER = "lib/ppism/racc_parser.rb"

namespace :generate do
  # -l keeps the actions as plain `def`s: line conversion wraps them in
  # module_eval on a string, and PicoRuby has no string eval.
  # The generated `require 'racc/parser.rb'` is dropped: PicoRuby has no
  # require, and the parser inherits Ppism::RaccRuntime::Parser instead.
  # The `Ractor.make_shareable(...) if defined?(Ractor)` lines are dropped
  # too: Ractor is never used, and their `if` comes after the tables, more
  # than 32KB into the class body, where mrc's int16 jump offset overflows.
  desc "Regenerate #{RACC_PARSER} from #{RACC_GRAMMAR}"
  task :racc do
    sh "bundle", "exec", "racc", "-l", "-o", RACC_PARSER, RACC_GRAMMAR
    sh "ruby", "-i", "-ne",
       "print unless $_.start_with?(\"require 'racc/\") || $_.start_with?(\"Ractor.make_shareable\")", RACC_PARSER
  end

  # perl_lrama.c is committed, so building the gem (also for iOS) needs no
  # lrama; run this only after editing the grammar.
  desc "Regenerate mruby-ppism/src/perl_lrama.c from perl_lrama.y with Lrama"
  task :lrama do
    sh "bundle", "exec", "lrama", "-o", "mruby-ppism/src/perl_lrama.c",
       "mruby-ppism/src/perl_lrama.y"
  end
end

desc "Measure Perl coverage: rewrite docs/perl-coverage.md and test/coverage/baseline.txt"
task coverage: "mruby:build" do
  sh "bundle", "exec", "ruby", "test/coverage/coverage.rb"
end

SPINEL = "#{ROOT}/vendor/spinel/bin/spinel"
AOT_PL = ENV["PL"] || "examples/aot/fib.pl"
AOT_OUT = "build/aot/#{File.basename(AOT_PL, ".pl")}"

namespace :aot do
  desc "Compile a Perl program (PL=, default #{AOT_PL}) to a native binary with spinel into build/aot"
  task build: "vendor" do
    sh "mkdir", "-p", "build/aot"
    sh "env", "SPINEL=#{SPINEL}", "ruby", "tools/aot.rb", "build", AOT_PL, AOT_OUT
  end

  desc "Time a Perl program (PL=) under perl, ppism on mruby and ppism + spinel"
  task bench: "mruby:build" do
    sh "mkdir", "-p", "build/aot"
    sh "env", "SPINEL=#{SPINEL}", "ruby", "tools/aot.rb", "bench", AOT_PL, AOT_OUT
  end
end

R2P_RB = ENV["RB"] || "test/r2p/fixtures/fizzbuzz.rb"

desc "Convert Ruby (RB=, default #{R2P_RB}) to Perl and print it"
task :r2p do
  sh "bundle", "exec", "ruby", "tools/r2p.rb", R2P_RB
end

namespace :r2p do
  desc "Run Ruby (RB=) with ruby and its Perl with /usr/bin/perl, and compare the outputs"
  task :check do
    sh "bundle", "exec", "ruby", "tools/r2p.rb", "--check", R2P_RB
  end

  desc "Convert every source of the r2p tests on host mruby too, and compare with CRuby's Perl"
  task mruby_parity: "mruby:build" do
    sh "bundle", "exec", "ruby", "tools/r2p_mruby_parity.rb"
  end

  desc "Perl (PL=) -> Ruby (ppism) -> Perl, and compare the two Perl outputs"
  task :round_trip do
    sh "bundle", "exec", "ruby", "tools/r2p.rb", "--round-trip", ENV["PL"] || "test/fixtures/fib.pl"
  end
end
