#!/usr/bin/env ruby
# Huffman Compression Tool

class HuffmanNode
  attr_accessor :char, :freq, :left, :right
  
  def initialize(char = nil, freq = 0, left = nil, right = nil)
    @char, @freq, @left, @right = char, freq, left, right
  end
  
  def leaf?
    @left.nil? && @right.nil?
  end
end

class HuffmanEncoder
  def initialize
    @code_table = {}
  end
  
  def encode(text)
    frequencies = text.chars.group_by(&:itself).transform_values(&:count)
    @root = build_tree(frequencies)
    @code_table = {}
    generate_code_table(@root, '')
    
    encoded = text.chars.map { |c| @code_table[c] }.join
    {bits: encoded, codes: @code_table}
  end
  
  def decode(bits)
    decoded = ''
    current = @root
    bits.each_char do |bit|
      current = bit == '0' ? current.left : current.right
      if current.leaf?
        decoded += current.char
        current = @root
      end
    end
    decoded
  end
  
  private
  
  def build_tree(frequencies)
    nodes = frequencies.map { |char, freq| HuffmanNode.new(char, freq) }
    
    until nodes.size == 1
      nodes.sort_by!(&:freq)
      left, right = nodes.shift(2)
      nodes << HuffmanNode.new(nil, left.freq + right.freq, left, right)
    end
    nodes.first
  end
  
  def generate_code_table(node, code)
    return unless node
    if node.leaf?
      @code_table[node.char] = code.empty? ? '0' : code
      return
    end
    generate_code_table(node.left, code + '0')
    generate_code_table(node.right, code + '1')
  end
end

# Demo
puts "=== Huffman Compression Tool ===\n\n"

text = "HUFFMAN COMPRESSION IS AWESOME!"
puts "Original: #{text}"

encoder = HuffmanEncoder.new
result = encoder.encode(text)

puts "\nEncoded: #{result[:bits][0...50]}..."
puts "Original bits: #{text.length * 8}"
puts "Compressed bits: #{result[:bits].length}"
puts "Compression: #{'%.1f' % ((1 - result[:bits].length / (text.length * 8.0)) * 100)}%"

decoded = encoder.decode(result[:bits])
puts "\nDecoded: #{decoded}"
puts "Match: #{decoded == text}"
