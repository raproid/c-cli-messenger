#!/bin/bash

# CLI Messenger System - macOS Chroot Setup Script
# This script creates a secure chroot environment for the messenger components on macOS

set -e

# Configuration
CHROOT_DIR="/var/chroot/messenger"
MESSENGER_USER="messenger"
MESSENGER_GROUP="messenger"

# Colors for output
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
NC='\033[0m' # No Color

# Logging function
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

# Check if running as root
if [[ $EUID -ne 0 ]]; then
   error "This script must be run as root (use sudo)"
fi

log "Starting chroot environment setup for CLI Messenger System on macOS"

# Create chroot directory structure
log "Creating directory structure..."
mkdir -p "$CHROOT_DIR"/{bin,logs,tmp,etc,lib,usr/lib,dev,proc}

# Set proper permissions
chmod 755 "$CHROOT_DIR"
chmod 755 "$CHROOT_DIR"/{bin,logs,tmp,etc,lib,usr,dev,proc}

# Create messenger user and group (macOS style)
log "Creating messenger user and group..."
if ! dscl . -read /Groups/"$MESSENGER_GROUP" > /dev/null 2>&1; then
    # Create group
    dscl . -create /Groups/"$MESSENGER_GROUP"
    dscl . -create /Groups/"$MESSENGER_GROUP" gid 1001
    dscl . -create /Groups/"$MESSENGER_GROUP" passwd "*"
    log "Created group: $MESSENGER_GROUP"
else
    log "Group $MESSENGER_GROUP already exists"
fi

if ! dscl . -read /Users/"$MESSENGER_USER" > /dev/null 2>&1; then
    # Create user
    dscl . -create /Users/"$MESSENGER_USER"
    dscl . -create /Users/"$MESSENGER_USER" uid 1001
    dscl . -create /Users/"$MESSENGER_USER" gid 1001
    dscl . -create /Users/"$MESSENGER_USER" home "$CHROOT_DIR"
    dscl . -create /Users/"$MESSENGER_USER" shell /usr/bin/false
    dscl . -create /Users/"$MESSENGER_USER" passwd "*"
    log "Created user: $MESSENGER_USER"
else
    log "User $MESSENGER_USER already exists"
fi

# Copy essential system files
log "Copying essential system files..."

# Copy /etc/passwd and /etc/group (minimal versions)
cat > "$CHROOT_DIR/etc/passwd" << EOF
root:*:0:0:System Administrator:/var/root:/bin/sh
$MESSENGER_USER:*:1001:1001:Messenger User:$CHROOT_DIR:/usr/bin/false
EOF

cat > "$CHROOT_DIR/etc/group" << EOF
wheel:*:0:root
$MESSENGER_GROUP:*:1001:
EOF

# Copy essential libraries for macOS
log "Copying essential libraries..."

# Find and copy required libraries for the binaries
copy_libs() {
    local binary="$1"
    local lib_dir="$CHROOT_DIR/lib"
    local usr_lib_dir="$CHROOT_DIR/usr/lib"
    
    # Get list of required libraries
    otool -L "$binary" 2>/dev/null | grep -E '^\s+[^@]' | while read line; do
        lib_path=$(echo "$line" | awk '{print $1}' | tr -d ' ')
        if [[ -f "$lib_path" ]]; then
            # Determine target directory
            if [[ "$lib_path" == /usr/lib* ]]; then
                target_dir="$usr_lib_dir"
            else
                target_dir="$lib_dir"
            fi
            
            # Create directory if it doesn't exist
            mkdir -p "$target_dir"
            
            # Copy library
            cp "$lib_path" "$target_dir/"
            log "Copied library: $lib_path -> $target_dir/"
        fi
    done
}

# Copy libraries for each component (if they exist)
if [[ -f "build/ui" ]]; then
    copy_libs "build/ui"
fi
if [[ -f "build/crypto" ]]; then
    copy_libs "build/crypto"
fi
if [[ -f "build/network" ]]; then
    copy_libs "build/network"
fi

# Copy essential system libraries for macOS
log "Copying system libraries..."
for lib in /usr/lib/libc++.1.dylib /usr/lib/libSystem.B.dylib /usr/lib/libpthread.dylib; do
    if [[ -f "$lib" ]]; then
        cp "$lib" "$CHROOT_DIR/lib/"
        log "Copied: $lib"
    fi
done

# Copy OpenSSL libraries
for lib in /opt/homebrew/lib/libssl*.dylib /opt/homebrew/lib/libcrypto*.dylib; do
    if [[ -f "$lib" ]]; then
        cp "$lib" "$CHROOT_DIR/usr/lib/"
        log "Copied: $lib"
    fi
done

# Create device files (macOS doesn't use mknod the same way)
log "Creating device files..."
# macOS uses /dev/null, /dev/zero, etc. from the host system
# We'll create symlinks to the host system devices
ln -sf /dev/null "$CHROOT_DIR/dev/null"
ln -sf /dev/zero "$CHROOT_DIR/dev/zero"
ln -sf /dev/random "$CHROOT_DIR/dev/random"
ln -sf /dev/urandom "$CHROOT_DIR/dev/urandom"

# Create proc mount point
log "Setting up proc filesystem..."
mkdir -p "$CHROOT_DIR/proc"

# Set ownership
log "Setting ownership..."
chown -R "$MESSENGER_USER:$MESSENGER_GROUP" "$CHROOT_DIR"

# Create log files with proper permissions
log "Creating log files..."
touch "$CHROOT_DIR/logs/chat_log.txt"
touch "$CHROOT_DIR/logs/sent_messages.log"
touch "$CHROOT_DIR/logs/received_messages.log"
chown "$MESSENGER_USER:$MESSENGER_GROUP" "$CHROOT_DIR/logs"/*.log
chmod 644 "$CHROOT_DIR/logs"/*.log

# Create a simple shell script for easy chroot entry
cat > "$CHROOT_DIR/start_messenger.sh" << 'EOF'
#!/bin/bash
# Simple script to start messenger components in chroot

echo "CLI Messenger System - Chroot Environment (macOS)"
echo "================================================"
echo ""
echo "Available commands:"
echo "  ./bin/ui                    - Start UI component"
echo "  ./bin/crypto --encrypt      - Encrypt mode"
echo "  ./bin/crypto --decrypt      - Decrypt mode"
echo "  ./bin/network --listen --port <port>  - Listen for connections"
echo "  ./bin/network --send --host <host> --port <port>  - Send messages"
echo ""
echo "Example usage:"
echo "  ./bin/ui | ./bin/crypto --encrypt | ./bin/network --send --host 192.168.1.100 --port 8080"
echo "  ./bin/network --listen --port 8080 | ./bin/crypto --decrypt | ./bin/ui"
echo ""
echo "Logs are stored in ./logs/"
echo "Type 'exit' to leave chroot environment"
echo ""

# Start bash shell
/bin/bash
EOF

chmod +x "$CHROOT_DIR/start_messenger.sh"
chown "$MESSENGER_USER:$MESSENGER_GROUP" "$CHROOT_DIR/start_messenger.sh"

# Create a wrapper script for easy chroot access
cat > "/usr/local/bin/messenger-chroot" << EOF
#!/bin/bash
# Wrapper script to enter messenger chroot environment

if [[ \$EUID -ne 0 ]]; then
    echo "This script must be run as root (use sudo)"
    exit 1
fi

# Enter chroot
chroot "$CHROOT_DIR" /start_messenger.sh
EOF

chmod +x "/usr/local/bin/messenger-chroot"

# Create security configuration file
cat > "$CHROOT_DIR/security.conf" << EOF
# CLI Messenger System Security Configuration (macOS)
# This file documents the security measures in place

## File System Isolation
- All components run within chroot jail: $CHROOT_DIR
- No access to system files, home directories, or other user data
- All file operations limited to chroot directory structure

## User Isolation
- Components run as user: $MESSENGER_USER
- No shell access (shell: /usr/bin/false)
- Limited file permissions within chroot

## Network Security
- Components only communicate via stdin/stdout pipes
- No direct file system access to sensitive data
- All network operations isolated to specific ports

## Logging
- All messages logged to chroot directory only
- Separate logs for sent/received messages
- Debug information sent to stderr

## macOS Specific Notes
- Uses dscl for user/group management
- Device files are symlinks to host system
- Libraries copied from /opt/homebrew for OpenSSL

## Usage
- Enter chroot: sudo messenger-chroot
- Run components: ./bin/component_name [options]
- View logs: cat logs/*.log
EOF

chown "$MESSENGER_USER:$MESSENGER_GROUP" "$CHROOT_DIR/security.conf"

log "Chroot environment setup complete!"
echo ""
log "Directory structure created:"
find "$CHROOT_DIR" -type d | sort
echo ""
log "To enter the chroot environment:"
echo "  sudo messenger-chroot"
echo ""
log "To build and install components:"
echo "  make all"
echo "  make install-chroot"
echo ""
log "Security configuration saved to: $CHROOT_DIR/security.conf"
echo ""
warn "Remember to build the components before using:"
echo "  make all && make install-chroot"
