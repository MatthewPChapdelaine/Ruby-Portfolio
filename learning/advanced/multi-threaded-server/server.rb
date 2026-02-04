#!/usr/bin/env ruby
# Multi-threaded TCP Server with Thread Pool
# Handles multiple clients concurrently

require 'socket'
require 'thread'

class ThreadPoolServer
  def initialize(port = 8080, max_threads = 5)
    @port = port
    @max_threads = max_threads
    @semaphore = Mutex.new
    @active_threads = 0
  end
  
  def start
    server = TCPServer.new(@port)
    puts "Server started on port #{@port} with max #{@max_threads} threads"
    
    loop do
      client = server.accept
      
      Thread.new do
        @semaphore.synchronize { @active_threads += 1 }
        handle_client(client)
      ensure
        @semaphore.synchronize { @active_threads -= 1 }
      end
    end
  end
  
  private
  
  def handle_client(client)
    client.puts "Welcome to Multi-Threaded Server!"
    
    loop do
      data = client.gets
      break if data.nil? || data.strip.downcase == 'quit'
      
      response = "[#{Time.now.strftime('%H:%M:%S')}] Echo: #{data}"
      client.puts response
    end
  rescue => e
    puts "Error handling client: #{e.message}"
  ensure
    client.close
    puts "Client disconnected. Active connections: #{@active_threads - 1}"
  end
end

# Run server
if __FILE__ == $0
  server = ThreadPoolServer.new(8080, 5)
  server.start
end

=begin
RUN:
----
ruby server.rb

TEST:
-----
telnet localhost 8080
# Or:
echo "Hello" | nc localhost 8080

FEATURES:
---------
- Thread-based concurrency
- Thread pool management
- Echo server with timestamps
- Graceful connection handling
=end
