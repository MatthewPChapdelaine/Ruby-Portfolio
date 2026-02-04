# Quick Start Guide

## Run All Demos (One Command)

```bash
cd /home/matthew/repos/Programming_Repos/ruby-projects/learning/expert/

# Run all demos sequentially
for prog in compiler-interpreter machine-learning async-task-queue protocol-implementation real-time-system distributed-system; do
    echo "=========================================="
    echo "Running: $prog.rb"
    echo "=========================================="
    ruby $prog.rb --demo 2>/dev/null || ruby $prog.rb 2>/dev/null
    echo
    sleep 2
done
```

## Individual Programs

```bash
# 1. Compiler/Interpreter (with REPL)
ruby compiler-interpreter.rb --repl

# 2. Machine Learning (5 algorithms)
ruby machine-learning.rb

# 3. Async Task Queue (job processing)
ruby async-task-queue.rb

# 4. WebSocket Protocol (chat demo)
ruby protocol-implementation.rb

# 5. Stream Processing (real-time events)
ruby real-time-system.rb

# 6. Distributed System (Raft consensus)
ruby distributed-system.rb
```

## What Each Program Does

| Program | Description | Key Feature |
|---------|-------------|-------------|
| compiler-interpreter.rb | Custom language interpreter | Interactive REPL |
| machine-learning.rb | ML algorithms from scratch | Neural networks |
| async-task-queue.rb | Job queue with workers | Multi-threaded |
| protocol-implementation.rb | WebSocket RFC 6455 | Chat application |
| real-time-system.rb | Stream processing | Time windows |
| distributed-system.rb | Raft consensus | Leader election |

## Examples

### Interpreter REPL
```ruby
>> x = 10;
=> 10
>> y = 20;
=> 20
>> x + y;
=> 30
>> def factorial(n) { if (n < 2) { return 1; } else { return n * factorial(n - 1); } }
>> factorial(5);
=> 120
```

### Machine Learning
- Trains linear regression on synthetic data
- Classifies data with logistic regression (98% accuracy)
- Solves XOR with neural network
- Clusters data with K-Means
- Multi-class classification with deep network

### Async Queue
- Processes 20 jobs with 4 workers
- Handles email, data processing, reports, backups
- Automatic retries on failure
- Persistent job storage

### WebSocket Chat
- Server on port 8765
- Multiple clients chat in real-time
- Full protocol implementation
- Broadcasts messages to all clients

### Stream Processing
- Processes 60 sensor events
- Filters high temperature alerts
- Aggregates statistics (avg, min, max)
- 5-second tumbling windows
- Multi-sink fanout

### Distributed System
- 3-node Raft cluster
- Leader election with voting
- Heartbeat mechanisms
- TCP-based RPC

## More Information

- See `README.md` for detailed documentation
- See `VERIFICATION.md` for test results
- All programs are self-contained (no gems needed)
- Each program has inline documentation

Enjoy exploring expert-level Ruby programming! 🚀
