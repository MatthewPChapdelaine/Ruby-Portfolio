#!/usr/bin/env ruby
# frozen_string_literal: true

# Complete Interpreter with Lexer, Parser, AST, and REPL
# Implements a simple programming language with variables, arithmetic, conditionals, and functions

# Token types for the lexer
module TokenType
  NUMBER = :number
  IDENTIFIER = :identifier
  PLUS = :plus
  MINUS = :minus
  MULTIPLY = :multiply
  DIVIDE = :divide
  LPAREN = :lparen
  RPAREN = :rparen
  LBRACE = :lbrace
  RBRACE = :rbrace
  ASSIGN = :assign
  SEMICOLON = :semicolon
  IF = :if
  ELSE = :else
  WHILE = :while
  DEF = :def
  RETURN = :return
  COMMA = :comma
  EQ = :eq
  LT = :lt
  GT = :gt
  EOF = :eof
end

# Token structure
Token = Struct.new(:type, :value, :line, :column) do
  def to_s
    "Token(#{type}, #{value.inspect}, #{line}:#{column})"
  end
end

# Lexer: Converts source code into tokens
class Lexer
  KEYWORDS = {
    'if' => TokenType::IF,
    'else' => TokenType::ELSE,
    'while' => TokenType::WHILE,
    'def' => TokenType::DEF,
    'return' => TokenType::RETURN
  }.freeze

  def initialize(source)
    @source = source
    @position = 0
    @line = 1
    @column = 1
    @current_char = @source[@position]
  end

  def tokenize
    tokens = []
    until @current_char.nil?
      case @current_char
      when /\s/
        skip_whitespace
      when /\d/
        tokens << number
      when /[a-zA-Z_]/
        tokens << identifier_or_keyword
      when '+'
        tokens << make_token(TokenType::PLUS, '+')
        advance
      when '-'
        tokens << make_token(TokenType::MINUS, '-')
        advance
      when '*'
        tokens << make_token(TokenType::MULTIPLY, '*')
        advance
      when '/'
        tokens << make_token(TokenType::DIVIDE, '/')
        advance
      when '('
        tokens << make_token(TokenType::LPAREN, '(')
        advance
      when ')'
        tokens << make_token(TokenType::RPAREN, ')')
        advance
      when '{'
        tokens << make_token(TokenType::LBRACE, '{')
        advance
      when '}'
        tokens << make_token(TokenType::RBRACE, '}')
        advance
      when ';'
        tokens << make_token(TokenType::SEMICOLON, ';')
        advance
      when ','
        tokens << make_token(TokenType::COMMA, ',')
        advance
      when '='
        if peek == '='
          tokens << make_token(TokenType::EQ, '==')
          advance
          advance
        else
          tokens << make_token(TokenType::ASSIGN, '=')
          advance
        end
      when '<'
        tokens << make_token(TokenType::LT, '<')
        advance
      when '>'
        tokens << make_token(TokenType::GT, '>')
        advance
      else
        raise "Unexpected character: #{@current_char} at #{@line}:#{@column}"
      end
    end
    tokens << make_token(TokenType::EOF, nil)
    tokens
  end

  private

  def advance
    @position += 1
    @column += 1
    @current_char = @position < @source.length ? @source[@position] : nil
  end

  def peek
    pos = @position + 1
    pos < @source.length ? @source[pos] : nil
  end

  def skip_whitespace
    while @current_char =~ /\s/
      if @current_char == "\n"
        @line += 1
        @column = 0
      end
      advance
    end
  end

  def number
    start_column = @column
    num_str = String.new
    while @current_char =~ /\d/
      num_str << @current_char
      advance
    end
    make_token(TokenType::NUMBER, num_str.to_i, start_column)
  end

  def identifier_or_keyword
    start_column = @column
    id_str = String.new
    while @current_char =~ /[a-zA-Z0-9_]/
      id_str << @current_char
      advance
    end
    type = KEYWORDS[id_str] || TokenType::IDENTIFIER
    make_token(type, id_str, start_column)
  end

  def make_token(type, value, column = @column)
    Token.new(type, value, @line, column)
  end
end

# AST Node classes
class ASTNode
  def accept(visitor)
    raise NotImplementedError
  end
end

class NumberNode < ASTNode
  attr_reader :value

  def initialize(value)
    @value = value
  end

  def accept(visitor)
    visitor.visit_number(self)
  end

  def to_s
    "Number(#{@value})"
  end
end

class BinaryOpNode < ASTNode
  attr_reader :left, :operator, :right

  def initialize(left, operator, right)
    @left = left
    @operator = operator
    @right = right
  end

  def accept(visitor)
    visitor.visit_binary_op(self)
  end

  def to_s
    "BinaryOp(#{@left}, #{@operator}, #{@right})"
  end
end

class UnaryOpNode < ASTNode
  attr_reader :operator, :operand

  def initialize(operator, operand)
    @operator = operator
    @operand = operand
  end

  def accept(visitor)
    visitor.visit_unary_op(self)
  end
end

class VariableNode < ASTNode
  attr_reader :name

  def initialize(name)
    @name = name
  end

  def accept(visitor)
    visitor.visit_variable(self)
  end
end

class AssignmentNode < ASTNode
  attr_reader :name, :value

  def initialize(name, value)
    @name = name
    @value = value
  end

  def accept(visitor)
    visitor.visit_assignment(self)
  end
end

class IfNode < ASTNode
  attr_reader :condition, :then_branch, :else_branch

  def initialize(condition, then_branch, else_branch = nil)
    @condition = condition
    @then_branch = then_branch
    @else_branch = else_branch
  end

  def accept(visitor)
    visitor.visit_if(self)
  end
end

class WhileNode < ASTNode
  attr_reader :condition, :body

  def initialize(condition, body)
    @condition = condition
    @body = body
  end

  def accept(visitor)
    visitor.visit_while(self)
  end
end

class FunctionDefNode < ASTNode
  attr_reader :name, :params, :body

  def initialize(name, params, body)
    @name = name
    @params = params
    @body = body
  end

  def accept(visitor)
    visitor.visit_function_def(self)
  end
end

class FunctionCallNode < ASTNode
  attr_reader :name, :arguments

  def initialize(name, arguments)
    @name = name
    @arguments = arguments
  end

  def accept(visitor)
    visitor.visit_function_call(self)
  end
end

class ReturnNode < ASTNode
  attr_reader :value

  def initialize(value)
    @value = value
  end

  def accept(visitor)
    visitor.visit_return(self)
  end
end

class BlockNode < ASTNode
  attr_reader :statements

  def initialize(statements)
    @statements = statements
  end

  def accept(visitor)
    visitor.visit_block(self)
  end
end

# Parser: Converts tokens into an Abstract Syntax Tree
class Parser
  def initialize(tokens)
    @tokens = tokens
    @position = 0
    @current_token = @tokens[@position]
  end

  def parse
    statements = []
    statements << statement until @current_token.type == TokenType::EOF
    BlockNode.new(statements)
  end

  private

  def advance
    @position += 1
    @current_token = @tokens[@position]
  end

  def expect(type)
    raise "Expected #{type}, got #{@current_token.type}" unless @current_token.type == type
    token = @current_token
    advance
    token
  end

  def statement
    case @current_token.type
    when TokenType::IF
      if_statement
    when TokenType::WHILE
      while_statement
    when TokenType::DEF
      function_definition
    when TokenType::RETURN
      return_statement
    when TokenType::LBRACE
      block
    when TokenType::IDENTIFIER
      if peek_token&.type == TokenType::ASSIGN
        assignment
      else
        expr = expression
        expect(TokenType::SEMICOLON) if @current_token.type == TokenType::SEMICOLON
        expr
      end
    else
      expr = expression
      expect(TokenType::SEMICOLON) if @current_token.type == TokenType::SEMICOLON
      expr
    end
  end

  def if_statement
    expect(TokenType::IF)
    expect(TokenType::LPAREN)
    condition = expression
    expect(TokenType::RPAREN)
    then_branch = statement
    else_branch = nil
    if @current_token.type == TokenType::ELSE
      advance
      else_branch = statement
    end
    IfNode.new(condition, then_branch, else_branch)
  end

  def while_statement
    expect(TokenType::WHILE)
    expect(TokenType::LPAREN)
    condition = expression
    expect(TokenType::RPAREN)
    body = statement
    WhileNode.new(condition, body)
  end

  def function_definition
    expect(TokenType::DEF)
    name = expect(TokenType::IDENTIFIER).value
    expect(TokenType::LPAREN)
    params = []
    unless @current_token.type == TokenType::RPAREN
      params << expect(TokenType::IDENTIFIER).value
      while @current_token.type == TokenType::COMMA
        advance
        params << expect(TokenType::IDENTIFIER).value
      end
    end
    expect(TokenType::RPAREN)
    body = statement
    FunctionDefNode.new(name, params, body)
  end

  def return_statement
    expect(TokenType::RETURN)
    value = expression
    expect(TokenType::SEMICOLON) if @current_token.type == TokenType::SEMICOLON
    ReturnNode.new(value)
  end

  def assignment
    name = expect(TokenType::IDENTIFIER).value
    expect(TokenType::ASSIGN)
    value = expression
    expect(TokenType::SEMICOLON) if @current_token.type == TokenType::SEMICOLON
    AssignmentNode.new(name, value)
  end

  def block
    expect(TokenType::LBRACE)
    statements = []
    statements << statement while @current_token.type != TokenType::RBRACE
    expect(TokenType::RBRACE)
    BlockNode.new(statements)
  end

  def expression
    comparison
  end

  def comparison
    left = term
    while [:eq, :lt, :gt].include?(@current_token.type)
      op = @current_token.type
      advance
      right = term
      left = BinaryOpNode.new(left, op, right)
    end
    left
  end

  def term
    left = factor
    while [:plus, :minus].include?(@current_token.type)
      op = @current_token.type
      advance
      right = factor
      left = BinaryOpNode.new(left, op, right)
    end
    left
  end

  def factor
    left = unary
    while [:multiply, :divide].include?(@current_token.type)
      op = @current_token.type
      advance
      right = unary
      left = BinaryOpNode.new(left, op, right)
    end
    left
  end

  def unary
    if [:plus, :minus].include?(@current_token.type)
      op = @current_token.type
      advance
      UnaryOpNode.new(op, unary)
    else
      primary
    end
  end

  def primary
    case @current_token.type
    when TokenType::NUMBER
      node = NumberNode.new(@current_token.value)
      advance
      node
    when TokenType::IDENTIFIER
      name = @current_token.value
      advance
      if @current_token.type == TokenType::LPAREN
        function_call(name)
      else
        VariableNode.new(name)
      end
    when TokenType::LPAREN
      advance
      node = expression
      expect(TokenType::RPAREN)
      node
    else
      raise "Unexpected token: #{@current_token}"
    end
  end

  def function_call(name)
    expect(TokenType::LPAREN)
    arguments = []
    unless @current_token.type == TokenType::RPAREN
      arguments << expression
      while @current_token.type == TokenType::COMMA
        advance
        arguments << expression
      end
    end
    expect(TokenType::RPAREN)
    FunctionCallNode.new(name, arguments)
  end

  def peek_token
    pos = @position + 1
    pos < @tokens.length ? @tokens[pos] : nil
  end
end

# Return value exception for early returns
class ReturnValue < StandardError
  attr_reader :value

  def initialize(value)
    @value = value
    super()
  end
end

# Interpreter: Executes the AST
class Interpreter
  def initialize
    @global_scope = {}
    @functions = {}
  end

  def interpret(ast)
    ast.accept(self)
  rescue ReturnValue => e
    e.value
  end

  def visit_number(node)
    node.value
  end

  def visit_binary_op(node)
    left = node.left.accept(self)
    right = node.right.accept(self)

    case node.operator
    when :plus then left + right
    when :minus then left - right
    when :multiply then left * right
    when :divide then left / right
    when :eq then left == right ? 1 : 0
    when :lt then left < right ? 1 : 0
    when :gt then left > right ? 1 : 0
    else raise "Unknown operator: #{node.operator}"
    end
  end

  def visit_unary_op(node)
    operand = node.operand.accept(self)
    case node.operator
    when :plus then operand
    when :minus then -operand
    else raise "Unknown unary operator: #{node.operator}"
    end
  end

  def visit_variable(node)
    @global_scope[node.name] || raise("Undefined variable: #{node.name}")
  end

  def visit_assignment(node)
    value = node.value.accept(self)
    @global_scope[node.name] = value
    value
  end

  def visit_if(node)
    condition = node.condition.accept(self)
    if condition != 0
      node.then_branch.accept(self)
    elsif node.else_branch
      node.else_branch.accept(self)
    end
  end

  def visit_while(node)
    result = nil
    result = node.body.accept(self) while node.condition.accept(self) != 0
    result
  end

  def visit_function_def(node)
    @functions[node.name] = node
    nil
  end

  def visit_function_call(node)
    func = @functions[node.name] || raise("Undefined function: #{node.name}")
    raise "Wrong number of arguments" if func.params.length != node.arguments.length

    # Save current scope
    saved_scope = @global_scope.dup

    # Bind arguments to parameters
    func.params.each_with_index do |param, i|
      @global_scope[param] = node.arguments[i].accept(self)
    end

    # Execute function body
    begin
      result = func.body.accept(self)
    rescue ReturnValue => e
      result = e.value
    end

    # Restore scope
    @global_scope = saved_scope
    result
  end

  def visit_return(node)
    value = node.value.accept(self)
    raise ReturnValue.new(value)
  end

  def visit_block(node)
    result = nil
    node.statements.each { |stmt| result = stmt.accept(self) }
    result
  end
end

# REPL: Read-Eval-Print Loop
class REPL
  def initialize
    @interpreter = Interpreter.new
    @history = []
  end

  def run
    puts "Welcome to the Ruby Interpreter!"
    puts "Type 'exit' to quit, 'help' for help"
    puts

    loop do
      print ">> "
      input = gets&.chomp
      break if input.nil? || input == "exit"

      next if input.strip.empty?

      case input
      when "help"
        show_help
      when "clear"
        system("clear") || system("cls")
      when "history"
        show_history
      else
        execute(input)
      end
    end

    puts "\nGoodbye!"
  end

  private

  def execute(source)
    @history << source
    lexer = Lexer.new(source)
    tokens = lexer.tokenize
    parser = Parser.new(tokens)
    ast = parser.parse
    result = @interpreter.interpret(ast)
    puts "=> #{result}" unless result.nil?
  rescue StandardError => e
    puts "Error: #{e.message}"
    puts e.backtrace.first(3).join("\n") if ENV['DEBUG']
  end

  def show_help
    puts <<~HELP
      Available commands:
        exit     - Exit the REPL
        help     - Show this help message
        clear    - Clear the screen
        history  - Show command history

      Language features:
        Variables:    x = 10;
        Arithmetic:   x + y * 2;
        Comparison:   x == 5; x < 10;
        If/Else:      if (x > 5) { y = 1; } else { y = 0; }
        While loops:  while (x > 0) { x = x - 1; }
        Functions:    def add(a, b) { return a + b; }
        Call:         add(3, 4);
    HELP
  end

  def show_history
    @history.each_with_index do |cmd, i|
      puts "#{i + 1}: #{cmd}"
    end
  end
end

# Demo: Run example programs
def demo
  puts "=" * 60
  puts "COMPILER/INTERPRETER DEMO"
  puts "=" * 60
  puts

  examples = [
    {
      title: "Basic Arithmetic",
      code: "2 + 3 * 4;"
    },
    {
      title: "Variables and Assignment",
      code: "x = 10; y = 20; x + y;"
    },
    {
      title: "Conditional Logic",
      code: "x = 15; if (x > 10) { y = 100; } else { y = 50; } y;"
    },
    {
      title: "While Loop (Factorial)",
      code: "n = 5; result = 1; while (n > 0) { result = result * n; n = n - 1; } result;"
    },
    {
      title: "Function Definition and Call",
      code: "def square(x) { return x * x; } square(7);"
    },
    {
      title: "Recursive Function (Fibonacci)",
      code: <<~CODE.strip
        def fib(n) {
          if (n < 2) {
            return n;
          } else {
            return fib(n - 1) + fib(n - 2);
          }
        }
        fib(10);
      CODE
    }
  ]

  interpreter = Interpreter.new

  examples.each do |example|
    puts "Example: #{example[:title]}"
    puts "Code: #{example[:code]}"
    puts

    begin
      lexer = Lexer.new(example[:code])
      tokens = lexer.tokenize
      parser = Parser.new(tokens)
      ast = parser.parse
      result = interpreter.interpret(ast)
      puts "Result: #{result}"
    rescue StandardError => e
      puts "Error: #{e.message}"
    end

    puts "-" * 60
    puts
  end
end

# Main execution
if __FILE__ == $PROGRAM_NAME
  if ARGV.include?("--demo")
    demo
  elsif ARGV.include?("--repl")
    REPL.new.run
  else
    puts "Usage: ruby #{File.basename(__FILE__)} [--demo|--repl]"
    puts
    puts "Options:"
    puts "  --demo    Run demonstration examples"
    puts "  --repl    Start interactive REPL"
    puts
    print "Start REPL? (y/n): "
    response = gets&.chomp&.downcase
    if response == 'y'
      REPL.new.run
    else
      demo
    end
  end
end
