#!/bin/bash

# CLI Messenger System - Simple Setup Script (No Chroot)
# This script sets up the messenger system without chroot for easier testing

set -e

# Colors for output
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
RED='\033[0;31m'
NC='\033[0m' # No Color

log() {
    echo -e "${GREEN}[SETUP]${NC} $1"
}

warn() {
    echo -e "${YELLOW}[WARNING]${NC} $1"
}

error() {
    echo -e "${RED}[ERROR]${NC} $1"
    exit 1
}

log "Setting up CLI Messenger System (Simple Mode)"
echo ""

# Check if build directory exists
if [[ ! -d "build" ]]; then
    log "Building components..."
    make all
fi

# Create logs directory
log "Creating logs directory..."
mkdir -p logs
touch logs/chat_log.txt logs/sent_messages.log logs/received_messages.log

# Create a simple run script
log "Creating run script..."
cat > run_messenger.sh << 'EOF'
#!/bin/bash
# Simple script to run the messenger system

echo "CLI Messenger System - Simple Mode"
echo "================================="
echo ""
echo "Available commands:"
echo "  ./build/ui                    - Start UI component"
echo "  ./build/crypto --encrypt      - Encrypt mode"
echo "  ./build/crypto --decrypt      - Decrypt mode"
echo "  ./build/network --listen --port <port>  - Listen for connections"
echo "  ./build/network --send --host <host> --port <port>  - Send messages"
echo ""
echo "Example usage:"
echo "  # User A (Sender):"
echo "  echo 'Hello World' | ./build/ui | ./build/crypto --encrypt | ./build/network --send --host 192.168.1.100 --port 8080"
echo ""
echo "  # User B (Receiver):"
echo "  ./build/network --listen --port 8080 | ./build/crypto --decrypt | ./build/ui"
echo ""
echo "  # Bidirectional communication:"
echo "  # Terminal 1: echo 'message' | ./build/ui | ./build/crypto --encrypt | ./build/network --send --host 192.168.1.100 --port 8080"
echo "  # Terminal 2: ./build/network --listen --port 8080 | ./build/crypto --decrypt | ./build/ui"
echo ""
echo "Logs are stored in ./logs/"
echo ""

# Show current status
echo "Current status:"
echo "✓ Components built: $(ls build/ | wc -l | tr -d ' ') files"
echo "✓ Logs directory: $(ls logs/ | wc -l | tr -d ' ') files"
echo ""

# Test crypto component
echo "Testing crypto component..."
echo "Hello World" | ./build/crypto --encrypt | ./build/crypto --decrypt
if [[ $? -eq 0 ]]; then
    echo "✓ Crypto component working"
else
    echo "✗ Crypto component failed"
fi
echo ""

echo "Setup complete! You can now use the messenger system."
echo "Run './run_messenger.sh' to see usage examples."
EOF

chmod +x run_messenger.sh

# Create a test script
log "Creating test script..."
cat > test_simple.sh << 'EOF'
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
EOF

chmod +x test_simple.sh

log "Simple setup complete!"
echo ""
log "To use the messenger system:"
echo "  ./run_messenger.sh"
echo ""
log "To test the system:"
echo "  ./test_simple.sh"
echo ""
log "To run the complete demo:"
echo "  ./demo.sh"
echo ""
log "Files created:"
echo "  - run_messenger.sh (usage guide)"
echo "  - test_simple.sh (test script)"
echo "  - logs/ (message logs)"
echo ""
warn "Note: This is a simple setup without chroot security."
warn "For production use, consider using the chroot setup:"
warn "  sudo ./setup_chroot_macos.sh"
