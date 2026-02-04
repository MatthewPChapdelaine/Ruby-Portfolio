#!/usr/bin/env ruby
# Mini HTTP Web Framework with Routing and Middleware

require 'socket'
require 'json'

class Request
  attr_accessor :method, :path, :query, :headers, :body
  
  def initialize(socket)
    request_line = socket.gets
    @method, full_path, _ = request_line.split
    @path, query_string = full_path.split('?')
    @query = parse_query(query_string || '')
    @headers = {}
    @body = ''
    
    loop do
      line = socket.gets
      break if line == "\r\n"
      key, value = line.split(': ', 2)
      @headers[key] = value.strip if value
    end
  end
  
  private
  
  def parse_query(str)
    str.split('&').map { |pair| pair.split('=') }.to_h
  end
end

class Response
  attr_accessor :status, :headers, :body
  
  def initialize
    @status = 200
    @headers = {'Content-Type' => 'text/html'}
    @body = ''
  end
  
  def json(data)
    @headers['Content-Type'] = 'application/json'
    @body = JSON.generate(data)
  end
  
  def html(content)
    @headers['Content-Type'] = 'text/html'
    @body = content
  end
  
  def send(socket)
    socket.print "HTTP/1.1 #{@status} OK\r\n"
    @headers.each { |k, v| socket.print "#{k}: #{v}\r\n" }
    socket.print "\r\n"
    socket.print @body
  end
end

class WebFramework
  def initialize
    @routes = []
    @middlewares = []
  end
  
  def use(&block)
    @middlewares << block
  end
  
  def get(pattern, &handler)
    @routes << {method: 'GET', pattern: pattern_to_regex(pattern), handler: handler}
  end
  
  def post(pattern, &handler)
    @routes << {method: 'POST', pattern: pattern_to_regex(pattern), handler: handler}
  end
  
  def listen(port)
    server = TCPServer.new(port)
    puts "Server listening on http://localhost:#{port}"
    
    loop do
      Thread.new(server.accept) do |client|
        handle_request(client)
      end
    end
  end
  
  private
  
  def pattern_to_regex(pattern)
    Regexp.new("^#{pattern.gsub(/:(\w+)/, '(?<\1>[^/]+)')}$")
  end
  
  def handle_request(client)
    request = Request.new(client)
    response = Response.new
    
    # Run middlewares
    @middlewares.each { |mw| return unless mw.call(request, response) }
    
    # Match route
    @routes.each do |route|
      if route[:method] == request.method && (match = route[:pattern].match(request.path))
        match.names.each { |name| request.query[name] = match[name] }
        route[:handler].call(request, response)
        response.send(client)
        return
      end
    end
    
    response.status = 404
    response.html('<h1>404 Not Found</h1>')
    response.send(client)
  ensure
    client.close
  end
end

# Demo
app = WebFramework.new

app.use do |req, res|
  puts "#{req.method} #{req.path}"
  true
end

app.get('/') do |req, res|
  res.html('<h1>Welcome to Mini Framework!</h1><p>Try /api/hello or /user/123</p>')
end

app.get('/api/hello') do |req, res|
  res.json({message: 'Hello, World!', timestamp: Time.now.to_i})
end

app.get('/user/:id') do |req, res|
  res.html("<h1>User Profile</h1><p>User ID: #{req.query['id']}</p>")
end

app.listen(8080) if __FILE__ == $0
