#!/usr/bin/env ruby
# Object Pool Implementation

class ObjectPool
  def initialize(klass, max_size = 100)
    @klass = klass
    @max_size = max_size
    @pool = []
    @created = 0
  end
  
  def acquire
    if @pool.empty?
      @created += 1
      @klass.new
    else
      @pool.pop
    end
  end
  
  def release(obj)
    @pool << obj if @pool.size < @max_size
  end
  
  attr_reader :created
  
  def available_count
    @pool.size
  end
end

class MemoryBlock
  attr_accessor :data, :size
  
  def initialize(size = 0)
    @size = size
    @data = "\0" * size if size > 0
  end
end

# Benchmark
puts "=== Memory Pool Benchmark ===\n\n"

ITERATIONS = 100_000
BLOCK_SIZE = 1024

# Without pool
start = Time.now
ITERATIONS.times { MemoryBlock.new(BLOCK_SIZE) }
without_pool = (Time.now - start) * 1000

# With pool
pool = ObjectPool.new(MemoryBlock, 100)
start = Time.now
ITERATIONS.times do
  block = pool.acquire
  block.size = BLOCK_SIZE
  pool.release(block)
end
with_pool = (Time.now - start) * 1000

puts "Without Pool: #{'%.2f' % without_pool}ms"
puts "With Pool:    #{'%.2f' % with_pool}ms"
puts "\nObjects created: #{pool.created}"
puts "Objects pooled: #{pool.available_count}"
puts "Speedup: #{'%.1f' % (ITERATIONS / pool.created.to_f)}x reuse"
