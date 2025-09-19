#!/bin/bash
# Test script for simple messenger setup

echo "Testing CLI Messenger System (Simple Mode)"
echo "========================================="
echo ""

# Test 1: Crypto
echo "Test 1: Crypto component"
echo "Hello World" | ./build/crypto --encrypt | ./build/crypto --decrypt
echo ""

# Test 2: UI
echo "Test 2: UI component"
echo -e "Test message\n/help\n/quit" | ./build/ui > /dev/null
echo ""

# Test 3: Network (basic)
echo "Test 3: Network component"
./build/network --listen --port 8080 &
NETWORK_PID=$!
sleep 2
echo "Test message" | ./build/network --send --host 127.0.0.1 --port 8080
kill $NETWORK_PID 2>/dev/null || true
wait $NETWORK_PID 2>/dev/null || true
echo ""

# Test 4: Complete pipeline
echo "Test 4: Complete pipeline"
echo "Pipeline test" | ./build/ui | ./build/crypto --encrypt | ./build/crypto --decrypt
echo ""

echo "All tests completed!"
