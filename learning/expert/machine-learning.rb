#!/usr/bin/env ruby
# frozen_string_literal: true

require 'matrix'

# Machine Learning Algorithms from Scratch
# Implements Neural Networks, Linear/Logistic Regression, and Training Algorithms

module MachineLearning
  # Matrix utilities
  module MatrixUtils
    def self.sigmoid(x)
      case x
      when Numeric
        1.0 / (1.0 + Math.exp(-x))
      when Array
        x.map { |val| sigmoid(val) }
      when Matrix
        Matrix.build(x.row_count, x.column_count) { |i, j| sigmoid(x[i, j]) }
      end
    end

    def self.sigmoid_derivative(x)
      s = sigmoid(x)
      case s
      when Numeric
        s * (1.0 - s)
      when Matrix
        Matrix.build(s.row_count, s.column_count) { |i, j| s[i, j] * (1.0 - s[i, j]) }
      end
    end

    def self.relu(x)
      case x
      when Numeric
        [0, x].max
      when Matrix
        Matrix.build(x.row_count, x.column_count) { |i, j| [0, x[i, j]].max }
      end
    end

    def self.relu_derivative(x)
      case x
      when Numeric
        x > 0 ? 1 : 0
      when Matrix
        Matrix.build(x.row_count, x.column_count) { |i, j| x[i, j] > 0 ? 1 : 0 }
      end
    end

    def self.tanh(x)
      case x
      when Numeric
        Math.tanh(x)
      when Matrix
        Matrix.build(x.row_count, x.column_count) { |i, j| Math.tanh(x[i, j]) }
      end
    end

    def self.tanh_derivative(x)
      t = tanh(x)
      case t
      when Numeric
        1.0 - t**2
      when Matrix
        Matrix.build(t.row_count, t.column_count) { |i, j| 1.0 - t[i, j]**2 }
      end
    end

    def self.softmax(x)
      exp_x = x.map { |val| Math.exp(val - x.max) }
      sum = exp_x.sum
      exp_x.map { |val| val / sum }
    end
  end

  # Linear Regression using Gradient Descent
  class LinearRegression
    attr_reader :weights, :bias, :loss_history

    def initialize(learning_rate: 0.01, iterations: 1000)
      @learning_rate = learning_rate
      @iterations = iterations
      @weights = nil
      @bias = 0
      @loss_history = []
    end

    def fit(x_train, y_train)
      n_samples, n_features = x_train.length, x_train[0].length
      @weights = Array.new(n_features, 0.0)
      @bias = 0.0

      @iterations.times do |iter|
        y_pred = predict(x_train)
        
        # Compute gradients
        dw = Array.new(n_features, 0.0)
        db = 0.0

        n_samples.times do |i|
          error = y_pred[i] - y_train[i]
          n_features.times do |j|
            dw[j] += error * x_train[i][j]
          end
          db += error
        end

        # Update parameters
        n_features.times do |j|
          @weights[j] -= @learning_rate * (dw[j] / n_samples)
        end
        @bias -= @learning_rate * (db / n_samples)

        # Track loss
        if iter % 100 == 0
          loss = mean_squared_error(y_train, y_pred)
          @loss_history << loss
        end
      end

      self
    end

    def predict(x)
      x.map do |sample|
        sample.each_with_index.sum { |val, i| val * @weights[i] } + @bias
      end
    end

    def score(x_test, y_test)
      y_pred = predict(x_test)
      1 - (mean_squared_error(y_test, y_pred) / variance(y_test))
    end

    private

    def mean_squared_error(y_true, y_pred)
      y_true.each_with_index.sum { |y, i| (y - y_pred[i])**2 } / y_true.length.to_f
    end

    def variance(y)
      mean = y.sum / y.length.to_f
      y.sum { |val| (val - mean)**2 } / y.length.to_f
    end
  end

  # Logistic Regression for Binary Classification
  class LogisticRegression
    attr_reader :weights, :bias, :loss_history

    def initialize(learning_rate: 0.01, iterations: 1000)
      @learning_rate = learning_rate
      @iterations = iterations
      @weights = nil
      @bias = 0
      @loss_history = []
    end

    def fit(x_train, y_train)
      n_samples, n_features = x_train.length, x_train[0].length
      @weights = Array.new(n_features, 0.0)
      @bias = 0.0

      @iterations.times do |iter|
        # Forward pass
        linear = x_train.map do |sample|
          sample.each_with_index.sum { |val, i| val * @weights[i] } + @bias
        end
        y_pred = linear.map { |z| MatrixUtils.sigmoid(z) }

        # Compute gradients
        dw = Array.new(n_features, 0.0)
        db = 0.0

        n_samples.times do |i|
          error = y_pred[i] - y_train[i]
          n_features.times do |j|
            dw[j] += error * x_train[i][j]
          end
          db += error
        end

        # Update parameters
        n_features.times do |j|
          @weights[j] -= @learning_rate * (dw[j] / n_samples)
        end
        @bias -= @learning_rate * (db / n_samples)

        # Track loss
        if iter % 100 == 0
          loss = binary_cross_entropy(y_train, y_pred)
          @loss_history << loss
        end
      end

      self
    end

    def predict(x, threshold: 0.5)
      predict_proba(x).map { |p| p >= threshold ? 1 : 0 }
    end

    def predict_proba(x)
      x.map do |sample|
        z = sample.each_with_index.sum { |val, i| val * @weights[i] } + @bias
        MatrixUtils.sigmoid(z)
      end
    end

    def accuracy(x_test, y_test)
      y_pred = predict(x_test)
      correct = y_pred.each_with_index.count { |pred, i| pred == y_test[i] }
      correct.to_f / y_test.length
    end

    private

    def binary_cross_entropy(y_true, y_pred)
      epsilon = 1e-15
      y_true.each_with_index.sum do |y, i|
        p = [[y_pred[i], epsilon].max, 1 - epsilon].min
        -y * Math.log(p) - (1 - y) * Math.log(1 - p)
      end / y_true.length.to_f
    end
  end

  # Neural Network with Backpropagation
  class NeuralNetwork
    attr_reader :layers, :loss_history

    def initialize(layer_sizes, activation: :sigmoid, learning_rate: 0.01)
      @layer_sizes = layer_sizes
      @activation = activation
      @learning_rate = learning_rate
      @layers = []
      @loss_history = []
      
      initialize_layers
    end

    def initialize_layers
      (@layer_sizes.length - 1).times do |i|
        layer = {
          weights: Matrix.build(@layer_sizes[i], @layer_sizes[i + 1]) { rand(-1.0..1.0) },
          bias: Vector.elements(Array.new(@layer_sizes[i + 1], 0.0))
        }
        @layers << layer
      end
    end

    def forward(x)
      activations = [to_matrix(x)]
      z_values = []

      @layers.each do |layer|
        z = activations.last * layer[:weights]
        # Add bias to each row
        bias_matrix = Matrix.build(z.row_count, z.column_count) do |i, j|
          z[i, j] + layer[:bias][j]
        end
        z_values << bias_matrix
        activations << activate(bias_matrix)
      end

      { activations: activations, z_values: z_values }
    end

    def train(x_train, y_train, epochs: 100, batch_size: 32, verbose: true)
      n_samples = x_train.length

      epochs.times do |epoch|
        # Shuffle data
        indices = (0...n_samples).to_a.shuffle
        epoch_loss = 0.0
        batches = 0

        indices.each_slice(batch_size) do |batch_indices|
          x_batch = batch_indices.map { |i| x_train[i] }
          y_batch = batch_indices.map { |i| y_train[i] }

          loss = train_batch(x_batch, y_batch)
          epoch_loss += loss
          batches += 1
        end

        avg_loss = epoch_loss / batches
        @loss_history << avg_loss

        if verbose && (epoch % 10 == 0 || epoch == epochs - 1)
          puts "Epoch #{epoch + 1}/#{epochs}, Loss: #{avg_loss.round(6)}"
        end
      end

      self
    end

    def predict(x)
      result = forward(x)
      output = result[:activations].last
      output.row_count == 1 ? output.row(0).to_a : output.to_a
    end

    def evaluate(x_test, y_test)
      predictions = x_test.map { |x| predict(x) }
      correct = 0

      predictions.each_with_index do |pred, i|
        predicted_class = pred.index(pred.max)
        true_class = y_test[i].is_a?(Array) ? y_test[i].index(y_test[i].max) : y_test[i]
        correct += 1 if predicted_class == true_class
      end

      correct.to_f / y_test.length
    end

    private

    def train_batch(x_batch, y_batch)
      total_loss = 0.0

      x_batch.each_with_index do |x, idx|
        y = y_batch[idx]
        
        # Forward pass
        result = forward(x)
        activations = result[:activations]
        z_values = result[:z_values]

        # Compute loss
        y_true = to_matrix([y.is_a?(Array) ? y : [y]])
        y_pred = activations.last
        total_loss += mse_loss(y_true, y_pred)

        # Backpropagation
        delta = (y_pred - y_true).element_wise_multiply(activate_derivative(z_values.last))

        (@layers.length - 1).downto(0) do |i|
          # Compute gradients
          dw = activations[i].transpose * delta
          db = delta.row(0)

          # Update weights and biases
          @layers[i][:weights] -= dw * @learning_rate
          @layers[i][:bias] = Vector.elements(
            @layers[i][:bias].to_a.each_with_index.map { |b, j| b - @learning_rate * db[j] }
          )

          # Propagate error backward
          break if i == 0
          delta = (delta * @layers[i][:weights].transpose).element_wise_multiply(
            activate_derivative(z_values[i - 1])
          )
        end
      end

      total_loss / x_batch.length
    end

    def activate(x)
      case @activation
      when :sigmoid then MatrixUtils.sigmoid(x)
      when :relu then MatrixUtils.relu(x)
      when :tanh then MatrixUtils.tanh(x)
      else x
      end
    end

    def activate_derivative(x)
      case @activation
      when :sigmoid then MatrixUtils.sigmoid_derivative(x)
      when :relu then MatrixUtils.relu_derivative(x)
      when :tanh then MatrixUtils.tanh_derivative(x)
      else Matrix.identity(x.row_count)
      end
    end

    def mse_loss(y_true, y_pred)
      diff = y_true - y_pred
      (diff.element_wise_multiply(diff).sum / y_true.column_count) * 0.5
    end

    def to_matrix(arr)
      return arr if arr.is_a?(Matrix)
      arr = [arr] unless arr[0].is_a?(Array)
      Matrix[*arr.map { |row| row.is_a?(Array) ? row : [row] }]
    end
  end

  # K-Means Clustering
  class KMeans
    attr_reader :centroids, :labels, :inertia

    def initialize(n_clusters: 3, max_iterations: 300, random_seed: nil)
      @n_clusters = n_clusters
      @max_iterations = max_iterations
      @random_seed = random_seed
      @centroids = nil
      @labels = nil
      @inertia = nil
    end

    def fit(x_train)
      srand(@random_seed) if @random_seed
      
      n_samples = x_train.length
      n_features = x_train[0].length

      # Initialize centroids randomly
      @centroids = x_train.sample(@n_clusters)

      @max_iterations.times do |iter|
        # Assign points to nearest centroid
        @labels = assign_clusters(x_train)

        # Update centroids
        new_centroids = []
        @n_clusters.times do |k|
          cluster_points = @labels.each_with_index.select { |label, _| label == k }.map { |_, i| x_train[i] }
          if cluster_points.empty?
            new_centroids << @centroids[k]
          else
            new_centroids << average_point(cluster_points)
          end
        end

        # Check convergence
        break if centroids_equal?(@centroids, new_centroids)
        @centroids = new_centroids
      end

      # Calculate inertia
      @inertia = calculate_inertia(x_train)
      
      self
    end

    def predict(x)
      assign_clusters(x)
    end

    private

    def assign_clusters(x)
      x.map do |point|
        distances = @centroids.map { |centroid| euclidean_distance(point, centroid) }
        distances.index(distances.min)
      end
    end

    def euclidean_distance(point1, point2)
      Math.sqrt(point1.each_with_index.sum { |val, i| (val - point2[i])**2 })
    end

    def average_point(points)
      n_features = points[0].length
      n_features.times.map do |i|
        points.sum { |point| point[i] } / points.length.to_f
      end
    end

    def centroids_equal?(c1, c2, tolerance: 1e-6)
      c1.each_with_index.all? do |centroid, i|
        euclidean_distance(centroid, c2[i]) < tolerance
      end
    end

    def calculate_inertia(x)
      x.each_with_index.sum do |point, i|
        centroid = @centroids[@labels[i]]
        euclidean_distance(point, centroid)**2
      end
    end
  end
end

# Extensions for Matrix element-wise operations
class Matrix
  def element_wise_multiply(other)
    raise ArgumentError, "Matrix dimensions must match" unless row_count == other.row_count && column_count == other.column_count
    Matrix.build(row_count, column_count) { |i, j| self[i, j] * other[i, j] }
  end

  def +(other)
    case other
    when Matrix
      super
    when Numeric
      Matrix.build(row_count, column_count) { |i, j| self[i, j] + other }
    else
      super
    end
  end

  def sum
    to_a.flatten.sum
  end
end

# Demo: Machine Learning algorithms in action
def demo
  puts "=" * 60
  puts "MACHINE LEARNING DEMO"
  puts "=" * 60
  puts

  # Demo 1: Linear Regression
  puts "1. LINEAR REGRESSION"
  puts "-" * 60
  
  # Generate synthetic data: y = 2x + 3 + noise
  x_train = 100.times.map { |i| [(i / 100.0) * 10] }
  y_train = x_train.map { |x| 2 * x[0] + 3 + rand(-1.0..1.0) }

  lr = MachineLearning::LinearRegression.new(learning_rate: 0.01, iterations: 1000)
  lr.fit(x_train, y_train)

  puts "Learned parameters:"
  puts "  Weight: #{lr.weights[0].round(4)} (expected: ~2.0)"
  puts "  Bias: #{lr.bias.round(4)} (expected: ~3.0)"
  
  # Test prediction
  test_x = [[5.0]]
  pred = lr.predict(test_x)[0]
  puts "  Prediction for x=5: #{pred.round(2)} (expected: ~13.0)"
  puts

  # Demo 2: Logistic Regression
  puts "2. LOGISTIC REGRESSION"
  puts "-" * 60
  
  # Generate binary classification data
  x_train = 200.times.map { [rand(0.0..10.0), rand(0.0..10.0)] }
  y_train = x_train.map { |x| (x[0] + x[1] > 10) ? 1 : 0 }

  log_reg = MachineLearning::LogisticRegression.new(learning_rate: 0.1, iterations: 1000)
  log_reg.fit(x_train, y_train)

  accuracy = log_reg.accuracy(x_train, y_train)
  puts "Training accuracy: #{(accuracy * 100).round(2)}%"
  
  test_cases = [[3, 4], [6, 6], [8, 3]]
  test_cases.each do |test_x|
    prob = log_reg.predict_proba([test_x])[0]
    pred = prob >= 0.5 ? 1 : 0
    puts "  Input: #{test_x.inspect} -> Probability: #{prob.round(3)}, Class: #{pred}"
  end
  puts

  # Demo 3: Neural Network (XOR problem)
  puts "3. NEURAL NETWORK (XOR Problem)"
  puts "-" * 60
  
  # XOR dataset
  x_xor = [[0, 0], [0, 1], [1, 0], [1, 1]]
  y_xor = [[0], [1], [1], [0]]

  nn = MachineLearning::NeuralNetwork.new([2, 4, 1], activation: :sigmoid, learning_rate: 0.5)
  puts "Training neural network..."
  nn.train(x_xor, y_xor, epochs: 1000, batch_size: 4, verbose: false)
  
  puts "\nResults:"
  x_xor.each_with_index do |x, i|
    prediction = nn.predict(x)[0]
    expected = y_xor[i][0]
    puts "  Input: #{x.inspect} -> Predicted: #{prediction.round(3)}, Expected: #{expected}"
  end
  puts

  # Demo 4: K-Means Clustering
  puts "4. K-MEANS CLUSTERING"
  puts "-" * 60
  
  # Generate clustered data
  cluster1 = 30.times.map { [rand(0.0..3.0), rand(0.0..3.0)] }
  cluster2 = 30.times.map { [rand(7.0..10.0), rand(7.0..10.0)] }
  cluster3 = 30.times.map { [rand(7.0..10.0), rand(0.0..3.0)] }
  x_cluster = cluster1 + cluster2 + cluster3

  kmeans = MachineLearning::KMeans.new(n_clusters: 3, random_seed: 42)
  kmeans.fit(x_cluster)

  puts "Converged centroids:"
  kmeans.centroids.each_with_index do |centroid, i|
    puts "  Cluster #{i}: [#{centroid.map { |v| v.round(2) }.join(', ')}]"
  end
  puts "  Inertia: #{kmeans.inertia.round(2)}"
  puts

  # Demo 5: Deep Neural Network
  puts "5. DEEP NEURAL NETWORK (Multi-class)"
  puts "-" * 60
  
  # Generate multi-class data
  x_multi = []
  y_multi = []
  
  # Class 0: points around (2, 2)
  20.times { x_multi << [2 + rand(-1.0..1.0), 2 + rand(-1.0..1.0)]; y_multi << [1, 0, 0] }
  # Class 1: points around (6, 2)
  20.times { x_multi << [6 + rand(-1.0..1.0), 2 + rand(-1.0..1.0)]; y_multi << [0, 1, 0] }
  # Class 2: points around (4, 6)
  20.times { x_multi << [4 + rand(-1.0..1.0), 6 + rand(-1.0..1.0)]; y_multi << [0, 0, 1] }

  deep_nn = MachineLearning::NeuralNetwork.new([2, 8, 8, 3], activation: :tanh, learning_rate: 0.1)
  puts "Training deep neural network..."
  deep_nn.train(x_multi, y_multi, epochs: 200, batch_size: 10, verbose: false)
  
  accuracy = deep_nn.evaluate(x_multi, y_multi)
  puts "\nTraining accuracy: #{(accuracy * 100).round(2)}%"
  
  # Test predictions
  test_samples = [[2, 2], [6, 2], [4, 6]]
  puts "\nTest predictions:"
  test_samples.each do |sample|
    pred = deep_nn.predict(sample)
    predicted_class = pred.index(pred.max)
    puts "  Input: #{sample.inspect} -> Class #{predicted_class} (confidence: #{pred[predicted_class].round(3)})"
  end
  
  puts
  puts "=" * 60
  puts "Demo completed!"
end

# Run demo if executed directly
if __FILE__ == $PROGRAM_NAME
  demo
end
