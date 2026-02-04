#!/usr/bin/env ruby
# API Client - REST API client with authentication, error handling, and retries
#
# Run: ruby api-client.rb

require 'net/http'
require 'json'
require 'uri'

class APIClient
  attr_accessor :max_retries, :retry_delay
  
  def initialize(base_url)
    @base_url = base_url.chomp('/')
    @headers = {}
    @max_retries = 3
    @retry_delay = 1
  end
  
  # Set authentication token
  def set_auth_token(token)
    @headers['Authorization'] = "Bearer #{token}"
  end
  
  # Set API key
  def set_api_key(key, header = 'X-API-Key')
    @headers[header] = key
  end
  
  # Set custom header
  def set_header(name, value)
    @headers[name] = value
  end
  
  # Make HTTP request with retry logic
  def request(method, endpoint, data = nil, retry_count = 0)
    url = "#{@base_url}/#{endpoint.sub(/^\//, '')}"
    uri = URI.parse(url)
    
    http = Net::HTTP.new(uri.host, uri.port)
    http.use_ssl = (uri.scheme == 'https')
    http.read_timeout = 30
    
    request = case method.upcase
              when 'GET' then Net::HTTP::Get.new(uri.request_uri)
              when 'POST' then Net::HTTP::Post.new(uri.request_uri)
              when 'PUT' then Net::HTTP::Put.new(uri.request_uri)
              when 'DELETE' then Net::HTTP::Delete.new(uri.request_uri)
              else raise "Unsupported method: #{method}"
              end
    
    # Set headers
    request['Content-Type'] = 'application/json'
    @headers.each { |key, value| request[key] = value }
    
    # Set request body
    request.body = data.to_json if data && %w[POST PUT PATCH].include?(method.upcase)
    
    response = http.request(request)
    status = response.code.to_i
    
    # Handle 5xx errors with retry
    if status >= 500 && status < 600 && retry_count < @max_retries
      puts "  ⚠ Retry attempt #{retry_count + 1} after HTTP #{status}"
      sleep(@retry_delay)
      return request(method, endpoint, data, retry_count + 1)
    end
    
    {
      status: status,
      body: response.body,
      success: status >= 200 && status < 300
    }
  rescue StandardError => e
    if retry_count < @max_retries
      puts "  ⚠ Retry attempt #{retry_count + 1} after error: #{e.message}"
      sleep(@retry_delay)
      return request(method, endpoint, data, retry_count + 1)
    end
    raise "Request failed: #{e.message}"
  end
  
  # GET request
  def get(endpoint)
    request('GET', endpoint)
  end
  
  # POST request
  def post(endpoint, data)
    request('POST', endpoint, data)
  end
  
  # PUT request
  def put(endpoint, data)
    request('PUT', endpoint, data)
  end
  
  # DELETE request
  def delete(endpoint)
    request('DELETE', endpoint)
  end
  
  # Parse JSON response
  def parse_json(response)
    raise "API request failed with status: #{response[:status]}" unless response[:success]
    
    JSON.parse(response[:body], symbolize_names: true)
  rescue JSON::ParserError => e
    raise "JSON parsing failed: #{e.message}"
  end
end

puts "=== API Client Demo ===\n\n"

# Initialize client with JSONPlaceholder API
client = APIClient.new('https://jsonplaceholder.typicode.com')

# Example 1: GET request
puts "1. GET request - Fetch user:"
begin
  response = client.get('/users/1')
  user = client.parse_json(response)
  puts "   Status: #{response[:status]}"
  puts "   User: #{user[:name]} (#{user[:email]})\n\n"
rescue StandardError => e
  puts "   Error: #{e.message}\n\n"
end

# Example 2: GET with query parameters
puts "2. GET request - Fetch posts:"
begin
  response = client.get('/posts?userId=1&_limit=3')
  posts = client.parse_json(response)
  puts "   Found #{posts.length} posts:"
  posts.each do |post|
    puts "     - #{post[:title][0..40]}..."
  end
  puts "\n"
rescue StandardError => e
  puts "   Error: #{e.message}\n\n"
end

# Example 3: POST request
puts "3. POST request - Create new post:"
begin
  new_post = {
    title: 'Test Post',
    body: 'This is a test post created by API client',
    userId: 1
  }
  
  response = client.post('/posts', new_post)
  created = client.parse_json(response)
  puts "   Status: #{response[:status]}"
  puts "   Created post ID: #{created[:id]}\n\n"
rescue StandardError => e
  puts "   Error: #{e.message}\n\n"
end

# Example 4: PUT request
puts "4. PUT request - Update post:"
begin
  updated = {
    id: 1,
    title: 'Updated Title',
    body: 'Updated body content',
    userId: 1
  }
  
  response = client.put('/posts/1', updated)
  result = client.parse_json(response)
  puts "   Status: #{response[:status]}"
  puts "   Updated post title: #{result[:title]}\n\n"
rescue StandardError => e
  puts "   Error: #{e.message}\n\n"
end

# Example 5: DELETE request
puts "5. DELETE request - Remove post:"
begin
  response = client.delete('/posts/1')
  puts "   Status: #{response[:status]}"
  puts "   Success: #{response[:success] ? 'Yes' : 'No'}\n\n"
rescue StandardError => e
  puts "   Error: #{e.message}\n\n"
end

# Example 6: Authentication
puts "6. API with authentication:"
auth_client = APIClient.new('https://api.example.com')
auth_client.set_auth_token('your-token-here')
auth_client.set_header('X-Custom-Header', 'custom-value')
puts "   ✓ Authentication headers configured"
puts "   ✓ Client ready for authenticated requests\n\n"

# Example 7: Error handling
puts "7. Error handling - Invalid endpoint:"
begin
  response = client.get('/invalid-endpoint-xyz')
  if !response[:success]
    puts "   ⚠ Request failed with status: #{response[:status]}"
  end
rescue StandardError => e
  puts "   Error caught: #{e.message}"
end

puts "\n✓ API client demo complete"
