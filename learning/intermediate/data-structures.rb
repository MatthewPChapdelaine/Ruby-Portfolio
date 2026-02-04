#!/usr/bin/env ruby
# Data Structures - Linked List, Binary Search Tree, and Hash Map
#
# Run: ruby data-structures.rb

# Linked List Node
class ListNode
  attr_accessor :value, :next_node
  
  def initialize(value)
    @value = value
    @next_node = nil
  end
end

# Linked List
class LinkedList
  def initialize
    @head = nil
  end
  
  def append(value)
    new_node = ListNode.new(value)
    if @head.nil?
      @head = new_node
      return
    end
    
    current = @head
    current = current.next_node while current.next_node
    current.next_node = new_node
  end
  
  def prepend(value)
    new_node = ListNode.new(value)
    new_node.next_node = @head
    @head = new_node
  end
  
  def find(value)
    current = @head
    while current
      return true if current.value == value
      current = current.next_node
    end
    false
  end
  
  def delete(value)
    return false if @head.nil?
    
    if @head.value == value
      @head = @head.next_node
      return true
    end
    
    current = @head
    while current.next_node
      if current.next_node.value == value
        current.next_node = current.next_node.next_node
        return true
      end
      current = current.next_node
    end
    false
  end
  
  def to_a
    result = []
    current = @head
    while current
      result << current.value
      current = current.next_node
    end
    result
  end
end

# Binary Search Tree Node
class TreeNode
  attr_accessor :value, :left, :right
  
  def initialize(value)
    @value = value
    @left = nil
    @right = nil
  end
end

# Binary Search Tree
class BinarySearchTree
  def initialize
    @root = nil
  end
  
  def insert(value)
    @root = insert_node(@root, value)
  end
  
  def search(value)
    search_node(@root, value)
  end
  
  def inorder_traversal
    result = []
    inorder(@root, result)
    result
  end
  
  private
  
  def insert_node(node, value)
    return TreeNode.new(value) if node.nil?
    
    if value < node.value
      node.left = insert_node(node.left, value)
    elsif value > node.value
      node.right = insert_node(node.right, value)
    end
    
    node
  end
  
  def search_node(node, value)
    return false if node.nil?
    return true if value == node.value
    
    value < node.value ? search_node(node.left, value) : search_node(node.right, value)
  end
  
  def inorder(node, result)
    return if node.nil?
    inorder(node.left, result)
    result << node.value
    inorder(node.right, result)
  end
end

# Hash Map implementation
class HashMap
  def initialize
    @buckets = {}
    @size = 0
  end
  
  def put(key, value)
    index = hash(key)
    
    @buckets[index] ||= []
    
    pair = @buckets[index].find { |p| p[0] == key }
    if pair
      pair[1] = value
    else
      @buckets[index] << [key, value]
      @size += 1
    end
  end
  
  def get(key)
    index = hash(key)
    return nil unless @buckets[index]
    
    pair = @buckets[index].find { |p| p[0] == key }
    pair ? pair[1] : nil
  end
  
  def remove(key)
    index = hash(key)
    return false unless @buckets[index]
    
    initial_size = @buckets[index].size
    @buckets[index].reject! { |p| p[0] == key }
    
    if @buckets[index].size < initial_size
      @size -= 1
      true
    else
      false
    end
  end
  
  def size
    @size
  end
  
  private
  
  def hash(key)
    key.hash.abs
  end
end

puts "=== Data Structures Demo ===\n\n"

# Linked List Demo
puts "1. Linked List:"
list = LinkedList.new
list.append(10)
list.append(20)
list.append(30)
list.prepend(5)
puts "   List: #{list.to_a.join(' -> ')}"
puts "   Find 20: #{list.find(20) ? 'Found' : 'Not found'}"
list.delete(20)
puts "   After delete 20: #{list.to_a.join(' -> ')}\n\n"

# Binary Search Tree Demo
puts "2. Binary Search Tree:"
bst = BinarySearchTree.new
values = [50, 30, 70, 20, 40, 60, 80]
values.each { |val| bst.insert(val) }
puts "   Inserted: #{values.join(', ')}"
puts "   Inorder traversal (sorted): #{bst.inorder_traversal.join(', ')}"
puts "   Search 40: #{bst.search(40) ? 'Found' : 'Not found'}"
puts "   Search 99: #{bst.search(99) ? 'Found' : 'Not found'}\n\n"

# Hash Map Demo
puts "3. Hash Map:"
map = HashMap.new
map.put('name', 'Alice')
map.put('age', '28')
map.put('city', 'New York')
puts "   Size: #{map.size}"
puts "   Get 'name': #{map.get('name')}"
puts "   Get 'age': #{map.get('age')}"
map.remove('age')
puts "   After removing 'age', size: #{map.size}"
puts "   Get 'age': #{map.get('age') || 'nil'}"

puts "\n✓ Demo complete"
