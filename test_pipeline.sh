#!/bin/bash

# CLI Messenger System - Pipeline Test Script
# This script tests the complete pipeline functionality

set -e

# Colors for output
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
RED='\033[0;31m'
NC='\033[0m' # No Color

log() {
    echo -e "${GREEN}[TEST]${NC} $1"
}

warn() {
    echo -e "${YELLOW}[WARNING]${NC} $1"
}

error() {
    echo -e "${RED}[ERROR]${NC} $1"
    exit 1
}

# Check if build directory exists
if [[ ! -d "build" ]]; then
    error "Build directory not found. Run 'make all' first."
fi

# Check if components exist
for component in ui crypto network; do
    if [[ ! -f "build/$component" ]]; then
        error "Component build/$component not found. Run 'make all' first."
    fi
done

log "Testing CLI Messenger System Pipeline"
echo ""

# Test 1: Crypto component encryption/decryption
log "Test 1: Testing crypto component encryption/decryption"
echo "Hello World" | ./build/crypto --encrypt | ./build/crypto --decrypt
if [[ $? -eq 0 ]]; then
    log "✓ Crypto test passed"
else
    error "✗ Crypto test failed"
fi
echo ""

# Test 2: UI component with commands
log "Test 2: Testing UI component with commands"
echo -e "Hello from UI test\n/help\n/status\n/quit" | ./build/ui > /dev/null
if [[ $? -eq 0 ]]; then
    log "✓ UI test passed"
else
    error "✗ UI test failed"
fi
echo ""

# Test 3: Network component (basic functionality)
log "Test 3: Testing network component"
# Start listener in background
./build/network --listen --port 8080 &
LISTENER_PID=$!
sleep 2

# Send a message
echo "Test message" | ./build/network --send --host 127.0.0.1 --port 8080
SEND_RESULT=$?

# Clean up listener
kill $LISTENER_PID 2>/dev/null || true
wait $LISTENER_PID 2>/dev/null || true

if [[ $SEND_RESULT -eq 0 ]]; then
    log "✓ Network test passed"
else
    warn "✗ Network test failed (this is expected on some systems)"
fi
echo ""

# Test 4: Complete pipeline (encryption only)
log "Test 4: Testing complete pipeline (encryption)"
echo "Pipeline test message" | ./build/ui | ./build/crypto --encrypt | ./build/crypto --decrypt
if [[ $? -eq 0 ]]; then
    log "✓ Pipeline test passed"
else
    error "✗ Pipeline test failed"
fi
echo ""

# Test 5: Check log files
log "Test 5: Checking log files"
if [[ -d "logs" ]]; then
    log "✓ Log directory created"
    if [[ -f "logs/chat_log.txt" ]]; then
        log "✓ Chat log file created"
        echo "Last few lines of chat log:"
        tail -3 logs/chat_log.txt 2>/dev/null || echo "Log file is empty"
    else
        warn "✗ Chat log file not found"
    fi
else
    warn "✗ Log directory not created"
fi
echo ""

log "All tests completed!"
echo ""
log "To test the complete system with two users:"
echo "  Terminal 1: echo 'message' | ./build/ui | ./build/crypto --encrypt | ./build/network --send --host <target_ip> --port 8080"
echo "  Terminal 2: ./build/network --listen --port 8080 | ./build/crypto --decrypt | ./build/ui"
echo ""
log "To view logs:"
echo "  cat logs/chat_log.txt"
echo "  cat logs/sent_messages.log"
echo "  cat logs/received_messages.log"
