require 'faye/websocket'
require 'eventmachine'
require 'json'
require 'sqlite3'
require 'rack'
require 'logger'

class ChatServer
  KEEPALIVE_TIME = 15

  def initialize
    @clients = {}
    @rooms = Hash.new { |h, k| h[k] = [] }
    @user_info = {}
    @db = SQLite3::Database.new('chat_history.db')
    @logger = Logger.new('logs/chat.log')
    setup_database
  end

  def setup_database
    @db.execute <<-SQL
      CREATE TABLE IF NOT EXISTS messages (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        room TEXT NOT NULL,
        username TEXT NOT NULL,
        message TEXT NOT NULL,
        type TEXT DEFAULT 'message',
        created_at DATETIME DEFAULT CURRENT_TIMESTAMP
      )
    SQL
    @db.execute <<-SQL
      CREATE INDEX IF NOT EXISTS idx_room_created ON messages(room, created_at DESC)
    SQL
  end

  def call(env)
    if Faye::WebSocket.websocket?(env)
      ws = Faye::WebSocket.new(env, nil, { ping: KEEPALIVE_TIME })
      
      ws.on :open do |event|
        client_id = generate_id
        @clients[client_id] = ws
        @logger.info "Client #{client_id} connected"
        
        ws.send(json_message('system', 'Connected to chat server', { client_id: client_id }))
      end

      ws.on :message do |event|
        begin
          handle_message(ws, event.data)
        rescue => e
          @logger.error "Error handling message: #{e.message}"
          ws.send(json_message('error', 'Invalid message format'))
        end
      end

      ws.on :close do |event|
        client_id = @clients.key(ws)
        if client_id
          username = @user_info[client_id]&.[](:username)
          rooms = @user_info[client_id]&.[](:rooms) || []
          
          rooms.each do |room|
            leave_room(client_id, room, notify: true)
          end
          
          @clients.delete(client_id)
          @user_info.delete(client_id)
          @logger.info "Client #{client_id} (#{username}) disconnected"
        end
      end

      ws.rack_response
    else
      serve_static(env)
    end
  end

  private

  def handle_message(ws, data)
    msg = JSON.parse(data)
    client_id = @clients.key(ws)
    
    case msg['type']
    when 'join'
      handle_join(client_id, msg)
    when 'message'
      handle_chat_message(client_id, msg)
    when 'private'
      handle_private_message(client_id, msg)
    when 'leave'
      handle_leave(client_id, msg)
    when 'list_rooms'
      handle_list_rooms(client_id)
    when 'list_users'
      handle_list_users(client_id, msg)
    when 'history'
      handle_history(client_id, msg)
    else
      ws.send(json_message('error', 'Unknown message type'))
    end
  end

  def handle_join(client_id, msg)
    username = msg['username']
    room = msg['room'] || 'lobby'

    return unless username && client_id

    @user_info[client_id] ||= { username: username, rooms: [] }
    @user_info[client_id][:username] = username
    
    unless @user_info[client_id][:rooms].include?(room)
      @user_info[client_id][:rooms] << room
      @rooms[room] << client_id
      
      broadcast_to_room(room, json_message('join', "#{username} joined #{room}", {
        username: username,
        room: room,
        user_count: @rooms[room].length
      }))

      send_to_client(client_id, json_message('joined', "You joined #{room}", {
        room: room,
        user_count: @rooms[room].length
      }))

      recent_messages = get_room_history(room, 50)
      send_to_client(client_id, json_message('history', 'Recent messages', {
        room: room,
        messages: recent_messages
      }))

      @logger.info "#{username} joined room #{room}"
    end
  end

  def handle_chat_message(client_id, msg)
    username = @user_info[client_id]&.[](:username)
    room = msg['room'] || 'lobby'
    message = msg['message']

    return unless username && message

    unless @rooms[room].include?(client_id)
      send_to_client(client_id, json_message('error', 'You are not in this room'))
      return
    end

    save_message(room, username, message, 'message')
    
    broadcast_to_room(room, json_message('message', message, {
      username: username,
      room: room,
      timestamp: Time.now.to_i
    }))

    @logger.info "[#{room}] #{username}: #{message}"
  end

  def handle_private_message(client_id, msg)
    from_user = @user_info[client_id]&.[](:username)
    to_user = msg['to']
    message = msg['message']

    return unless from_user && to_user && message

    recipient_id = @user_info.find { |id, info| info[:username] == to_user }&.first

    if recipient_id
      send_to_client(recipient_id, json_message('private', message, {
        from: from_user,
        timestamp: Time.now.to_i
      }))
      
      send_to_client(client_id, json_message('private_sent', "Private message sent to #{to_user}", {
        to: to_user,
        message: message
      }))

      save_message('private', from_user, "To #{to_user}: #{message}", 'private')
      @logger.info "[PRIVATE] #{from_user} -> #{to_user}: #{message}"
    else
      send_to_client(client_id, json_message('error', "User #{to_user} not found"))
    end
  end

  def handle_leave(client_id, msg)
    room = msg['room']
    leave_room(client_id, room, notify: true)
  end

  def leave_room(client_id, room, notify: false)
    return unless @rooms[room]&.include?(client_id)

    username = @user_info[client_id]&.[](:username)
    @rooms[room].delete(client_id)
    @user_info[client_id][:rooms].delete(room)
    
    @rooms.delete(room) if @rooms[room].empty?

    if notify && username
      broadcast_to_room(room, json_message('leave', "#{username} left #{room}", {
        username: username,
        room: room,
        user_count: @rooms[room]&.length || 0
      }))

      @logger.info "#{username} left room #{room}"
    end
  end

  def handle_list_rooms(client_id)
    room_list = @rooms.map { |name, users| 
      { name: name, user_count: users.length }
    }
    send_to_client(client_id, json_message('room_list', 'Available rooms', {
      rooms: room_list
    }))
  end

  def handle_list_users(client_id, msg)
    room = msg['room'] || 'lobby'
    users = @rooms[room]&.map { |id| @user_info[id]&.[](:username) }&.compact || []
    
    send_to_client(client_id, json_message('user_list', "Users in #{room}", {
      room: room,
      users: users
    }))
  end

  def handle_history(client_id, msg)
    room = msg['room'] || 'lobby'
    limit = msg['limit'] || 100
    
    messages = get_room_history(room, limit)
    send_to_client(client_id, json_message('history', "Message history for #{room}", {
      room: room,
      messages: messages
    }))
  end

  def save_message(room, username, message, type = 'message')
    @db.execute(
      'INSERT INTO messages (room, username, message, type) VALUES (?, ?, ?, ?)',
      [room, username, message, type]
    )
  rescue => e
    @logger.error "Error saving message: #{e.message}"
  end

  def get_room_history(room, limit = 50)
    @db.execute(
      'SELECT username, message, created_at FROM messages WHERE room = ? ORDER BY created_at DESC LIMIT ?',
      [room, limit]
    ).reverse.map { |row| 
      { username: row[0], message: row[1], timestamp: row[2] }
    }
  rescue => e
    @logger.error "Error fetching history: #{e.message}"
    []
  end

  def broadcast_to_room(room, message)
    @rooms[room]&.each do |client_id|
      send_to_client(client_id, message)
    end
  end

  def send_to_client(client_id, message)
    ws = @clients[client_id]
    ws&.send(message)
  end

  def json_message(type, content, data = {})
    JSON.generate({
      type: type,
      content: content,
      data: data,
      timestamp: Time.now.to_i
    })
  end

  def generate_id
    "client_#{Time.now.to_i}_#{rand(10000)}"
  end

  def serve_static(env)
    path = env['PATH_INFO']
    
    if path == '/' || path == '/index.html'
      return serve_file('client.html', 'text/html')
    end

    [404, { 'Content-Type' => 'text/plain' }, ['Not Found']]
  end

  def serve_file(filename, content_type)
    file_path = File.join(__dir__, filename)
    if File.exist?(file_path)
      content = File.read(file_path)
      [200, { 'Content-Type' => content_type }, [content]]
    else
      [404, { 'Content-Type' => 'text/plain' }, ['File not found']]
    end
  end
end

if __FILE__ == $0
  require 'fileutils'
  FileUtils.mkdir_p('logs')
  
  puts "Starting Chat Server on ws://localhost:9292"
  puts "Open http://localhost:9292 in your browser"
  
  EM.run {
    app = ChatServer.new
    thin = Rack::Handler.get('thin')
    thin.run(app, Port: 9292)
  }
end
