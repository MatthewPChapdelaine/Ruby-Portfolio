#!/usr/bin/env ruby
# frozen_string_literal: true

require 'socket'
require 'digest'
require 'base64'
require 'thread'

# WebSocket Protocol Implementation (RFC 6455)
# Complete WebSocket server, client, and chat demo

module WebSocket
  # WebSocket frame opcodes
  module Opcode
    CONTINUATION = 0x0
    TEXT = 0x1
    BINARY = 0x2
    CLOSE = 0x8
    PING = 0x9
    PONG = 0xA
  end

  # WebSocket frame
  class Frame
    attr_accessor :fin, :opcode, :masked, :payload

    def initialize(fin: true, opcode: Opcode::TEXT, masked: false, payload: '')
      @fin = fin
      @opcode = opcode
      @masked = masked
      @payload = payload
    end

    def self.decode(data)
      return nil if data.length < 2

      byte1 = data[0].ord
      byte2 = data[1].ord

      fin = (byte1 & 0x80) != 0
      opcode = byte1 & 0x0F
      masked = (byte2 & 0x80) != 0
      payload_length = byte2 & 0x7F

      offset = 2

      # Extended payload length
      if payload_length == 126
        return nil if data.length < offset + 2
        payload_length = data[offset..offset + 1].unpack1('n')
        offset += 2
      elsif payload_length == 127
        return nil if data.length < offset + 8
        payload_length = data[offset..offset + 7].unpack1('Q>')
        offset += 8
      end

      # Masking key
      mask_key = nil
      if masked
        return nil if data.length < offset + 4
        mask_key = data[offset..offset + 3].bytes
        offset += 4
      end

      # Payload
      return nil if data.length < offset + payload_length
      payload = data[offset..offset + payload_length - 1]

      # Unmask payload if masked
      if masked && mask_key
        payload = payload.bytes.each_with_index.map do |byte, i|
          (byte ^ mask_key[i % 4]).chr
        end.join
      end

      frame = new(fin: fin, opcode: opcode, masked: masked, payload: payload)
      [frame, offset + payload_length]
    end

    def encode
      byte1 = @fin ? 0x80 : 0x00
      byte1 |= @opcode

      payload_bytes = @payload.bytes
      payload_length = payload_bytes.length

      frame_data = [byte1].pack('C')

      # Payload length encoding
      if payload_length < 126
        byte2 = @masked ? 0x80 : 0x00
        byte2 |= payload_length
        frame_data += [byte2].pack('C')
      elsif payload_length < 65536
        byte2 = @masked ? 0x80 : 0x00
        byte2 |= 126
        frame_data += [byte2].pack('C')
        frame_data += [payload_length].pack('n')
      else
        byte2 = @masked ? 0x80 : 0x00
        byte2 |= 127
        frame_data += [byte2].pack('C')
        frame_data += [payload_length].pack('Q>')
      end

      # Masking key and masked payload
      if @masked
        mask_key = 4.times.map { rand(256) }
        frame_data += mask_key.pack('C*')
        
        masked_payload = payload_bytes.each_with_index.map do |byte, i|
          byte ^ mask_key[i % 4]
        end
        frame_data += masked_payload.pack('C*')
      else
        frame_data += @payload
      end

      frame_data
    end

    def text?
      @opcode == Opcode::TEXT
    end

    def close?
      @opcode == Opcode::CLOSE
    end

    def ping?
      @opcode == Opcode::PING
    end

    def pong?
      @opcode == Opcode::PONG
    end
  end

  # WebSocket connection handler
  class Connection
    attr_reader :id, :socket

    def initialize(socket, id = nil, server_mode: true)
      @socket = socket
      @id = id || "conn_#{object_id}"
      @server_mode = server_mode
      @buffer = ''
      @closed = false
      @mutex = Mutex.new
    end

    def handshake_server(request)
      lines = request.split("\r\n")
      headers = parse_headers(lines)

      unless headers['Upgrade']&.downcase == 'websocket' &&
             headers['Connection']&.downcase&.include?('upgrade')
        return false
      end

      key = headers['Sec-WebSocket-Key']
      return false unless key

      accept_key = generate_accept_key(key)

      response = [
        'HTTP/1.1 101 Switching Protocols',
        'Upgrade: websocket',
        'Connection: Upgrade',
        "Sec-WebSocket-Accept: #{accept_key}",
        "\r\n"
      ].join("\r\n")

      @socket.write(response)
      true
    rescue StandardError => e
      puts "Handshake error: #{e.message}"
      false
    end

    def handshake_client(host, path = '/')
      key = Base64.strict_encode64(16.times.map { rand(256) }.pack('C*'))

      request = [
        "GET #{path} HTTP/1.1",
        "Host: #{host}",
        'Upgrade: websocket',
        'Connection: Upgrade',
        "Sec-WebSocket-Key: #{key}",
        'Sec-WebSocket-Version: 13',
        "\r\n"
      ].join("\r\n")

      @socket.write(request)

      # Read response
      response = ''
      loop do
        chunk = @socket.readpartial(1024)
        response += chunk
        break if response.include?("\r\n\r\n")
      end

      lines = response.split("\r\n")
      status = lines[0]
      headers = parse_headers(lines[1..-1])

      unless status.include?('101') &&
             headers['Upgrade']&.downcase == 'websocket' &&
             headers['Connection']&.downcase&.include?('upgrade')
        return false
      end

      expected_accept = generate_accept_key(key)
      headers['Sec-WebSocket-Accept'] == expected_accept
    end

    def send_frame(frame)
      @mutex.synchronize do
        return if @closed
        @socket.write(frame.encode)
      end
    rescue StandardError => e
      puts "Error sending frame: #{e.message}"
      close
    end

    def send_text(text)
      frame = Frame.new(opcode: Opcode::TEXT, payload: text, masked: !@server_mode)
      send_frame(frame)
    end

    def send_ping
      frame = Frame.new(opcode: Opcode::PING, masked: !@server_mode)
      send_frame(frame)
    end

    def send_pong
      frame = Frame.new(opcode: Opcode::PONG, masked: !@server_mode)
      send_frame(frame)
    end

    def receive_frame
      return nil if @closed

      loop do
        # Try to decode a frame from buffer
        frame, bytes_read = Frame.decode(@buffer)
        
        if frame
          @buffer = @buffer[bytes_read..-1] || ''
          return frame
        end

        # Need more data
        begin
          chunk = @socket.read_nonblock(4096)
          @buffer += chunk
        rescue IO::WaitReadable
          return nil if @closed
          IO.select([@socket], nil, nil, 0.1)
          return nil if @closed
          retry
        rescue EOFError, Errno::ECONNRESET, IOError
          return nil
        end
      end
    end

    def receive_text
      frame = receive_frame
      return nil unless frame
      
      if frame.ping?
        send_pong
        return receive_text
      elsif frame.close?
        close
        return nil
      elsif frame.text?
        frame.payload
      else
        receive_text
      end
    end

    def close
      return if @closed
      @mutex.synchronize do
        @closed = true
        frame = Frame.new(opcode: Opcode::CLOSE, masked: !@server_mode)
        @socket.write(frame.encode) rescue nil
        @socket.close rescue nil
      end
    end

    def closed?
      @closed
    end

    private

    def parse_headers(lines)
      headers = {}
      lines.each do |line|
        next if line.empty?
        next unless line.include?(':')
        
        key, value = line.split(':', 2)
        headers[key.strip] = value.strip
      end
      headers
    end

    def generate_accept_key(key)
      magic_string = '258EAFA5-E914-47DA-95CA-C5AB0DC85B11'
      sha1 = Digest::SHA1.digest(key + magic_string)
      Base64.strict_encode64(sha1)
    end
  end

  # WebSocket Server
  class Server
    attr_reader :port, :connections

    def initialize(port: 8080)
      @port = port
      @connections = []
      @mutex = Mutex.new
      @running = false
      @on_message = nil
      @on_connect = nil
      @on_disconnect = nil
    end

    def on_message(&block)
      @on_message = block
    end

    def on_connect(&block)
      @on_connect = block
    end

    def on_disconnect(&block)
      @on_disconnect = block
    end

    def start
      @running = true
      @server = TCPServer.new(@port)
      puts "WebSocket server listening on port #{@port}"

      @accept_thread = Thread.new do
        while @running
          begin
            client = @server.accept
            Thread.new { handle_client(client) }
          rescue StandardError => e
            puts "Error accepting client: #{e.message}" if @running
          end
        end
      end
    end

    def stop
      @running = false
      @connections.each(&:close)
      @server&.close
      @accept_thread&.join
      puts "WebSocket server stopped"
    end

    def broadcast(message)
      @mutex.synchronize do
        @connections.each do |conn|
          conn.send_text(message) unless conn.closed?
        end
      end
    end

    def send_to(connection_id, message)
      @mutex.synchronize do
        conn = @connections.find { |c| c.id == connection_id }
        conn&.send_text(message) unless conn&.closed?
      end
    end

    private

    def handle_client(client_socket)
      # Read initial HTTP request for handshake
      request = ''
      loop do
        chunk = client_socket.readpartial(1024)
        request += chunk
        break if request.include?("\r\n\r\n")
      end

      conn = Connection.new(client_socket, "client_#{client_socket.object_id}", server_mode: true)
      
      unless conn.handshake_server(request)
        client_socket.close
        return
      end

      add_connection(conn)
      @on_connect&.call(conn)

      # Handle messages
      while @running && !conn.closed?
        message = conn.receive_text
        break unless message
        
        @on_message&.call(conn, message)
      end

    rescue StandardError => e
      puts "Client error: #{e.message}"
    ensure
      remove_connection(conn)
      @on_disconnect&.call(conn) if conn
      conn&.close
    end

    def add_connection(conn)
      @mutex.synchronize { @connections << conn }
    end

    def remove_connection(conn)
      @mutex.synchronize { @connections.delete(conn) }
    end
  end

  # WebSocket Client
  class Client
    attr_reader :connection

    def initialize(host, port, path: '/')
      @host = host
      @port = port
      @path = path
      @connection = nil
      @on_message = nil
    end

    def on_message(&block)
      @on_message = block
    end

    def connect
      socket = TCPSocket.new(@host, @port)
      @connection = Connection.new(socket, server_mode: false)
      
      unless @connection.handshake_client(@host, @path)
        raise "WebSocket handshake failed"
      end

      puts "Connected to WebSocket server at #{@host}:#{@port}"
      
      @receive_thread = Thread.new do
        while !@connection.closed?
          message = @connection.receive_text
          break unless message
          @on_message&.call(message)
        end
      end

      true
    end

    def send(message)
      @connection&.send_text(message)
    end

    def close
      @connection&.close
      @receive_thread&.join
    end
  end
end

# Demo: WebSocket chat application
def demo
  puts "=" * 60
  puts "WEBSOCKET PROTOCOL DEMO - Chat Application"
  puts "=" * 60
  puts

  # Start WebSocket server
  server = WebSocket::Server.new(port: 8765)

  # Track connected clients with usernames
  clients = {}
  clients_mutex = Mutex.new

  server.on_connect do |conn|
    puts "[Server] New connection: #{conn.id}"
    clients_mutex.synchronize do
      clients[conn.id] = { connection: conn, username: nil }
    end
  end

  server.on_disconnect do |conn|
    clients_mutex.synchronize do
      client = clients[conn.id]
      if client && client[:username]
        puts "[Server] #{client[:username]} disconnected"
        server.broadcast("*** #{client[:username]} left the chat")
      end
      clients.delete(conn.id)
    end
  end

  server.on_message do |conn, message|
    clients_mutex.synchronize do
      client = clients[conn.id]
      
      if client[:username].nil?
        # First message is username
        username = message.strip
        client[:username] = username
        puts "[Server] #{username} joined"
        server.broadcast("*** #{username} joined the chat")
        conn.send_text("Welcome to the chat, #{username}!")
      else
        # Regular chat message
        username = client[:username]
        puts "[Server] #{username}: #{message}"
        server.broadcast("#{username}: #{message}")
      end
    end
  end

  server.start
  sleep 1

  # Create demo clients
  puts "\nStarting demo chat clients..."
  
  client1 = WebSocket::Client.new('localhost', 8765)
  client2 = WebSocket::Client.new('localhost', 8765)

  received_messages = []
  msg_mutex = Mutex.new

  client1.on_message do |msg|
    msg_mutex.synchronize do
      puts "[Client1 received] #{msg}"
      received_messages << msg
    end
  end

  client2.on_message do |msg|
    msg_mutex.synchronize do
      puts "[Client2 received] #{msg}"
      received_messages << msg
    end
  end

  # Connect clients
  client1.connect
  client2.connect
  sleep 0.5

  # Send usernames
  puts "\n--- Setting usernames ---"
  client1.send("Alice")
  client2.send("Bob")
  sleep 1

  # Send messages
  puts "\n--- Chat conversation ---"
  client1.send("Hello everyone!")
  sleep 0.5
  
  client2.send("Hi Alice! How are you?")
  sleep 0.5
  
  client1.send("I'm great! Just testing this WebSocket chat.")
  sleep 0.5
  
  client2.send("Awesome! The protocol implementation works perfectly!")
  sleep 1

  # Show statistics
  puts "\n" + "=" * 60
  puts "DEMO STATISTICS"
  puts "=" * 60
  puts "Active connections: #{server.connections.length}"
  puts "Total messages received by clients: #{received_messages.length}"
  puts "=" * 60

  # Cleanup
  puts "\nCleaning up..."
  sleep 1
  client1.close
  sleep 0.5
  client2.close
  sleep 0.5
  server.stop

  puts "\nDemo completed!"
  puts
  puts "WebSocket Features Demonstrated:"
  puts "  ✓ RFC 6455 Protocol Implementation"
  puts "  ✓ WebSocket Handshake (Client & Server)"
  puts "  ✓ Frame Encoding/Decoding"
  puts "  ✓ Masking (Client-to-Server)"
  puts "  ✓ Ping/Pong Frames"
  puts "  ✓ Broadcasting Messages"
  puts "  ✓ Multi-client Chat Application"
end

# Run demo if executed directly
if __FILE__ == $PROGRAM_NAME
  demo
end
