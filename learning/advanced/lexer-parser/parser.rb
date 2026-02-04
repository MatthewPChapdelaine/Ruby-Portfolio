#!/usr/bin/env ruby
# Expression Lexer and Parser with AST Evaluation

Token = Struct.new(:type, :value)

class Lexer
  def initialize(text)
    @text = text
    @pos = 0
  end
  
  def tokenize
    tokens = []
    
    while @pos < @text.length
      char = @text[@pos]
      
      if char =~ /\s/
        @pos += 1
        next
      end
      
      if char =~ /\d/
        tokens << read_number
        next
      end
      
      tokens << case char
      when '+' then Token.new(:PLUS, '+')
      when '-' then Token.new(:MINUS, '-')
      when '*' then Token.new(:MULTIPLY, '*')
      when '/' then Token.new(:DIVIDE, '/')
      when '(' then Token.new(:LPAREN, '(')
      when ')' then Token.new(:RPAREN, ')')
      else raise "Unknown character: #{char}"
      end
      @pos += 1
    end
    
    tokens << Token.new(:EOF)
    tokens
  end
  
  private
  
  def read_number
    start = @pos
    @pos += 1 while @pos < @text.length && @text[@pos] =~ /\d/
    Token.new(:NUMBER, @text[start...@pos])
  end
end

class Parser
  def initialize(tokens)
    @tokens = tokens
    @pos = 0
  end
  
  def parse
    parse_expression
  end
  
  private
  
  def current
    @tokens[@pos]
  end
  
  def consume
    @pos += 1
  end
  
  def parse_expression
    result = parse_term
    
    while [:PLUS, :MINUS].include?(current.type)
      op = current.type
      consume
      result = op == :PLUS ? result + parse_term : result - parse_term
    end
    
    result
  end
  
  def parse_term
    result = parse_factor
    
    while [:MULTIPLY, :DIVIDE].include?(current.type)
      op = current.type
      consume
      result = op == :MULTIPLY ? result * parse_factor : result / parse_factor
    end
    
    result
  end
  
  def parse_factor
    token = current
    
    case token.type
    when :NUMBER
      consume
      token.value.to_i
    when :LPAREN
      consume
      result = parse_expression
      consume  # RPAREN
      result
    else
      raise "Unexpected token: #{token.type}"
    end
  end
end

# Demo
puts "=== Expression Lexer & Parser ===\n\n"

expressions = [
  "2 + 3 * 4",
  "(2 + 3) * 4",
  "10 - 2 * 3",
  "100 / 5 + 3"
]

expressions.each do |expr|
  lexer = Lexer.new(expr)
  tokens = lexer.tokenize
  parser = Parser.new(tokens)
  result = parser.parse
  puts "#{expr} = #{result}"
end
