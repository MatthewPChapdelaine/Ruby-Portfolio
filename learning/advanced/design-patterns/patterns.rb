#!/usr/bin/env ruby
# Design Patterns Implementation in Ruby
# Demonstrates 5+ patterns

# ===== SINGLETON PATTERN =====
class DatabaseConnection
  @instance = nil
  
  def self.instance
    @instance ||= new
  end
  
  def initialize
    puts "Database connection initialized"
  end
  
  def query(sql)
    puts "Executing: #{sql}"
  end
  
  private_class_method :new
end

# ===== FACTORY PATTERN =====
class EmailNotification
  def send(message)
    puts "[EMAIL] #{message}"
  end
end

class SMSNotification
  def send(message)
    puts "[SMS] #{message}"
  end
end

class NotificationFactory
  def self.create(type)
    case type
    when 'email' then EmailNotification.new
    when 'sms' then SMSNotification.new
    else raise "Unknown type: #{type}"
    end
  end
end

# ===== OBSERVER PATTERN =====
class WeatherStation
  def initialize
    @observers = []
    @temperature = 0
  end
  
  def attach(observer)
    @observers << observer
  end
  
  def temperature=(temp)
    @temperature = temp
    notify("Temperature changed to #{temp}°C")
  end
  
  private
  
  def notify(message)
    @observers.each { |obs| obs.update(message) }
  end
end

class WeatherDisplay
  def initialize(name)
    @name = name
  end
  
  def update(message)
    puts "[#{@name}] #{message}"
  end
end

# ===== STRATEGY PATTERN =====
class CreditCardPayment
  def initialize(card_number)
    @card_number = card_number
  end
  
  def pay(amount)
    puts "Paid $#{amount} with credit card ****#{@card_number[-4..-1]}"
  end
end

class PayPalPayment
  def initialize(email)
    @email = email
  end
  
  def pay(amount)
    puts "Paid $#{amount} via PayPal (#{@email})"
  end
end

class ShoppingCart
  attr_writer :payment_strategy
  
  def checkout(amount)
    @payment_strategy.pay(amount)
  end
end

# ===== DECORATOR PATTERN =====
class SimpleCoffee
  def description
    "Simple Coffee"
  end
  
  def cost
    2.00
  end
end

class MilkDecorator
  def initialize(coffee)
    @coffee = coffee
  end
  
  def description
    "#{@coffee.description}, Milk"
  end
  
  def cost
    @coffee.cost + 0.50
  end
end

class SugarDecorator
  def initialize(coffee)
    @coffee = coffee
  end
  
  def description
    "#{@coffee.description}, Sugar"
  end
  
  def cost
    @coffee.cost + 0.25
  end
end

# ===== DEMO =====
puts "=== DESIGN PATTERNS DEMO ===\n\n"

# Singleton
puts "--- SINGLETON ---"
db1 = DatabaseConnection.instance
db2 = DatabaseConnection.instance
puts "Same instance? #{db1 == db2}"
db1.query("SELECT * FROM users")
puts

# Factory
puts "--- FACTORY ---"
email = NotificationFactory.create('email')
email.send("Your order has shipped!")
puts

# Observer
puts "--- OBSERVER ---"
station = WeatherStation.new
station.attach(WeatherDisplay.new("Display 1"))
station.attach(WeatherDisplay.new("Display 2"))
station.temperature = 25.5
puts

# Strategy
puts "--- STRATEGY ---"
cart = ShoppingCart.new
cart.payment_strategy = CreditCardPayment.new("1234567890123456")
cart.checkout(99.99)
puts

# Decorator
puts "--- DECORATOR ---"
coffee = SimpleCoffee.new
puts "#{coffee.description} = $#{coffee.cost}"
coffee = MilkDecorator.new(coffee)
coffee = SugarDecorator.new(coffee)
puts "#{coffee.description} = $#{coffee.cost}"

=begin
RUN:
----
ruby patterns.rb
=end
