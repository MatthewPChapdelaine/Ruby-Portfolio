#!/usr/bin/env ruby
# CLI Calculator - Perform basic arithmetic operations
# Run: ruby cli-calculator.rb

puts "=== CLI Calculator ==="
puts "Operations: +, -, *, /"

print "Enter first number: "
num1 = gets.to_f

print "Enter operator (+, -, *, /): "
operator = gets.chomp

print "Enter second number: "
num2 = gets.to_f

case operator
when '+'
  result = num1 + num2
when '-'
  result = num1 - num2
when '*'
  result = num1 * num2
when '/'
  if num2 == 0
    puts "Error: Cannot divide by zero"
    exit 1
  end
  result = num1 / num2
else
  puts "Error: Invalid operator"
  exit 1
end

puts "Result: #{num1} #{operator} #{num2} = #{result}"
