#!/usr/bin/env ruby
# Sorting Algorithms - QuickSort, MergeSort, BubbleSort with performance comparison
#
# Run: ruby sorting-algorithms.rb

# QuickSort implementation
def quick_sort(arr)
  return arr if arr.length <= 1
  
  pivot = arr[0]
  left = arr[1..-1].select { |x| x < pivot }
  right = arr[1..-1].select { |x| x >= pivot }
  
  quick_sort(left) + [pivot] + quick_sort(right)
end

# MergeSort implementation
def merge_sort(arr)
  return arr if arr.length <= 1
  
  mid = arr.length / 2
  left = arr[0...mid]
  right = arr[mid..-1]
  
  merge(merge_sort(left), merge_sort(right))
end

def merge(left, right)
  result = []
  i = j = 0
  
  while i < left.length && j < right.length
    if left[i] <= right[j]
      result << left[i]
      i += 1
    else
      result << right[j]
      j += 1
    end
  end
  
  result + left[i..-1] + right[j..-1]
end

# BubbleSort implementation
def bubble_sort(arr)
  arr = arr.dup
  n = arr.length
  
  (n - 1).times do |i|
    swapped = false
    
    (n - i - 1).times do |j|
      if arr[j] > arr[j + 1]
        arr[j], arr[j + 1] = arr[j + 1], arr[j]
        swapped = true
      end
    end
    
    break unless swapped
  end
  
  arr
end

# Benchmark function
def benchmark(name, arr, &block)
  start_time = Time.now
  sorted = block.call(arr.dup)
  end_time = Time.now
  
  time_ms = (end_time - start_time) * 1000
  
  {
    name: name,
    time: time_ms,
    sorted: sorted
  }
end

# Verify sort is correct
def sorted?(arr)
  (0...arr.length - 1).all? { |i| arr[i] <= arr[i + 1] }
end

puts "=== Sorting Algorithms Demo ===\n\n"

# Test with small array
puts "1. Small Array Test:"
small = [64, 34, 25, 12, 22, 11, 90]
puts "   Original: #{small.join(', ')}"

quick_sorted = quick_sort(small)
puts "   QuickSort: #{quick_sorted.join(', ')}"

merge_sorted = merge_sort(small)
puts "   MergeSort: #{merge_sorted.join(', ')}"

bubble_sorted = bubble_sort(small)
puts "   BubbleSort: #{bubble_sorted.join(', ')}\n\n"

# Performance comparison with larger array
puts "2. Performance Comparison (1000 elements):"
large = (1..1000).to_a.shuffle

results = [
  benchmark('QuickSort', large) { |arr| quick_sort(arr) },
  benchmark('MergeSort', large) { |arr| merge_sort(arr) },
  benchmark('BubbleSort', large) { |arr| bubble_sort(arr) }
]

results.each do |result|
  verified = sorted?(result[:sorted]) ? '✓' : '✗'
  printf("   %-12s: %.4f ms %s\n", result[:name], result[:time], verified)
end

# Find fastest algorithm
fastest = results.min_by { |r| r[:time] }
puts "\n   Fastest: #{fastest[:name]}"

# Test with already sorted array
puts "\n3. Already Sorted Array (Best Case):"
sorted_arr = (1..1000).to_a

results = [
  benchmark('QuickSort', sorted_arr) { |arr| quick_sort(arr) },
  benchmark('MergeSort', sorted_arr) { |arr| merge_sort(arr) },
  benchmark('BubbleSort', sorted_arr) { |arr| bubble_sort(arr) }
]

results.each do |result|
  printf("   %-12s: %.4f ms\n", result[:name], result[:time])
end

# Test with reverse sorted array
puts "\n4. Reverse Sorted Array (Worst Case):"
reversed = (1..1000).to_a.reverse

results = [
  benchmark('QuickSort', reversed) { |arr| quick_sort(arr) },
  benchmark('MergeSort', reversed) { |arr| merge_sort(arr) },
  benchmark('BubbleSort', reversed) { |arr| bubble_sort(arr) }
]

results.each do |result|
  printf("   %-12s: %.4f ms\n", result[:name], result[:time])
end

puts "\n✓ Sorting demo complete"
