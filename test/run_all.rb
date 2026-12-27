# Loads every test file; the `test` task runs this with CRuby.
files = Dir[File.expand_path("**/*_test.rb", __dir__)].sort
raise "no test files" if files.empty?
files.each { |f| require f }
