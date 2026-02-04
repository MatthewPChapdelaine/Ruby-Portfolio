#!/usr/bin/env ruby
# Web Scraper - Make HTTP requests and parse HTML/JSON responses
#
# Run: ruby web-scraper.rb
# Requirements: gem install httparty nokogiri

require 'net/http'
require 'json'
require 'uri'

class WebScraper
  USER_AGENT = 'Mozilla/5.0 (Ruby WebScraper/1.0)'
  
  # Make HTTP GET request
  def get(url, headers = {})
    uri = URI.parse(url)
    http = Net::HTTP.new(uri.host, uri.port)
    http.use_ssl = (uri.scheme == 'https')
    http.read_timeout = 30
    
    request = Net::HTTP::Get.new(uri.request_uri)
    request['User-Agent'] = USER_AGENT
    headers.each { |key, value| request[key] = value }
    
    response = http.request(request)
    
    {
      status: response.code.to_i,
      body: response.body,
      headers: response.to_hash
    }
  rescue StandardError => e
    raise "Request failed: #{e.message}"
  end
  
  # Parse JSON response
  def parse_json(response)
    JSON.parse(response[:body], symbolize_names: true)
  rescue JSON::ParserError => e
    raise "JSON parsing failed: #{e.message}"
  end
  
  # Extract links from HTML
  def extract_links(html)
    links = []
    html.scan(/<a\s+(?:[^>]*?\s+)?href="([^"]*)"[^>]*>(.*?)<\/a>/im) do |match|
      links << {
        url: match[0],
        text: match[1].gsub(/<[^>]*>/, '').strip
      }
    end
    links
  end
  
  # Extract title from HTML
  def extract_title(html)
    match = html.match(/<title[^>]*>(.*?)<\/title>/im)
    match ? match[1].strip : nil
  end
  
  # Extract meta description
  def extract_meta_description(html)
    match = html.match(/<meta\s+name="description"\s+content="([^"]*)"[^>]*>/i)
    match ? match[1] : nil
  end
end

puts "=== Web Scraper Demo ===\n\n"

scraper = WebScraper.new

# Example 1: Fetch JSON data from API
puts "1. Fetching JSON from API:"
begin
  response = scraper.get('https://jsonplaceholder.typicode.com/users/1')
  puts "   Status: #{response[:status]}"
  
  data = scraper.parse_json(response)
  puts "   User: #{data[:name]} (#{data[:email]})"
  puts "   Company: #{data[:company][:name]}\n\n"
rescue StandardError => e
  puts "   Error: #{e.message}\n\n"
end

# Example 2: Fetch multiple resources
puts "2. Fetching multiple posts:"
begin
  response = scraper.get('https://jsonplaceholder.typicode.com/posts?_limit=3')
  posts = scraper.parse_json(response)
  
  posts.each do |post|
    puts "   - Post #{post[:id]}: #{post[:title][0..40]}..."
  end
  puts "\n"
rescue StandardError => e
  puts "   Error: #{e.message}\n\n"
end

# Example 3: Fetch HTML page
puts "3. Fetching HTML page:"
begin
  response = scraper.get('https://example.com')
  title = scraper.extract_title(response[:body])
  puts "   Page title: #{title}"
  
  links = scraper.extract_links(response[:body])
  puts "   Found #{links.length} links"
  
  if links.any?
    puts "   First link: #{links[0][:text]} -> #{links[0][:url]}"
  end
rescue StandardError => e
  puts "   Error: #{e.message}"
end

puts "\n✓ Scraping demo complete"
