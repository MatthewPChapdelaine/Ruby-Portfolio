#!/usr/bin/env ruby

def greet(name)
  "Hello, #{name}!"
end

if __FILE__ == $0
  puts "Ruby Project Template"
  puts greet("World")
end
