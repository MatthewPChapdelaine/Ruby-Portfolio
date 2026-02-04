#!/usr/bin/env ruby
# JSON Parser - Parse, manipulate, validate and write JSON data
#
# Run: ruby json-parser.rb

require 'json'

# Sample data structure
users = [
  { id: 1, name: 'Alice', email: 'alice@example.com', age: 28 },
  { id: 2, name: 'Bob', email: 'bob@example.com', age: 35 },
  { id: 3, name: 'Charlie', email: 'charlie@example.com', age: 42 }
]

# Write JSON to file
def write_json(filename, data)
  File.write(filename, JSON.pretty_generate(data))
  puts "✓ Written to #{filename}"
end

# Read and parse JSON from file
def read_json(filename)
  raise "File not found: #{filename}" unless File.exist?(filename)
  JSON.parse(File.read(filename), symbolize_names: true)
end

# Validate JSON schema
def validate_user_schema(user)
  required_fields = [:id, :name, :email, :age]
  
  required_fields.each do |field|
    return "Missing required field: #{field}" unless user.key?(field)
  end
  
  return "Invalid email format" unless user[:email] =~ /\A[\w+\-.]+@[a-z\d\-]+(\.[a-z\d\-]+)*\.[a-z]+\z/i
  return "Invalid age" unless user[:age].is_a?(Integer) && user[:age] >= 0
  
  nil
end

# Manipulate JSON data
def manipulate_data(users)
  # Add new user
  users << { id: 4, name: 'Diana', email: 'diana@example.com', age: 31 }
  
  # Update existing user
  users.find { |u| u[:id] == 2 }[:age] = 36
  
  # Filter users over 30
  filtered = users.select { |u| u[:age] > 30 }
  
  # Sort by age
  users.sort_by! { |u| u[:age] }
  
  filtered
end

puts "=== JSON Parser Demo ===\n\n"

# Write initial data
filename = '/tmp/users.json'
write_json(filename, users)

# Read back
loaded = read_json(filename)
puts "✓ Read #{loaded.length} users\n\n"

# Validate each user
puts "Validating users:"
loaded.each do |user|
  error = validate_user_schema(user)
  if error
    puts "  ✗ User #{user[:id]}: #{error}"
  else
    puts "  ✓ User #{user[:id]}: Valid"
  end
end

# Manipulate data
puts "\nManipulating data..."
filtered = manipulate_data(loaded)
write_json(filename, loaded)

puts "\nUsers over 30:"
filtered.each do |user|
  puts "  - #{user[:name]} (age: #{user[:age]})"
end

# Clean up
File.delete(filename)
puts "\n✓ Demo complete"
