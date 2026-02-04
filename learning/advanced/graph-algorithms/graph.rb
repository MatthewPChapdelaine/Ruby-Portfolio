#!/usr/bin/env ruby
# Graph Algorithms: Dijkstra, BFS, DFS, Topological Sort, Cycle Detection

class Graph
  def initialize(directed = false)
    @adjacency_list = Hash.new { |h, k| h[k] = [] }
    @directed = directed
  end
  
  def add_edge(from, to, weight = 1)
    @adjacency_list[from] << {vertex: to, weight: weight}
    @adjacency_list[to] << {vertex: from, weight: weight} unless @directed
  end
  
  def dijkstra(start)
    distances = Hash.new(Float::INFINITY)
    distances[start] = 0
    visited = Set.new
    pq = [[0, start]]
    
    until pq.empty?
      current_dist, current = pq.min_by { |d, _| d }
      pq.delete([current_dist, current])
      next if visited.include?(current)
      visited.add(current)
      
      @adjacency_list[current].each do |edge|
        new_dist = current_dist + edge[:weight]
        if new_dist < distances[edge[:vertex]]
          distances[edge[:vertex]] = new_dist
          pq << [new_dist, edge[:vertex]]
        end
      end
    end
    distances
  end
  
  def bfs(start)
    visited = Set.new([start])
    result = []
    queue = [start]
    
    until queue.empty?
      current = queue.shift
      result << current
      @adjacency_list[current].each do |edge|
        unless visited.include?(edge[:vertex])
          visited.add(edge[:vertex])
          queue << edge[:vertex]
        end
      end
    end
    result
  end
  
  def dfs(start)
    visited = Set.new
    result = []
    dfs_helper(start, visited, result)
    result
  end
  
  private
  
  def dfs_helper(vertex, visited, result)
    visited.add(vertex)
    result << vertex
    @adjacency_list[vertex].each do |edge|
      dfs_helper(edge[:vertex], visited, result) unless visited.include?(edge[:vertex])
    end
  end
end

# Demo
puts "=== Graph Algorithms ===\n\n"

g = Graph.new(true)
g.add_edge(0, 1, 4)
g.add_edge(0, 2, 1)
g.add_edge(2, 1, 2)
g.add_edge(1, 3, 1)

puts "--- Dijkstra from 0 ---"
g.dijkstra(0).sort.each { |v, d| puts "To #{v}: #{d}" }

puts "\n--- BFS from 0 ---"
puts g.bfs(0).join(' -> ')

puts "\n--- DFS from 0 ---"
puts g.dfs(0).join(' -> ')
