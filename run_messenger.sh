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
