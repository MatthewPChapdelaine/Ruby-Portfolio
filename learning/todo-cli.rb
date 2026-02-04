#!/usr/bin/env ruby
# TODO CLI - Simple task manager
# Run: ruby todo-cli.rb

require 'json'

TODO_FILE = 'todos.json'

def load_todos
  return [] unless File.exist?(TODO_FILE)
  JSON.parse(File.read(TODO_FILE))
rescue
  []
end

def save_todos(todos)
  File.write(TODO_FILE, JSON.pretty_generate(todos))
end

def list_todos(todos)
  if todos.empty?
    puts "No tasks yet!"
    return
  end
  
  puts "\n=== Your Tasks ==="
  todos.each_with_index do |todo, i|
    status = todo['done'] ? '✓' : ' '
    puts "#{i + 1}. [#{status}] #{todo['task']}"
  end
end

def add_todo(todos, task)
  todos << { 'task' => task, 'done' => false }
  save_todos(todos)
  puts "Added: #{task}"
end

def complete_todo(todos, index)
  if index > 0 && index <= todos.length
    todos[index - 1]['done'] = true
    save_todos(todos)
    puts "Completed: #{todos[index - 1]['task']}"
  else
    puts "Invalid task number"
  end
end

todos = load_todos

loop do
  puts "\n=== TODO CLI ==="
  puts "1. List tasks"
  puts "2. Add task"
  puts "3. Complete task"
  puts "4. Exit"
  print "\nChoice: "
  
  choice = gets.chomp
  
  case choice
  when '1'
    list_todos(todos)
  when '2'
    print "Enter task: "
    task = gets.chomp
    add_todo(todos, task)
  when '3'
    list_todos(todos)
    print "Task number to complete: "
    num = gets.to_i
    complete_todo(todos, num)
  when '4'
    puts "Goodbye!"
    break
  else
    puts "Invalid choice"
  end
end
