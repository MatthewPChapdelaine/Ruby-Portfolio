#!/usr/bin/env ruby
# Simple ORM with SQLite

require 'sqlite3'

class Database
  def initialize(dbname = ':memory:')
    @db = SQLite3::Database.new(dbname)
    @db.results_as_hash = true
  end
  
  def execute(sql, *params)
    @db.execute(sql, params)
  end
  
  def query(sql, *params)
    @db.execute(sql, params)
  end
  
  def close
    @db.close
  end
end

class QueryBuilder
  def initialize(db, table)
    @db = db
    @table = table
    @where = []
    @params = []
    @order = ''
    @limit_val = nil
  end
  
  def where(column, value)
    @where << "#{column} = ?"
    @params << value
    self
  end
  
  def order_by(column, direction = 'ASC')
    @order = " ORDER BY #{column} #{direction}"
    self
  end
  
  def limit(n)
    @limit_val = n
    self
  end
  
  def get
    sql = "SELECT * FROM #{@table}"
    sql += " WHERE #{@where.join(' AND ')}" unless @where.empty?
    sql += @order
    sql += " LIMIT #{@limit_val}" if @limit_val
    @db.query(sql, *@params)
  end
  
  def first
    limit(1).get.first
  end
end

class Model
  @@db = nil
  
  def self.set_database(db)
    @@db = db
  end
  
  def self.query
    QueryBuilder.new(@@db, table_name)
  end
  
  def self.create(data)
    columns = data.keys.join(', ')
    placeholders = (['?'] * data.size).join(', ')
    sql = "INSERT INTO #{table_name} (#{columns}) VALUES (#{placeholders})"
    @@db.execute(sql, *data.values)
  end
  
  def self.all
    query.get
  end
  
  def self.table_name
    name.downcase + 's'
  end
end

class User < Model
  def self.table_name
    'users'
  end
end

# Demo
puts "=== Simple ORM Demo ===\n\n"

db = Database.new
Model.set_database(db)

db.execute("CREATE TABLE users (id INTEGER PRIMARY KEY, name TEXT, email TEXT, age INTEGER)")

User.create(name: 'Alice', email: 'alice@test.com', age: 30)
User.create(name: 'Bob', email: 'bob@test.com', age: 25)

puts "--- All Users ---"
User.all.each do |user|
  puts "User: #{user['name']} (#{user['email']}) - Age: #{user['age']}"
end

puts "\n--- Query Builder ---"
alice = User.query.where('name', 'Alice').first
puts "Found: #{alice['name']} - #{alice['email']}"
