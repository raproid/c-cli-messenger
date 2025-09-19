# CLI Messenger System Makefile
# Compiler and flags
CXX = g++
CXXFLAGS = -std=c++17 -Wall -Wextra -O2 -g -I/opt/homebrew/include
LDFLAGS = -L/opt/homebrew/lib -lssl -lcrypto -lpthread

# Readline support
READLINE_CFLAGS = -DHAVE_READLINE -I/opt/homebrew/opt/readline/include
READLINE_LDFLAGS = -L/opt/homebrew/opt/readline/lib -lreadline

# Directories
SRC_DIR = .
BUILD_DIR = build
CHROOT_DIR = /var/chroot/messenger
CHROOT_BIN_DIR = $(CHROOT_DIR)/bin
CHROOT_LOGS_DIR = $(CHROOT_DIR)/logs
CHROOT_TMP_DIR = $(CHROOT_DIR)/tmp

# Source files
UI_SRC = $(SRC_DIR)/ui.cpp
CRYPTO_SRC = $(SRC_DIR)/crypto.cpp
NETWORK_SRC = $(SRC_DIR)/network.cpp
COMMON_HEADER = $(SRC_DIR)/common.h

# Object files
UI_OBJ = $(BUILD_DIR)/ui.o
CRYPTO_OBJ = $(BUILD_DIR)/crypto.o
NETWORK_OBJ = $(BUILD_DIR)/network.o

# Executables
UI_EXEC = $(BUILD_DIR)/ui
CRYPTO_EXEC = $(BUILD_DIR)/crypto
NETWORK_EXEC = $(BUILD_DIR)/network

# Default target
all: $(UI_EXEC) $(CRYPTO_EXEC) $(NETWORK_EXEC)

# Create build directory
$(BUILD_DIR):
	mkdir -p $(BUILD_DIR)

# Build UI component
$(UI_EXEC): $(UI_OBJ) | $(BUILD_DIR)
	@echo "Building UI component..."
	@if $(CXX) $(CXXFLAGS) $(READLINE_CFLAGS) -o $@ $< $(LDFLAGS) $(READLINE_LDFLAGS) 2>/dev/null; then \
		echo "✓ UI component built with readline support"; \
	else \
		echo "⚠ Building UI component without readline (fallback mode)"; \
		$(CXX) $(CXXFLAGS) -o $@ $< $(LDFLAGS); \
	fi

$(UI_OBJ): $(UI_SRC) $(COMMON_HEADER) | $(BUILD_DIR)
	@echo "Compiling UI component..."
	@if $(CXX) $(CXXFLAGS) $(READLINE_CFLAGS) -c -o $@ $(UI_SRC) 2>/dev/null; then \
		echo "✓ UI component compiled with readline support"; \
	else \
		echo "⚠ Compiling UI component without readline (fallback mode)"; \
		$(CXX) $(CXXFLAGS) -c -o $@ $(UI_SRC); \
	fi

# Build Crypto component
$(CRYPTO_EXEC): $(CRYPTO_OBJ) | $(BUILD_DIR)
	$(CXX) $(CXXFLAGS) -o $@ $< $(LDFLAGS)

$(CRYPTO_OBJ): $(CRYPTO_SRC) $(COMMON_HEADER) | $(BUILD_DIR)
	$(CXX) $(CXXFLAGS) -c -o $@ $(CRYPTO_SRC)

# Build Network component
$(NETWORK_EXEC): $(NETWORK_OBJ) | $(BUILD_DIR)
	$(CXX) $(CXXFLAGS) -o $@ $< $(LDFLAGS)

$(NETWORK_OBJ): $(NETWORK_SRC) $(COMMON_HEADER) | $(BUILD_DIR)
	$(CXX) $(CXXFLAGS) -c -o $@ $(NETWORK_SRC)

# Install to chroot environment
install-chroot: all
	@echo "Installing to chroot environment..."
	sudo mkdir -p $(CHROOT_BIN_DIR)
	sudo mkdir -p $(CHROOT_LOGS_DIR)
	sudo mkdir -p $(CHROOT_TMP_DIR)
	sudo cp $(UI_EXEC) $(CHROOT_BIN_DIR)/
	sudo cp $(CRYPTO_EXEC) $(CHROOT_BIN_DIR)/
	sudo cp $(NETWORK_EXEC) $(CHROOT_BIN_DIR)/
	sudo chown -R messenger:messenger $(CHROOT_DIR) 2>/dev/null || \
		sudo chown -R root:root $(CHROOT_DIR)
	sudo chmod +x $(CHROOT_BIN_DIR)/*
	@echo "Chroot installation complete!"
	@echo "Run 'sudo make setup-chroot-user' to create messenger user"

# Setup messenger user for chroot
setup-chroot-user:
	@echo "Setting up messenger user..."
	sudo useradd -r -s /bin/false messenger 2>/dev/null || echo "User messenger already exists"
	sudo chown -R messenger:messenger $(CHROOT_DIR)
	@echo "Messenger user setup complete!"

# Test individual components
test-crypto: $(CRYPTO_EXEC)
	@echo "Testing crypto component..."
	echo "Hello World" | $(CRYPTO_EXEC) --encrypt | $(CRYPTO_EXEC) --decrypt

test-ui: $(UI_EXEC)
	@echo "Testing UI component (type messages, use /quit to exit)..."
	$(UI_EXEC)

test-network-listen: $(NETWORK_EXEC)
	@echo "Testing network component (listening on port 8080)..."
	$(NETWORK_EXEC) --listen --port 8080

test-network-send: $(NETWORK_EXEC)
	@echo "Testing network component (sending to localhost:8080)..."
	echo "Test message" | $(NETWORK_EXEC) --send --host 127.0.0.1 --port 8080

# Test full pipeline
# Install readline (macOS)
install-readline:
	@echo "Installing readline library..."
	@if command -v brew >/dev/null 2>&1; then \
		brew install readline; \
		echo "✓ Readline installed via Homebrew"; \
	else \
		echo "⚠ Homebrew not found. Please install readline manually:"; \
		echo "  sudo apt-get install libreadline-dev  # Ubuntu/Debian"; \
		echo "  sudo yum install readline-devel       # CentOS/RHEL"; \
		echo "  brew install readline                 # macOS"; \
	fi

test-pipeline: all
	@echo "Testing full pipeline..."
	@echo "Starting receiver in background..."
	$(NETWORK_EXEC) --listen --port 8080 | $(CRYPTO_EXEC) --decrypt | $(UI_EXEC) &
	@sleep 2
	@echo "Starting sender..."
	echo "Hello from sender!" | $(UI_EXEC) | $(CRYPTO_EXEC) --encrypt | $(NETWORK_EXEC) --send --host 127.0.0.1 --port 8080
	@sleep 1
	@pkill -f "network.*listen" 2>/dev/null || true
	@pkill -f "crypto.*decrypt" 2>/dev/null || true
	@pkill -f "ui" 2>/dev/null || true

# Clean build files
clean:
	rm -rf $(BUILD_DIR)
	rm -f *.log logs/*.log

# Clean chroot installation
clean-chroot:
	sudo rm -rf $(CHROOT_DIR)

# Show usage examples
help:
	@echo "CLI Messenger System Build System"
	@echo ""
	@echo "Available targets:"
	@echo "  all              - Build all components"
	@echo "  ui               - Build UI component only"
	@echo "  crypto           - Build Crypto component only"
	@echo "  network          - Build Network component only"
	@echo "  install-chroot   - Install to chroot environment"
	@echo "  setup-chroot-user- Create messenger user for chroot"
	@echo "  install-readline - Install readline library (macOS)"
	@echo "  test-crypto      - Test crypto component"
	@echo "  test-ui          - Test UI component"
	@echo "  test-network-listen - Test network listening"
	@echo "  test-network-send   - Test network sending"
	@echo "  test-pipeline    - Test complete pipeline"
	@echo "  clean            - Clean build files"
	@echo "  clean-chroot     - Clean chroot installation"
	@echo "  help             - Show this help"
	@echo ""
	@echo "Usage examples:"
	@echo "  make all                    # Build everything"
	@echo "  make install-chroot         # Install to chroot"
	@echo "  make test-pipeline          # Test complete system"

# Phony targets
.PHONY: all clean clean-chroot install-chroot setup-chroot-user test-crypto test-ui test-network-listen test-network-send test-pipeline help
