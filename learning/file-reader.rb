#!/usr/bin/env ruby
# File Reader - Read and display file contents
# Run: ruby file-reader.rb <filename>

if ARGV.length != 1
  puts "Usage: ruby #{$0} <filename>"
  exit 1
end

filename = ARGV[0]

unless File.exist?(filename)
  puts "Error: File '#{filename}' not found"
  exit 1
end

begin
  contents = File.read(filename)
  puts "=== Contents of #{filename} ==="
  print contents
  puts "\n=== End of file (#{contents.length} characters) ==="
rescue => e
  puts "Error reading file: #{e.message}"
  exit 1
end
