#!/usr/bin/env ruby
# File Processor - Process CSV/text files, calculate statistics, generate reports
#
# Run: ruby file-processor.rb

require 'csv'

class FileProcessor
  # Read CSV file
  def read_csv(filename)
    raise "File not found: #{filename}" unless File.exist?(filename)
    
    data = []
    CSV.foreach(filename, headers: true, header_converters: :symbol) do |row|
      data << row.to_h
    end
    data
  end
  
  # Write CSV file
  def write_csv(filename, data, headers)
    CSV.open(filename, 'w') do |csv|
      csv << headers
      data.each do |row|
        csv << headers.map { |header| row[header] }
      end
    end
  end
  
  # Calculate statistics
  def calculate_stats(data, field)
    values = data.map { |row| row[field].to_f }.reject(&:zero?)
    
    return nil if values.empty?
    
    values.sort!
    count = values.length
    sum = values.sum
    mean = sum / count
    
    # Calculate median
    median = if count.even?
               (values[count / 2 - 1] + values[count / 2]) / 2.0
             else
               values[count / 2]
             end
    
    # Calculate standard deviation
    variance = values.map { |v| (v - mean)**2 }.sum / count
    std_dev = Math.sqrt(variance)
    
    {
      count: count,
      sum: sum,
      mean: mean,
      median: median,
      min: values.min,
      max: values.max,
      std_dev: std_dev
    }
  end
  
  # Generate formatted report
  def generate_report(stats, title)
    report = "\n" + ('=' * 50) + "\n"
    report += title.center(50) + "\n"
    report += ('=' * 50) + "\n\n"
    
    if stats.nil?
      report += "No data available\n"
      return report
    end
    
    report += sprintf("  Count:              %d\n", stats[:count])
    report += sprintf("  Sum:                %.2f\n", stats[:sum])
    report += sprintf("  Mean:               %.2f\n", stats[:mean])
    report += sprintf("  Median:             %.2f\n", stats[:median])
    report += sprintf("  Min:                %.2f\n", stats[:min])
    report += sprintf("  Max:                %.2f\n", stats[:max])
    report += sprintf("  Standard Deviation: %.2f\n", stats[:std_dev])
    report += "\n" + ('=' * 50) + "\n"
    
    report
  end
  
  # Filter data by condition
  def filter(data, field, operator, value)
    data.select do |row|
      field_value = row[field].to_f
      
      case operator
      when '>' then field_value > value
      when '<' then field_value < value
      when '>=' then field_value >= value
      when '<=' then field_value <= value
      when '==' then field_value == value
      when '!=' then field_value != value
      else true
      end
    end
  end
  
  # Group by field
  def group_by(data, field)
    data.group_by { |row| row[field] || 'unknown' }
  end
end

puts "=== File Processor Demo ===\n\n"

processor = FileProcessor.new

# Create sample CSV data
sales_data = [
  { date: '2024-01-01', product: 'Widget', quantity: 5, price: 19.99 },
  { date: '2024-01-02', product: 'Gadget', quantity: 3, price: 29.99 },
  { date: '2024-01-03', product: 'Widget', quantity: 8, price: 19.99 },
  { date: '2024-01-04', product: 'Doohickey', quantity: 2, price: 49.99 },
  { date: '2024-01-05', product: 'Gadget', quantity: 6, price: 29.99 },
  { date: '2024-01-06', product: 'Widget', quantity: 4, price: 19.99 }
]

# Calculate totals
sales_data.each do |sale|
  sale[:total] = sale[:quantity] * sale[:price]
end

# Write CSV
csv_file = '/tmp/sales.csv'
processor.write_csv(csv_file, sales_data, [:date, :product, :quantity, :price, :total])
puts "✓ Created CSV file: #{csv_file}"

# Read CSV
data = processor.read_csv(csv_file)
puts "✓ Read #{data.length} records"

# Calculate statistics
quantity_stats = processor.calculate_stats(data, :quantity)
puts processor.generate_report(quantity_stats, 'Quantity Statistics')

total_stats = processor.calculate_stats(data, :total)
puts processor.generate_report(total_stats, 'Sales Total Statistics')

# Filter data
puts "Filtering sales over $100:"
high_sales = processor.filter(data, :total, '>', 100)
high_sales.each do |sale|
  puts "  - #{sale[:date]}: #{sale[:product]} = $#{sale[:total]}"
end

# Group by product
puts "\nGrouping by product:"
grouped = processor.group_by(data, :product)
grouped.each do |product, sales|
  total_qty = sales.sum { |s| s[:quantity].to_i }
  total_sales = sales.sum { |s| s[:total].to_f }
  puts "  - #{product}: #{total_qty} units, $#{'%.2f' % total_sales} total"
end

# Generate summary report
report_file = '/tmp/sales_report.txt'
report = "SALES SUMMARY REPORT\n"
report += "Generated: #{Time.now.strftime('%Y-%m-%d %H:%M:%S')}\n"
report += processor.generate_report(quantity_stats, 'Quantity Statistics')
report += processor.generate_report(total_stats, 'Sales Total Statistics')
File.write(report_file, report)
puts "\n✓ Generated report: #{report_file}"

# Clean up
File.delete(csv_file)
File.delete(report_file)

puts "\n✓ Processing demo complete"
