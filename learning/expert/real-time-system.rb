#!/usr/bin/env ruby
# frozen_string_literal: true

require 'thread'
require 'monitor'

# Real-Time Stream Processing System
# Features: Event streams, windowing, aggregations, backpressure handling

module StreamProcessing
  # Event representation
  class Event
    attr_reader :id, :timestamp, :data, :type

    def initialize(data, type: :data, timestamp: Time.now)
      @id = "#{timestamp.to_f}_#{rand(10000)}"
      @timestamp = timestamp
      @data = data
      @type = type
    end

    def to_s
      "<Event @#{@timestamp.strftime('%H:%M:%S.%L')} type=#{@type} data=#{@data.inspect}>"
    end
  end

  # Event source - generates or receives events
  class EventSource
    attr_reader :name

    def initialize(name)
      @name = name
      @subscribers = []
      @mutex = Mutex.new
      @running = false
    end

    def subscribe(processor)
      @mutex.synchronize do
        @subscribers << processor
      end
    end

    def emit(event)
      @mutex.synchronize do
        @subscribers.each do |subscriber|
          subscriber.process(event)
        end
      end
    end

    def emit_data(data, type: :data, timestamp: Time.now)
      emit(Event.new(data, type: type, timestamp: timestamp))
    end
  end

  # Stream processor base class
  class Processor
    attr_reader :name, :processed_count

    def initialize(name)
      @name = name
      @processed_count = 0
      @subscribers = []
      @mutex = Mutex.new
      @buffer = []
      @buffer_size = 1000
      @backpressure = false
    end

    def subscribe(processor)
      @mutex.synchronize do
        @subscribers << processor
      end
    end

    def process(event)
      @mutex.synchronize do
        if @buffer.length >= @buffer_size
          handle_backpressure(event)
        else
          @buffer << event
          @processed_count += 1
        end
      end
      
      process_buffer
    end

    def emit(event)
      @mutex.synchronize do
        @subscribers.each do |subscriber|
          subscriber.process(event)
        end
      end
    end

    protected

    def process_buffer
      # Override in subclasses
    end

    def handle_backpressure(event)
      @backpressure = true
      # Drop oldest event (simple strategy)
      @buffer.shift
      @buffer << event
    end
  end

  # Map processor - transforms events
  class MapProcessor < Processor
    def initialize(name, &transform)
      super(name)
      @transform = transform
    end

    protected

    def process_buffer
      events_to_process = nil
      @mutex.synchronize do
        events_to_process = @buffer.dup
        @buffer.clear
      end

      events_to_process.each do |event|
        transformed_data = @transform.call(event.data)
        emit(Event.new(transformed_data, type: event.type, timestamp: event.timestamp))
      end
    end
  end

  # Filter processor - filters events
  class FilterProcessor < Processor
    def initialize(name, &predicate)
      super(name)
      @predicate = predicate
    end

    protected

    def process_buffer
      events_to_process = nil
      @mutex.synchronize do
        events_to_process = @buffer.dup
        @buffer.clear
      end

      events_to_process.each do |event|
        emit(event) if @predicate.call(event.data)
      end
    end
  end

  # Aggregate processor - aggregates events
  class AggregateProcessor < Processor
    def initialize(name, initial_value, &aggregator)
      super(name)
      @aggregator = aggregator
      @accumulator = initial_value
    end

    protected

    def process_buffer
      events_to_process = nil
      @mutex.synchronize do
        events_to_process = @buffer.dup
        @buffer.clear
      end

      events_to_process.each do |event|
        @accumulator = @aggregator.call(@accumulator, event.data)
      end

      emit(Event.new(@accumulator, type: :aggregate))
    end

    public

    def result
      @mutex.synchronize { @accumulator }
    end
  end

  # Window types
  module WindowType
    TUMBLING = :tumbling
    SLIDING = :sliding
    SESSION = :session
  end

  # Windowed processor - processes events in time windows
  class WindowProcessor < Processor
    attr_reader :window_results

    def initialize(name, window_size: 5, window_type: WindowType::TUMBLING, &aggregator)
      super(name)
      @window_size = window_size
      @window_type = window_type
      @aggregator = aggregator
      @windows = []
      @window_results = []
      @last_window_time = Time.now
      start_window_timer
    end

    def process(event)
      @mutex.synchronize do
        @buffer << event
        @processed_count += 1
      end
    end

    protected

    def start_window_timer
      @timer_thread = Thread.new do
        loop do
          sleep @window_size
          close_window
        end
      end
    end

    def close_window
      events_in_window = nil
      window_start = nil
      window_end = nil

      @mutex.synchronize do
        return if @buffer.empty?

        window_end = Time.now
        window_start = window_end - @window_size
        
        events_in_window = @buffer.select do |event|
          event.timestamp >= window_start && event.timestamp < window_end
        end

        # Clear processed events for tumbling window
        if @window_type == WindowType::TUMBLING
          @buffer.clear
        end
      end

      return if events_in_window.empty?

      # Aggregate window
      if @aggregator
        result = @aggregator.call(events_in_window)
        window_data = {
          start: window_start,
          end: window_end,
          count: events_in_window.length,
          result: result
        }
        
        @mutex.synchronize do
          @window_results << window_data
          @window_results.shift if @window_results.length > 10 # Keep last 10 windows
        end

        emit(Event.new(window_data, type: :window_result, timestamp: window_end))
      end
    end
  end

  # Sink - final consumer of events
  class Sink < Processor
    attr_reader :events

    def initialize(name, max_events: 1000)
      super(name)
      @events = []
      @max_events = max_events
    end

    def process(event)
      @mutex.synchronize do
        @events << event
        @events.shift if @events.length > @max_events
        @processed_count += 1
      end
    end

    def summary
      @mutex.synchronize do
        {
          name: @name,
          total_events: @processed_count,
          stored_events: @events.length,
          backpressure: @backpressure
        }
      end
    end
  end

  # Stream builder for fluent API
  class Stream
    def initialize(source)
      @source = source
      @last_processor = source
    end

    def map(name = "map", &block)
      processor = MapProcessor.new(name, &block)
      @last_processor.subscribe(processor)
      @last_processor = processor
      self
    end

    def filter(name = "filter", &block)
      processor = FilterProcessor.new(name, &block)
      @last_processor.subscribe(processor)
      @last_processor = processor
      self
    end

    def aggregate(name = "aggregate", initial: 0, &block)
      processor = AggregateProcessor.new(name, initial, &block)
      @last_processor.subscribe(processor)
      @last_processor = processor
      self
    end

    def window(name = "window", size: 5, type: WindowType::TUMBLING, &block)
      processor = WindowProcessor.new(name, window_size: size, window_type: type, &block)
      @last_processor.subscribe(processor)
      @last_processor = processor
      self
    end

    def to(sink)
      @last_processor.subscribe(sink)
      sink
    end
  end

  # Pipeline orchestrator
  class Pipeline
    attr_reader :sources, :sinks

    def initialize(name)
      @name = name
      @sources = []
      @sinks = []
      @streams = []
    end

    def add_source(source)
      @sources << source
      source
    end

    def create_stream(source)
      stream = Stream.new(source)
      @streams << stream
      stream
    end

    def add_sink(sink)
      @sinks << sink
      sink
    end

    def summary
      puts "\n" + "=" * 60
      puts "PIPELINE SUMMARY: #{@name}"
      puts "=" * 60
      puts
      puts "Sources: #{@sources.length}"
      @sources.each do |source|
        puts "  - #{source.name}"
      end
      puts
      puts "Sinks: #{@sinks.length}"
      @sinks.each do |sink|
        stats = sink.summary
        puts "  - #{stats[:name]}"
        puts "    Total processed: #{stats[:total_events]}"
        puts "    Stored events: #{stats[:stored_events]}"
        puts "    Backpressure: #{stats[:backpressure] ? 'YES' : 'NO'}"
      end
      puts "=" * 60
    end
  end
end

# Demo: Real-time stream processing pipeline
def demo
  puts "=" * 60
  puts "REAL-TIME STREAM PROCESSING DEMO"
  puts "=" * 60
  puts

  # Create pipeline
  pipeline = StreamProcessing::Pipeline.new("Sensor Data Pipeline")

  # Create event source (simulating sensor data)
  sensor_source = StreamProcessing::EventSource.new("Temperature Sensors")
  pipeline.add_source(sensor_source)

  # Create sinks
  raw_sink = StreamProcessing::Sink.new("Raw Data")
  filtered_sink = StreamProcessing::Sink.new("High Temp Alerts")
  stats_sink = StreamProcessing::Sink.new("Statistics")
  window_sink = StreamProcessing::Sink.new("Window Aggregates")

  pipeline.add_sink(raw_sink)
  pipeline.add_sink(filtered_sink)
  pipeline.add_sink(stats_sink)
  pipeline.add_sink(window_sink)

  # Build processing streams
  puts "Building stream processing pipeline..."
  puts

  # Stream 1: Raw data
  stream1 = pipeline.create_stream(sensor_source)
  stream1.to(raw_sink)

  # Stream 2: Filter high temperatures
  stream2 = pipeline.create_stream(sensor_source)
  stream2
    .map("convert_to_fahrenheit") { |data| { sensor: data[:sensor], temp_f: data[:temp_c] * 9.0 / 5.0 + 32 } }
    .filter("high_temp_filter") { |data| data[:temp_f] > 90 }
    .to(filtered_sink)

  # Stream 3: Calculate running statistics
  stream3 = pipeline.create_stream(sensor_source)
  stream3
    .aggregate("stats", initial: { count: 0, sum: 0, min: Float::INFINITY, max: -Float::INFINITY }) do |acc, data|
      temp = data[:temp_c]
      {
        count: acc[:count] + 1,
        sum: acc[:sum] + temp,
        min: [acc[:min], temp].min,
        max: [acc[:max], temp].max,
        avg: (acc[:sum] + temp) / (acc[:count] + 1)
      }
    end
    .to(stats_sink)

  # Stream 4: Window aggregation (5-second tumbling window)
  stream4 = pipeline.create_stream(sensor_source)
  stream4
    .window("5s_window", size: 5, type: StreamProcessing::WindowType::TUMBLING) do |events|
      temps = events.map { |e| e.data[:temp_c] }
      {
        avg: temps.sum / temps.length.to_f,
        min: temps.min,
        max: temps.max,
        count: temps.length
      }
    end
    .to(window_sink)

  puts "Pipeline constructed!"
  puts

  # Simulate sensor data generation
  puts "Simulating sensor data stream..."
  puts "(Generating events for 18 seconds with 3 window intervals)"
  puts

  sensors = ['sensor_1', 'sensor_2', 'sensor_3', 'sensor_4']
  event_count = 0

  # Generate events over 18 seconds
  thread = Thread.new do
    60.times do |i|
      sensor = sensors.sample
      temp_c = 15 + rand(25) # Temperature between 15-40°C
      
      sensor_source.emit_data(
        { sensor: sensor, temp_c: temp_c },
        timestamp: Time.now
      )
      
      event_count += 1
      
      if (i + 1) % 10 == 0
        puts "  Generated #{i + 1} events..."
      end
      
      sleep 0.3 # 300ms between events
    end
  end

  thread.join

  # Wait for last window to close
  puts "\nWaiting for final window to close..."
  sleep 6

  puts "\n" + "=" * 60
  puts "PROCESSING RESULTS"
  puts "=" * 60
  puts

  # Show results
  puts "1. Raw Data Sink"
  puts "   Total events received: #{raw_sink.processed_count}"
  puts "   Sample events:"
  raw_sink.events.last(3).each do |event|
    puts "     #{event.data.inspect}"
  end
  puts

  puts "2. High Temperature Alerts"
  puts "   Alert count: #{filtered_sink.events.length}"
  if filtered_sink.events.any?
    puts "   Recent alerts:"
    filtered_sink.events.last(5).each do |event|
      puts "     #{event.data[:sensor]}: #{event.data[:temp_f].round(1)}°F"
    end
  end
  puts

  puts "3. Running Statistics"
  if stats_sink.events.any?
    stats = stats_sink.events.last.data
    puts "   Count: #{stats[:count]}"
    puts "   Average: #{stats[:avg].round(2)}°C"
    puts "   Min: #{stats[:min].round(2)}°C"
    puts "   Max: #{stats[:max].round(2)}°C"
  end
  puts

  puts "4. Window Aggregates (5-second tumbling windows)"
  puts "   Windows processed: #{window_sink.events.length}"
  if window_sink.events.any?
    puts "   Window results:"
    window_sink.events.each_with_index do |event, i|
      data = event.data
      puts "     Window #{i + 1}:"
      puts "       Events: #{data[:count]}"
      puts "       Avg: #{data[:result][:avg].round(2)}°C"
      puts "       Min: #{data[:result][:min].round(2)}°C"
      puts "       Max: #{data[:result][:max].round(2)}°C"
    end
  end
  puts

  # Pipeline summary
  pipeline.summary

  puts
  puts "Stream Processing Features Demonstrated:"
  puts "  ✓ Event-driven architecture"
  puts "  ✓ Stream transformations (map, filter)"
  puts "  ✓ Stateful aggregations"
  puts "  ✓ Time-based windowing"
  puts "  ✓ Backpressure handling"
  puts "  ✓ Multi-sink fanout"
  puts "  ✓ Real-time processing"
  puts
  puts "Demo completed!"
end

# Run demo if executed directly
if __FILE__ == $PROGRAM_NAME
  demo
end
