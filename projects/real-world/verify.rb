#!/usr/bin/env ruby

# Verification script for Ruby real-world projects

require 'fileutils'

PROJECTS = {
  'blog-engine' => {
    required_files: %w[
      app.rb config.ru Gemfile README.md
      views/layouts/application.erb
      views/posts/index.erb views/posts/show.erb
      views/admin/dashboard.erb
      views/auth/login.erb views/auth/register.erb
      public/css/style.css
    ],
    description: 'Full-stack blogging platform with Sinatra'
  },
  'chat-application' => {
    required_files: %w[
      server.rb client.html Gemfile README.md
    ],
    description: 'Real-time WebSocket chat server'
  },
  'package-manager' => {
    required_files: %w[
      bin/pkgmgr Gemfile README.md
      lib/pkgmgr.rb
      lib/pkgmgr/manifest.rb
      lib/pkgmgr/lockfile.rb
      lib/pkgmgr/resolver.rb
      lib/pkgmgr/registry.rb
      lib/pkgmgr/package.rb
      lib/pkgmgr/installer.rb
    ],
    description: 'Dependency management tool with semver'
  }
}

def colorize(text, color_code)
  "\e[#{color_code}m#{text}\e[0m"
end

def green(text); colorize(text, 32); end
def red(text); colorize(text, 31); end
def yellow(text); colorize(text, 33); end
def cyan(text); colorize(text, 36); end

puts cyan("=" * 60)
puts cyan("Ruby Real-World Projects Verification")
puts cyan("=" * 60)
puts

all_passed = true

PROJECTS.each do |project_name, config|
  puts cyan("Checking #{project_name}...")
  puts "  Description: #{config[:description]}"
  
  missing_files = []
  
  config[:required_files].each do |file|
    path = File.join(project_name, file)
    if File.exist?(path)
      puts "  #{green('✓')} #{file}"
    else
      puts "  #{red('✗')} #{file} #{red('MISSING')}"
      missing_files << file
      all_passed = false
    end
  end
  
  if missing_files.empty?
    puts green("  ✓ All required files present\n\n")
  else
    puts red("  ✗ Missing #{missing_files.size} files\n\n")
  end
end

puts cyan("=" * 60)

if all_passed
  puts green("✓ All projects verified successfully!")
  puts
  puts "Quick start commands:"
  puts
  puts cyan("Blog Engine:")
  puts "  cd blog-engine && bundle install && ruby app.rb"
  puts "  Open http://localhost:4567"
  puts "  Login: admin@example.com / admin123"
  puts
  puts cyan("Chat Application:")
  puts "  cd chat-application && bundle install && ruby server.rb"
  puts "  Open http://localhost:9292"
  puts
  puts cyan("Package Manager:")
  puts "  cd package-manager && bundle install"
  puts "  ./bin/pkgmgr init --name=test-app"
  puts "  ./bin/pkgmgr add web-framework '^4.5.0'"
  puts "  ./bin/pkgmgr install"
  puts
  exit 0
else
  puts red("✗ Verification failed - some files are missing")
  exit 1
end
