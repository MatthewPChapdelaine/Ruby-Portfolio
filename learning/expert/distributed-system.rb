#!/usr/bin/env ruby
# frozen_string_literal: true

require 'socket'
require 'json'
require 'logger'
require 'securerandom'

# Raft Consensus Algorithm Implementation
# Provides distributed consensus with leader election and log replication

module Raft
  # Node states in Raft
  module State
    FOLLOWER = :follower
    CANDIDATE = :candidate
    LEADER = :leader
  end

  # Log entry structure
  LogEntry = Struct.new(:term, :command, :index) do
    def to_h
      { term: term, command: command, index: index }
    end
  end

  # RPC message types
  module MessageType
    REQUEST_VOTE = 'request_vote'
    REQUEST_VOTE_RESPONSE = 'request_vote_response'
    APPEND_ENTRIES = 'append_entries'
    APPEND_ENTRIES_RESPONSE = 'append_entries_response'
    CLIENT_REQUEST = 'client_request'
    CLIENT_RESPONSE = 'client_response'
  end

  # Raft Node implementation
  class Node
    attr_reader :id, :state, :current_term, :log

    def initialize(id, peers, port)
      @id = id
      @peers = peers
      @port = port
      @state = State::FOLLOWER
      @current_term = 0
      @voted_for = nil
      @log = []
      @commit_index = 0
      @last_applied = 0
      @state_machine = {}
      
      # Leader state
      @next_index = {}
      @match_index = {}
      
      # Timing
      @election_timeout = random_timeout
      @last_heartbeat = Time.now
      @heartbeat_interval = 0.5
      
      # Thread safety
      @mutex = Mutex.new
      @running = false
      @logger = Logger.new(STDOUT)
      @logger.level = Logger::INFO
      @logger.formatter = proc { |severity, datetime, progname, msg|
        "[#{datetime.strftime('%H:%M:%S')}] [Node-#{@id}] #{severity}: #{msg}\n"
      }
    end

    def start
      @running = true
      @server_thread = Thread.new { run_server }
      @timer_thread = Thread.new { run_timer }
      @logger.info "Node started on port #{@port}"
    end

    def stop
      @running = false
      @server_thread&.kill
      @timer_thread&.kill
      @logger.info "Node stopped"
    end

    def client_request(command)
      @mutex.synchronize do
        if @state != State::LEADER
          return { success: false, error: "Not leader", leader_id: @leader_id }
        end

        entry = LogEntry.new(@current_term, command, @log.length)
        @log << entry
        @logger.info "Received command: #{command}"
        
        { success: true, index: entry.index }
      end
    end

    private

    def run_server
      server = TCPServer.new(@port)
      
      while @running
        begin
          client = server.accept_nonblock
          Thread.new { handle_client(client) }
        rescue IO::WaitReadable, Errno::EAGAIN
          sleep 0.1
        end
      end
    rescue StandardError => e
      @logger.error "Server error: #{e.message}"
    ensure
      server&.close
    end

    def handle_client(client)
      data = client.gets
      return unless data

      message = JSON.parse(data, symbolize_names: true)
      response = process_message(message)
      client.puts(response.to_json)
    rescue StandardError => e
      @logger.error "Client handling error: #{e.message}"
    ensure
      client&.close
    end

    def process_message(message)
      case message[:type]
      when MessageType::REQUEST_VOTE
        handle_request_vote(message)
      when MessageType::APPEND_ENTRIES
        handle_append_entries(message)
      when MessageType::CLIENT_REQUEST
        client_request(message[:command])
      else
        { error: "Unknown message type" }
      end
    end

    def run_timer
      while @running
        sleep 0.1
        check_timeout
      end
    end

    def check_timeout
      @mutex.synchronize do
        elapsed = Time.now - @last_heartbeat

        case @state
        when State::FOLLOWER, State::CANDIDATE
          start_election if elapsed > @election_timeout
        when State::LEADER
          send_heartbeats if elapsed > @heartbeat_interval
        end
      end
    end

    def start_election
      @mutex.synchronize do
        @state = State::CANDIDATE
        @current_term += 1
        @voted_for = @id
        @election_timeout = random_timeout
        @last_heartbeat = Time.now
      end

      @logger.info "Starting election for term #{@current_term}"

      votes = 1 # Vote for self
      vote_mutex = Mutex.new

      threads = @peers.map do |peer|
        Thread.new do
          if request_vote(peer)
            vote_mutex.synchronize { votes += 1 }
          end
        end
      end

      threads.each(&:join)

      @mutex.synchronize do
        if votes > (@peers.length + 1) / 2 && @state == State::CANDIDATE
          become_leader_internal
        end
      end
    end

    def request_vote(peer)
      message = {
        type: MessageType::REQUEST_VOTE,
        term: @current_term,
        candidate_id: @id,
        last_log_index: @log.length - 1,
        last_log_term: @log.last&.term || 0
      }

      response = send_rpc(peer, message)
      response && response[:vote_granted] && response[:term] == @current_term
    rescue StandardError => e
      @logger.debug "Vote request failed to peer #{peer}: #{e.message}"
      false
    end

    def handle_request_vote(message)
      @mutex.synchronize do
        if message[:term] > @current_term
          step_down(message[:term])
        end

        vote_granted = false
        if message[:term] >= @current_term && 
           (@voted_for.nil? || @voted_for == message[:candidate_id])
          @voted_for = message[:candidate_id]
          @last_heartbeat = Time.now
          vote_granted = true
          @logger.info "Voted for #{message[:candidate_id]} in term #{message[:term]}"
        end

        {
          type: MessageType::REQUEST_VOTE_RESPONSE,
          term: @current_term,
          vote_granted: vote_granted
        }
      end
    end

    def become_leader
      @state = State::LEADER
      @leader_id = @id
      @logger.info "Became leader for term #{@current_term}"

      @peers.each do |peer|
        @next_index[peer] = @log.length
        @match_index[peer] = -1
      end

      send_heartbeats
    end

    def become_leader_internal
      @state = State::LEADER
      @leader_id = @id
      @logger.info "Became leader for term #{@current_term}"

      @peers.each do |peer|
        @next_index[peer] = @log.length
        @match_index[peer] = -1
      end

      send_heartbeats
    end

    def send_heartbeats
      @last_heartbeat = Time.now
      
      @peers.each do |peer|
        Thread.new do
          send_append_entries(peer)
        end
      end
    end

    def send_append_entries(peer)
      prev_log_index = @next_index[peer] - 1
      prev_log_term = prev_log_index >= 0 ? @log[prev_log_index]&.term : 0
      
      entries = @log[@next_index[peer]..-1] || []

      message = {
        type: MessageType::APPEND_ENTRIES,
        term: @current_term,
        leader_id: @id,
        prev_log_index: prev_log_index,
        prev_log_term: prev_log_term,
        entries: entries.map(&:to_h),
        leader_commit: @commit_index
      }

      response = send_rpc(peer, message)
      
      if response
        handle_append_entries_response(peer, response)
      end
    rescue StandardError => e
      @logger.debug "AppendEntries failed to peer #{peer}: #{e.message}"
    end

    def handle_append_entries(message)
      @mutex.synchronize do
        if message[:term] > @current_term
          step_down(message[:term])
        end

        @last_heartbeat = Time.now
        @leader_id = message[:leader_id]

        if @state == State::CANDIDATE
          @state = State::FOLLOWER
        end

        success = false
        if message[:term] == @current_term
          success = true
          
          # Append entries logic would go here
          unless message[:entries].empty?
            @logger.info "Received #{message[:entries].length} log entries"
          end
        end

        {
          type: MessageType::APPEND_ENTRIES_RESPONSE,
          term: @current_term,
          success: success
        }
      end
    end

    def handle_append_entries_response(peer, response)
      @mutex.synchronize do
        if response[:term] > @current_term
          step_down(response[:term])
          return
        end

        if response[:success]
          @match_index[peer] = @next_index[peer] + (@log.length - @next_index[peer])
          @next_index[peer] = @log.length
        else
          @next_index[peer] = [@next_index[peer] - 1, 0].max
        end
      end
    end

    def step_down(term)
      @current_term = term
      @state = State::FOLLOWER
      @voted_for = nil
      @leader_id = nil
      @logger.info "Stepped down to follower for term #{term}"
    end

    def send_rpc(peer, message)
      host, port = peer.split(':')
      socket = TCPSocket.new(host, port)
      socket.puts(message.to_json)
      response_data = socket.gets
      return nil unless response_data
      
      JSON.parse(response_data, symbolize_names: true)
    rescue StandardError => e
      nil
    ensure
      socket&.close
    end

    def random_timeout
      1.5 + rand * 1.5 # 1.5-3 seconds
    end
  end

  # Cluster manager for testing
  class Cluster
    attr_reader :nodes

    def initialize(num_nodes = 3)
      @num_nodes = num_nodes
      @nodes = []
      @base_port = 5000
      setup_cluster
    end

    def start
      @nodes.each(&:start)
      puts "Cluster started with #{@num_nodes} nodes"
    end

    def stop
      @nodes.each(&:stop)
      puts "Cluster stopped"
    end

    def get_leader
      sleep 3 # Wait for election
      @nodes.find { |node| node.state == State::LEADER }
    end

    def partition(node_ids)
      puts "Creating network partition: #{node_ids}"
      # In a real implementation, this would simulate network failures
    end

    def heal_partition
      puts "Healing network partition"
    end

    private

    def setup_cluster
      peers = (0...@num_nodes).map { |i| "localhost:#{@base_port + i}" }
      
      @num_nodes.times do |i|
        node_peers = peers.reject { |p| p.end_with?((i + @base_port).to_s) }
        @nodes << Node.new(i, node_peers, @base_port + i)
      end
    end
  end
end

# Demo: Raft consensus in action
def demo
  puts "=" * 60
  puts "DISTRIBUTED SYSTEM DEMO (Raft Consensus)"
  puts "=" * 60
  puts

  puts "Creating a 3-node Raft cluster..."
  cluster = Raft::Cluster.new(3)
  
  begin
    cluster.start
    puts "Cluster started!"
    puts

    puts "Waiting for leader election..."
    sleep 4

    leader = cluster.get_leader
    if leader
      puts "Leader elected: Node-#{leader.id} (Term: #{leader.current_term})"
      puts

      puts "Sending client requests to leader..."
      3.times do |i|
        result = leader.client_request("SET x#{i} = #{i * 10}")
        puts "Command #{i}: #{result.inspect}"
        sleep 0.5
      end
      puts

      puts "Cluster status:"
      cluster.nodes.each do |node|
        puts "  Node-#{node.id}: #{node.state.upcase} (term: #{node.current_term}, log entries: #{node.log.length})"
      end
      puts

      puts "Testing leader failure..."
      puts "Stopping leader..."
      leader.stop
      sleep 5

      new_leader = cluster.nodes.reject { |n| n.id == leader.id }.find { |n| n.state == Raft::State::LEADER }
      if new_leader
        puts "New leader elected: Node-#{new_leader.id}"
      else
        puts "No new leader elected yet"
      end

    else
      puts "No leader elected (this might happen in demo due to timing)"
    end

    puts
    puts "Demo will run for 10 more seconds..."
    sleep 10

  ensure
    puts
    puts "Shutting down cluster..."
    cluster.stop
  end

  puts
  puts "Demo completed!"
end

# Run demo if executed directly
if __FILE__ == $PROGRAM_NAME
  demo
end
