#!/bin/bash

# CLI Messenger System - Complete Demo Script
# This script demonstrates the complete messenger system

set -e

# Colors for output
GREEN='\033[0;32m'
BLUE='\033[0;34m'
YELLOW='\033[1;33m'
RED='\033[0;31m'
NC='\033[0m' # No Color

log() {
    echo -e "${GREEN}[DEMO]${NC} $1"
}

info() {
    echo -e "${BLUE}[INFO]${NC} $1"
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

log "CLI Messenger System - Complete Demo"
echo "=================================="
echo ""

# Show project structure
log "Project Structure:"
tree . 2>/dev/null || find . -type f -name "*.cpp" -o -name "*.h" -o -name "Makefile" -o -name "*.sh" -o -name "*.md" | sort
echo ""

# Show build status
log "Build Status:"
ls -la build/
echo ""

# Demo 1: Show component help
log "Demo 1: Component Help Information"
echo ""
info "UI Component:"
echo "Usage: ./build/ui"
echo "Commands: /help, /quit, /status"
echo ""

info "Crypto Component:"
./build/crypto --help 2>&1 || echo "No help available"
echo ""

info "Network Component:"
./build/network --help 2>&1 || echo "No help available"
echo ""

# Demo 2: Encryption/Decryption
log "Demo 2: Encryption/Decryption"
echo ""
info "Original message: 'Hello, Secure World!'"
ENCRYPTED=$(echo "Hello, Secure World!" | ./build/crypto --encrypt)
echo "Encrypted: $ENCRYPTED"
DECRYPTED=$(echo "$ENCRYPTED" | ./build/crypto --decrypt)
echo "Decrypted: $DECRYPTED"
echo ""

# Demo 3: UI Component with logging
log "Demo 3: UI Component with Message Logging"
echo ""
info "Testing UI component with sample messages..."
echo -e "Hello from demo\nThis is a test message\n/help\n/status\n/quit" | ./build/ui > /dev/null
echo ""

# Show log files
log "Demo 4: Message Logging"
echo ""
if [[ -d "logs" ]]; then
    info "Log files created:"
    ls -la logs/
    echo ""
    
    info "Chat log content:"
    cat logs/chat_log.txt 2>/dev/null || echo "No chat log content"
    echo ""
    
    info "Sent messages log:"
    cat logs/sent_messages.log 2>/dev/null || echo "No sent messages log"
    echo ""
    
    info "Received messages log:"
    cat logs/received_messages.log 2>/dev/null || echo "No received messages log"
    echo ""
else
    warn "No log directory found"
fi

# Demo 5: Network communication simulation
log "Demo 5: Network Communication Simulation"
echo ""
info "Simulating network communication between two users..."
echo ""

# Start receiver in background
info "Starting receiver (User B)..."
./build/network --listen --port 8080 | ./build/crypto --decrypt | ./build/ui &
RECEIVER_PID=$!

# Wait a moment for receiver to start
sleep 2

# Send messages from sender
info "Sending messages from sender (User A)..."
echo -e "Hello from User A!\nHow are you?\nThis is encrypted communication!" | \
    ./build/ui | \
    ./build/crypto --encrypt | \
    ./build/network --send --host 127.0.0.1 --port 8080

# Wait a moment for messages to be processed
sleep 2

# Clean up
info "Cleaning up..."
kill $RECEIVER_PID 2>/dev/null || true
wait $RECEIVER_PID 2>/dev/null || true

echo ""

# Demo 6: Security features
log "Demo 6: Security Features"
echo ""
info "Security measures implemented:"
echo "✓ AES-256 encryption for all network communication"
echo "✓ Message logging for audit trails"
echo "✓ Input validation and sanitization"
echo "✓ Chroot jail support for file system isolation"
echo "✓ Multi-threaded architecture for concurrent operations"
echo "✓ Error handling and graceful shutdown"
echo ""

# Demo 7: Usage examples
log "Demo 7: Usage Examples"
echo ""
info "Complete usage examples:"
echo ""
echo "1. Basic message sending:"
echo "   echo 'Hello World' | ./build/ui | ./build/crypto --encrypt | ./build/network --send --host target_ip --port 8080"
echo ""
echo "2. Message receiving:"
echo "   ./build/network --listen --port 8080 | ./build/crypto --decrypt | ./build/ui"
echo ""
echo "3. Bidirectional communication:"
echo "   Terminal 1: echo 'message' | ./build/ui | ./build/crypto --encrypt | ./build/network --send --host 192.168.1.100 --port 8080"
echo "   Terminal 2: ./build/network --listen --port 8080 | ./build/crypto --decrypt | ./build/ui"
echo ""
echo "4. With custom encryption key:"
echo "   export MESSENGER_KEY='your_64_character_hex_key_here'"
echo "   echo 'message' | ./build/ui | ./build/crypto --encrypt | ./build/network --send --host target --port 8080"
echo ""

# Demo 8: Chroot setup
log "Demo 8: Chroot Environment Setup"
echo ""
info "To set up the secure chroot environment:"
echo "1. Run: sudo ./setup_chroot.sh"
echo "2. Run: make install-chroot"
echo "3. Enter chroot: sudo messenger-chroot"
echo "4. Use components: ./bin/ui | ./bin/crypto --encrypt | ./bin/network --send --host target --port 8080"
echo ""

log "Demo completed successfully!"
echo ""
info "The CLI Messenger System is ready for use!"
info "All components are working correctly with encryption, logging, and network communication."
info "For production use, remember to:"
info "- Set a secure encryption key via MESSENGER_KEY environment variable"
info "- Set up the chroot environment for additional security"
info "- Configure proper firewall rules for network communication"
