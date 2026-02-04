#!/usr/bin/env ruby
# frozen_string_literal: true

require 'json'
require 'thread'
require 'fileutils'
require 'logger'
require 'securerandom'

# Production-Grade Async Task Queue System
# Features: Multi-threaded workers, retries, persistence, priority queues

module AsyncTaskQueue
  # Job representation
  class Job
    attr_reader :id, :queue, :payload, :priority, :max_retries, :created_at
    attr_accessor :attempts, :status, :error, :result, :started_at, :completed_at

    def initialize(queue:, payload:, priority: 5, max_retries: 3)
      @id = SecureRandom.uuid
      @queue = queue
      @payload = payload
      @priority = priority
      @max_retries = max_retries
      @attempts = 0
      @status = :pending
      @error = nil
      @result = nil
      @created_at = Time.now
      @started_at = nil
      @completed_at = nil
    end

    def to_h
      {
        id: @id,
        queue: @queue,
        payload: @payload,
        priority: @priority,
        max_retries: @max_retries,
        attempts: @attempts,
        status: @status,
        error: @error,
        result: @result,
        created_at: @created_at.to_i,
        started_at: @started_at&.to_i,
        completed_at: @completed_at&.to_i
      }
    end

    def self.from_hash(hash)
      job = new(
        queue: hash[:queue],
        payload: hash[:payload],
        priority: hash[:priority],
        max_retries: hash[:max_retries]
      )
      job.instance_variable_set(:@id, hash[:id])
      job.attempts = hash[:attempts]
      job.status = hash[:status].to_sym
      job.error = hash[:error]
      job.result = hash[:result]
      job.instance_variable_set(:@created_at, Time.at(hash[:created_at]))
      job.started_at = hash[:started_at] ? Time.at(hash[:started_at]) : nil
      job.completed_at = hash[:completed_at] ? Time.at(hash[:completed_at]) : nil
      job
    end

    def retryable?
      @attempts < @max_retries
    end

    def duration
      return nil unless @started_at && @completed_at
      @completed_at - @started_at
    end
  end

  # Storage backend for job persistence
  class FileStorage
    def initialize(storage_dir)
      @storage_dir = storage_dir
      @mutex = Mutex.new
      FileUtils.mkdir_p(@storage_dir)
    end

    def save_job(job)
      @mutex.synchronize do
        file_path = File.join(@storage_dir, "#{job.id}.json")
        File.write(file_path, JSON.pretty_generate(job.to_h))
      end
    end

    def load_job(job_id)
      file_path = File.join(@storage_dir, "#{job_id}.json")
      return nil unless File.exist?(file_path)

      data = JSON.parse(File.read(file_path), symbolize_names: true)
      Job.from_hash(data)
    end

    def delete_job(job_id)
      @mutex.synchronize do
        file_path = File.join(@storage_dir, "#{job_id}.json")
        File.delete(file_path) if File.exist?(file_path)
      end
    end

    def load_all_jobs
      Dir.glob(File.join(@storage_dir, "*.json")).map do |file|
        data = JSON.parse(File.read(file), symbolize_names: true)
        Job.from_hash(data)
      end
    end

    def clear
      @mutex.synchronize do
        Dir.glob(File.join(@storage_dir, "*.json")).each { |f| File.delete(f) }
      end
    end
  end

  # Worker that processes jobs
  class Worker
    attr_reader :id, :queue_name, :status, :current_job

    def initialize(id, queue_manager, queue_name, logger)
      @id = id
      @queue_manager = queue_manager
      @queue_name = queue_name
      @logger = logger
      @status = :idle
      @current_job = nil
      @thread = nil
      @running = false
    end

    def start
      @running = true
      @thread = Thread.new { work_loop }
      @logger.info "Worker #{@id} started for queue '#{@queue_name}'"
    end

    def stop
      @running = false
      @thread&.join
      @logger.info "Worker #{@id} stopped"
    end

    def busy?
      @status == :busy
    end

    private

    def work_loop
      while @running
        begin
          job = @queue_manager.dequeue(@queue_name)
          
          if job
            process_job(job)
          else
            sleep 0.5
          end
        rescue StandardError => e
          @logger.error "Worker #{@id} error: #{e.message}"
          sleep 1
        end
      end
    end

    def process_job(job)
      @status = :busy
      @current_job = job
      job.status = :processing
      job.attempts += 1
      job.started_at = Time.now

      @queue_manager.save_job(job)
      @logger.info "Worker #{@id} processing job #{job.id} (attempt #{job.attempts}/#{job.max_retries})"

      begin
        # Execute the job
        result = execute_job(job)
        
        job.result = result
        job.status = :completed
        job.completed_at = Time.now
        
        @queue_manager.save_job(job)
        @logger.info "Worker #{@id} completed job #{job.id} in #{job.duration.round(3)}s"
        
      rescue StandardError => e
        job.error = e.message
        
        if job.retryable?
          job.status = :failed
          @logger.warn "Worker #{@id} job #{job.id} failed: #{e.message} (will retry)"
          @queue_manager.enqueue(job)
        else
          job.status = :dead
          job.completed_at = Time.now
          @logger.error "Worker #{@id} job #{job.id} dead after #{job.attempts} attempts: #{e.message}"
        end
        
        @queue_manager.save_job(job)
      end

      @current_job = nil
      @status = :idle
    end

    def execute_job(job)
      # Simulate job execution based on payload
      case job.payload[:type]
      when 'email'
        send_email(job.payload)
      when 'process_data'
        process_data(job.payload)
      when 'generate_report'
        generate_report(job.payload)
      when 'backup'
        perform_backup(job.payload)
      else
        raise "Unknown job type: #{job.payload[:type]}"
      end
    end

    def send_email(payload)
      sleep(rand(0.5..1.5)) # Simulate network delay
      raise "Email server error" if rand < 0.1 # 10% failure rate
      { sent: true, to: payload[:to], subject: payload[:subject] }
    end

    def process_data(payload)
      items = payload[:items] || 100
      sleep(items * 0.01) # Simulate processing time
      raise "Processing error" if rand < 0.05 # 5% failure rate
      { processed: items, status: 'success' }
    end

    def generate_report(payload)
      sleep(rand(1.0..2.0)) # Simulate report generation
      raise "Report generation failed" if rand < 0.08 # 8% failure rate
      { report_id: SecureRandom.hex(8), pages: payload[:pages] || 10 }
    end

    def perform_backup(payload)
      size_mb = payload[:size_mb] || 100
      sleep(size_mb * 0.01) # Simulate backup time
      raise "Backup failed" if rand < 0.05 # 5% failure rate
      { backed_up: size_mb, location: '/backups/' }
    end
  end

  # Queue Manager - orchestrates workers and queues
  class QueueManager
    attr_reader :stats

    def initialize(storage_dir: '/tmp/async_queue', num_workers: 4)
      @storage = FileStorage.new(storage_dir)
      @queues = Hash.new { |h, k| h[k] = [] }
      @queue_mutex = Mutex.new
      @workers = []
      @num_workers = num_workers
      @logger = create_logger
      @stats = {
        enqueued: 0,
        completed: 0,
        failed: 0,
        dead: 0
      }
      
      load_persisted_jobs
    end

    def start
      @num_workers.times do |i|
        worker = Worker.new(i, self, 'default', @logger)
        @workers << worker
        worker.start
      end
      @logger.info "Queue manager started with #{@num_workers} workers"
    end

    def stop
      @logger.info "Stopping queue manager..."
      @workers.each(&:stop)
      @logger.info "All workers stopped"
    end

    def enqueue(queue: nil, payload: nil, priority: 5, max_retries: 3)
      job = if queue.is_a?(Job)
        queue
      else
        Job.new(queue: queue, payload: payload, priority: priority, max_retries: max_retries)
      end

      @queue_mutex.synchronize do
        queue_list = @queues[job.queue]
        queue_list << job
        queue_list.sort_by! { |j| [-j.priority, j.created_at] }
        @stats[:enqueued] += 1
      end

      save_job(job)
      @logger.info "Enqueued job #{job.id} to queue '#{job.queue}' (priority: #{job.priority})"
      job
    end

    def dequeue(queue_name)
      @queue_mutex.synchronize do
        @queues[queue_name].shift
      end
    end

    def save_job(job)
      @storage.save_job(job)
      
      # Update stats
      case job.status
      when :completed
        @stats[:completed] += 1
      when :failed
        @stats[:failed] += 1
      when :dead
        @stats[:dead] += 1
      end
    end

    def get_job(job_id)
      @storage.load_job(job_id)
    end

    def queue_size(queue_name = 'default')
      @queue_mutex.synchronize do
        @queues[queue_name].length
      end
    end

    def worker_status
      @workers.map do |worker|
        {
          id: worker.id,
          status: worker.status,
          queue: worker.queue_name,
          current_job: worker.current_job&.id
        }
      end
    end

    def clear_completed(older_than: 3600)
      cutoff = Time.now - older_than
      jobs = @storage.load_all_jobs
      
      jobs.each do |job|
        if job.status == :completed && job.completed_at && job.completed_at < cutoff
          @storage.delete_job(job.id)
        end
      end
    end

    private

    def load_persisted_jobs
      jobs = @storage.load_all_jobs
      pending_jobs = jobs.select { |j| j.status == :pending || j.status == :failed }
      
      pending_jobs.each do |job|
        @queue_mutex.synchronize do
          @queues[job.queue] << job
        end
      end
      
      @logger.info "Loaded #{pending_jobs.length} pending jobs from storage"
    end

    def create_logger
      logger = Logger.new(STDOUT)
      logger.level = Logger::INFO
      logger.formatter = proc do |severity, datetime, progname, msg|
        "[#{datetime.strftime('%H:%M:%S')}] [QueueManager] #{severity}: #{msg}\n"
      end
      logger
    end
  end

  # Monitoring and metrics
  class Monitor
    def initialize(queue_manager)
      @queue_manager = queue_manager
      @start_time = Time.now
    end

    def report
      puts "\n" + "=" * 60
      puts "QUEUE MANAGER METRICS"
      puts "=" * 60
      puts
      puts "Runtime: #{runtime}"
      puts
      
      puts "Job Statistics:"
      stats = @queue_manager.stats
      total = stats.values.sum
      puts "  Total Jobs: #{total}"
      puts "  Enqueued: #{stats[:enqueued]}"
      puts "  Completed: #{stats[:completed]} (#{percentage(stats[:completed], total)}%)"
      puts "  Failed: #{stats[:failed]} (#{percentage(stats[:failed], total)}%)"
      puts "  Dead: #{stats[:dead]} (#{percentage(stats[:dead], total)}%)"
      puts
      
      puts "Workers:"
      @queue_manager.worker_status.each do |worker|
        status_str = worker[:status].to_s.upcase
        job_info = worker[:current_job] ? " (Job: #{worker[:current_job][0..7]}...)" : ""
        puts "  Worker-#{worker[:id]}: #{status_str}#{job_info}"
      end
      puts
      
      puts "Queue Sizes:"
      puts "  default: #{@queue_manager.queue_size('default')} jobs"
      puts "=" * 60
    end

    private

    def runtime
      elapsed = Time.now - @start_time
      "#{elapsed.round(1)}s"
    end

    def percentage(value, total)
      return 0 if total.zero?
      ((value.to_f / total) * 100).round(1)
    end
  end
end

# Demo: Production job queue in action
def demo
  puts "=" * 60
  puts "ASYNC TASK QUEUE DEMO"
  puts "=" * 60
  puts

  # Clean up previous demo data
  storage_dir = '/tmp/async_queue_demo'
  FileUtils.rm_rf(storage_dir) if Dir.exist?(storage_dir)

  # Create queue manager with 4 workers
  queue_manager = AsyncTaskQueue::QueueManager.new(
    storage_dir: storage_dir,
    num_workers: 4
  )

  monitor = AsyncTaskQueue::Monitor.new(queue_manager)

  begin
    queue_manager.start
    puts "Queue manager started with workers"
    puts

    # Enqueue various jobs
    puts "Enqueueing jobs..."
    
    # High priority email jobs
    5.times do |i|
      queue_manager.enqueue(
        queue: 'default',
        payload: { type: 'email', to: "user#{i}@example.com", subject: 'Welcome!' },
        priority: 8,
        max_retries: 3
      )
    end

    # Medium priority data processing
    10.times do |i|
      queue_manager.enqueue(
        queue: 'default',
        payload: { type: 'process_data', items: 50 + rand(100) },
        priority: 5,
        max_retries: 2
      )
    end

    # Low priority report generation
    3.times do |i|
      queue_manager.enqueue(
        queue: 'default',
        payload: { type: 'generate_report', pages: 10 + rand(20) },
        priority: 3,
        max_retries: 2
      )
    end

    # Backup jobs
    2.times do |i|
      queue_manager.enqueue(
        queue: 'default',
        payload: { type: 'backup', size_mb: 100 + rand(200) },
        priority: 7,
        max_retries: 3
      )
    end

    puts "Enqueued 20 jobs with varying priorities"
    puts

    # Monitor progress
    puts "Processing jobs (this will take about 15-20 seconds)..."
    puts

    # Show progress every 3 seconds
    6.times do |i|
      sleep 3
      puts "\n--- Progress Report (#{(i + 1) * 3}s) ---"
      monitor.report
    end

    # Wait for remaining jobs
    sleep 2

    puts "\n\nFinal Report:"
    monitor.report

    # Show some job details
    puts "\nSample Completed Jobs:"
    jobs = Dir.glob(File.join(storage_dir, "*.json")).first(5).map do |file|
      JSON.parse(File.read(file), symbolize_names: true)
    end

    jobs.each do |job|
      puts "\nJob ID: #{job[:id][0..7]}..."
      puts "  Type: #{job[:payload][:type]}"
      puts "  Status: #{job[:status]}"
      puts "  Attempts: #{job[:attempts]}/#{job[:max_retries]}"
      if job[:result]
        puts "  Result: #{job[:result].inspect}"
      end
      if job[:error]
        puts "  Error: #{job[:error]}"
      end
    end

  ensure
    puts "\n\nShutting down..."
    queue_manager.stop
    puts "Demo completed!"
  end
end

# Run demo if executed directly
if __FILE__ == $PROGRAM_NAME
  demo
end
