# CLI Messenger

An example of a modular CLI-based messenger system that allows users to communicate over the Internet using a pipeline architecture with file system isolation via chroot.

### Architecture
- **Modular Pipeline Design**: Three separate components communicating via stdin/stdout
- **UI Component** (`ui.cpp`): User interface with message logging and command processing
- **Crypto Component** (`crypto.cpp`): AES-256 encryption/decryption using OpenSSL
- **Network Component** (`network.cpp`): TCP socket communication for Internet messaging

### Security Features
- **AES-256-CBC Encryption**: All network communication is encrypted
- **Message Logging**: Comprehensive logging to multiple files
- **Input Validation**: Protection against buffer overflows and injection attacks
- **Chroot Support**: File system isolation (with macOS-compatible setup script)
- **User Isolation**: Components run as restricted user with no shell access

### Quick Start

#### Simple Usage (No Chroot)
```bash
# Setup
./setup_simple.sh

# User A (Sender)
echo "Hello World" | ./build/ui | ./build/crypto --encrypt | ./build/network --send --host 192.168.1.100 --port 8080

# User B (Receiver)
./build/network --listen --port 8080 | ./build/crypto --decrypt | ./build/ui
```

#### Secure Usage (With Chroot)
```bash
# Setup (macOS)
sudo ./setup_chroot_macos.sh
make install-chroot

# Enter chroot environment
sudo messenger-chroot

# Use components inside chroot
./bin/ui | ./bin/crypto --encrypt | ./bin/network --send --host target --port 8080
```

---

## Architecture Overview

```
Terminal Input → UI Component → Crypto Component → Network Component → Internet
Internet → Network Component → Crypto Component → UI Component → Terminal Display
```

The system consists of three separate components that communicate via standard input/output pipes:

- **UI Component**: Handles user interface, message logging, and command processing
- **Crypto Component**: Provides AES-256 encryption/decryption for secure communication
- **Network Component**: Manages TCP socket communication over the Internet

## Security Features

- **File System Isolation**: All components run within a chroot jail
- **User Isolation**: Components run as a restricted user with no shell access
- **Message Logging**: Comprehensive logging of all communications
- **Encrypted Communication**: AES-256 encryption for all network traffic
- **Input Validation**: Protection against buffer overflows and injection attacks

## Prerequisites

- C++17 compatible compiler (g++)
- OpenSSL development libraries
- Linux/Unix system with chroot support
- Root access for chroot setup

### Installing Dependencies

**Ubuntu/Debian:**
```bash
sudo apt-get update
sudo apt-get install build-essential libssl-dev
```

**CentOS/RHEL:**
```bash
sudo yum groupinstall "Development Tools"
sudo yum install openssl-devel
```

**macOS:**
```bash
brew install openssl
export LDFLAGS="-L$(brew --prefix openssl)/lib"
export CPPFLAGS="-I$(brew --prefix openssl)/include"
```

## Building the System

1. **Clone or download the project files**
2. **Build all components:**
   ```bash
   make all
   ```

3. **Set up chroot environment:**
   ```bash
   # For Linux
   sudo ./setup_chroot.sh
   
   # For macOS
   sudo ./setup_chroot_macos.sh
   
   # Or use simple setup (no chroot)
   ./setup_simple.sh
   ```

4. **Install components to chroot:**
   ```bash
   make install-chroot
   ```

## Component Details

### UI Component (`ui.cpp`)

**Purpose**: Handle user interface and message logging

**Features**:
- Read user input from stdin
- Display incoming messages with timestamps
- Multi-threaded input/output handling
- Command processing (`/quit`, `/help`, `/status`)
- Comprehensive message logging to multiple files

**Usage**:
```bash
# Direct usage
./ui

# In pipeline
echo "message" | ./ui | ./crypto --encrypt | ./network --send --host target --port 8080
```

**Commands**:
- `/help` - Show available commands
- `/quit` or `/exit` - Exit the application
- `/status` - Show connection status

**Log Files**:
- `logs/chat_log.txt` - Complete chat history
- `logs/sent_messages.log` - Outgoing messages
- `logs/received_messages.log` - Incoming messages

### Crypto Component (`crypto.cpp`)

**Purpose**: Handle encryption and decryption of messages

**Features**:
- AES-256-CBC encryption
- Random IV generation for each message
- Command line mode selection (`--encrypt` or `--decrypt`)
- Environment variable key support

**Usage**:
```bash
# Encrypt mode
echo "message" | ./crypto --encrypt

# Decrypt mode
echo "encrypted_data" | ./crypto --decrypt

# Test encryption/decryption
echo "Hello World" | ./crypto --encrypt | ./crypto --decrypt
```

**Environment Variables**:
- `MESSENGER_KEY`: 64-character hex string for AES-256 key (optional)

### Network Component (`network.cpp`)

**Purpose**: Send and receive messages over TCP

**Features**:
- TCP socket communication
- Listen mode for receiving connections
- Send mode for connecting to remote hosts
- Multi-threaded connection handling
- Graceful error handling

**Usage**:
```bash
# Listen mode
./network --listen --port 8080

# Send mode
echo "message" | ./network --send --host 192.168.1.100 --port 8080
```

## Chroot Environment

The system runs within a secure chroot jail located at `/var/chroot/messenger/`:

```
/var/chroot/messenger/
├── bin/                    # Executable components
│   ├── ui
│   ├── crypto
│   └── network
├── logs/                   # Message logs
│   ├── chat_log.txt
│   ├── sent_messages.log
│   └── received_messages.log
├── tmp/                    # Temporary files
├── etc/                    # System configuration
├── lib64/                  # System libraries
└── usr/lib64/              # User libraries
```

### Entering the Chroot Environment

```bash
# Enter chroot environment
sudo messenger-chroot

# Inside chroot, run components
./bin/ui | ./bin/crypto --encrypt | ./bin/network --send --host target --port 8080
```

## Usage Examples

### Basic Communication Setup

**User A (Sender):**
```bash
# Enter chroot
sudo messenger-chroot

# Start sender pipeline
./bin/ui | ./bin/crypto --encrypt | ./bin/network --send --host 192.168.1.100 --port 8080
```

**User B (Receiver):**
```bash
# Enter chroot
sudo messenger-chroot

# Start receiver pipeline
./bin/network --listen --port 8080 | ./bin/crypto --decrypt | ./bin/ui
```

### Bidirectional Communication

For bidirectional communication, each user needs to run both pipelines:

**User A:**
```bash
# Terminal 1 - Send messages
./bin/ui | ./bin/crypto --encrypt | ./bin/network --send --host 192.168.1.100 --port 8080

# Terminal 2 - Receive messages
./bin/network --listen --port 8081 | ./bin/crypto --decrypt | ./bin/ui
```

**User B:**
```bash
# Terminal 1 - Send messages
./bin/ui | ./bin/crypto --encrypt | ./bin/network --send --host 192.168.1.101 --port 8081

# Terminal 2 - Receive messages
./bin/network --listen --port 8080 | ./bin/crypto --decrypt | ./bin/ui
```

### Testing Components

```bash
# Test crypto component
make test-crypto

# Test UI component
make test-ui

# Test network component
make test-network-listen  # In one terminal
make test-network-send    # In another terminal

# Test complete pipeline
make test-pipeline

# Run simple tests
./test_simple.sh

# Run complete demo
./demo.sh
```

## Configuration

### Environment Variables

- `MESSENGER_USER`: Username for the UI component
- `MESSENGER_KEY`: 64-character hex string for AES-256 encryption key

### Key Management

**Default Key (Not Secure for Production):**
The system uses a hardcoded default key for simplicity. For production use, set a secure key:

```bash
export MESSENGER_KEY="your_64_character_hex_key_here"
```

**Generate a Secure Key:**
```bash
openssl rand -hex 32
```

## Logging

All components provide comprehensive logging:

- **Debug Logs**: Sent to stderr with component prefixes
- **Message Logs**: Stored in chroot logs directory
- **Chat History**: Complete conversation log
- **Sent/Received**: Separate logs for outgoing and incoming messages

### Viewing Logs

```bash
# View all logs
sudo cat /var/chroot/messenger/logs/chat_log.txt

# Follow logs in real-time
sudo tail -f /var/chroot/messenger/logs/sent_messages.log

# View received messages
sudo cat /var/chroot/messenger/logs/received_messages.log

# For simple setup
cat logs/chat_log.txt
cat logs/sent_messages.log
cat logs/received_messages.log
```

## Security Considerations

### File System Security
- All file operations limited to chroot directory
- No access to system files or user directories
- Path traversal attacks contained within chroot

### Network Security
- All communication encrypted with AES-256
- No plaintext transmission over network
- Components isolated from direct network access

### User Security
- Components run as restricted user
- No shell access for messenger user
- Limited file permissions within chroot

## Troubleshooting

### Common Issues

**1. Permission Denied Errors**
```bash
# Fix ownership
sudo chown -R messenger:messenger /var/chroot/messenger
```

**2. Library Not Found Errors**
```bash
# Rebuild and reinstall
make clean
make all
make install-chroot
```

**3. Network Connection Issues**
- Check firewall settings
- Verify port availability
- Ensure correct host/port configuration

**4. Encryption/Decryption Errors**
- Verify both users have the same encryption key
- Check environment variable settings
- Ensure OpenSSL libraries are properly installed

### Debug Mode

Enable debug logging by checking stderr output:
```bash
# All debug messages go to stderr
./bin/ui 2>debug.log
```

## Development

### Building Individual Components

```bash
# Build specific component
make ui
make crypto
make network
```

### Cleaning Build Files

```bash
# Clean build directory
make clean

# Clean chroot installation
make clean-chroot
```

### Code Structure

- `common.h` - Shared utilities and logging
- `ui.cpp` - User interface component
- `crypto.cpp` - Encryption/decryption component
- `network.cpp` - Network communication component
- `Makefile` - Build system
- `setup_chroot.sh` - Linux chroot environment setup
- `setup_chroot_macos.sh` - macOS chroot environment setup
- `setup_simple.sh` - Simple setup without chroot

## Files Created

1. **`common.h`** - Shared utilities and logging system
2. **`ui.cpp`** - User interface component with threading
3. **`crypto.cpp`** - Encryption/decryption component with OpenSSL
4. **`network.cpp`** - Network communication component with TCP sockets
5. **`Makefile`** - Build system with macOS compatibility
6. **`setup_chroot.sh`** - Linux chroot setup script
7. **`setup_chroot_macos.sh`** - macOS chroot setup script
8. **`setup_simple.sh`** - Simple setup without chroot
9. **`test_pipeline.sh`** - Complete pipeline testing
10. **`demo.sh`** - Full system demonstration
11. **`run_messenger.sh`** - Usage guide and status checker
12. **`test_simple.sh`** - Simple testing script

## Technical Details

- **Language**: C++17
- **Libraries**: OpenSSL for encryption, pthread for threading
- **Platform**: macOS (with Linux compatibility)
- **Build System**: Make with proper dependency management
- **Logging**: Multi-file logging with timestamps and component prefixes

## Message Flow

```
User Input → UI Component → Crypto Component → Network Component → Internet
Internet → Network Component → Crypto Component → UI Component → User Display
```

## Security Measures

1. **Encryption**: All messages encrypted with AES-256-CBC
2. **File System Isolation**: Chroot jail prevents access to system files
3. **User Isolation**: Restricted user account with no shell access
4. **Input Validation**: Protection against common attack vectors
5. **Audit Logging**: Complete message history for security analysis

## Logging System

- **`chat_log.txt`**: Complete conversation history
- **`sent_messages.log`**: Outgoing messages only
- **`received_messages.log`**: Incoming messages only
- **Debug logs**: Sent to stderr with component prefixes

## License

MIT
