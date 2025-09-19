#include "common.h"
#include <sys/socket.h>
#include <netinet/in.h>
#include <arpa/inet.h>
#include <netdb.h>
#include <fcntl.h>
#include <poll.h>
#include <signal.h>

class NetworkManager {
private:
    static const int MAX_CONNECTIONS = 10;
    static const int BUFFER_SIZE = 4096;
    static const int TIMEOUT_MS = 5000;
    
    bool is_listening;
    bool is_sending;
    std::string host;
    int port;
    int server_socket;
    int client_socket;
    std::atomic<bool> running;
    std::vector<std::thread> connection_threads;
    
    void setSocketNonBlocking(int sock) {
        int flags = fcntl(sock, F_GETFL, 0);
        if (flags < 0) {
            Logger::debug("NETWORK", "Failed to get socket flags");
            return;
        }
        if (fcntl(sock, F_SETFL, flags | O_NONBLOCK) < 0) {
            Logger::debug("NETWORK", "Failed to set socket non-blocking");
        }
    }
    
    bool createServerSocket() {
        server_socket = socket(AF_INET, SOCK_STREAM, 0);
        if (server_socket < 0) {
            Logger::debug("NETWORK", "Failed to create server socket");
            return false;
        }
        
        // Allow address reuse
        int opt = 1;
        if (setsockopt(server_socket, SOL_SOCKET, SO_REUSEADDR, &opt, sizeof(opt)) < 0) {
            Logger::debug("NETWORK", "Failed to set socket options");
            close(server_socket);
            return false;
        }
        
        struct sockaddr_in server_addr;
        server_addr.sin_family = AF_INET;
        server_addr.sin_addr.s_addr = INADDR_ANY;
        server_addr.sin_port = htons(port);
        
        if (bind(server_socket, (struct sockaddr*)&server_addr, sizeof(server_addr)) < 0) {
            Logger::debug("NETWORK", "Failed to bind to port " + std::to_string(port));
            close(server_socket);
            return false;
        }
        
        if (listen(server_socket, MAX_CONNECTIONS) < 0) {
            Logger::debug("NETWORK", "Failed to listen on socket");
            close(server_socket);
            return false;
        }
        
        Logger::debug("NETWORK", "Server socket created and listening on port " + std::to_string(port));
        return true;
    }
    
    bool createClientSocket() {
        client_socket = socket(AF_INET, SOCK_STREAM, 0);
        if (client_socket < 0) {
            Logger::debug("NETWORK", "Failed to create client socket");
            return false;
        }
        
        struct sockaddr_in server_addr;
        server_addr.sin_family = AF_INET;
        server_addr.sin_port = htons(port);
        
        // Resolve hostname
        struct hostent* he = gethostbyname(host.c_str());
        if (he == nullptr) {
            Logger::debug("NETWORK", "Failed to resolve hostname: " + host);
            close(client_socket);
            return false;
        }
        
        memcpy(&server_addr.sin_addr, he->h_addr_list[0], he->h_length);
        
        if (connect(client_socket, (struct sockaddr*)&server_addr, sizeof(server_addr)) < 0) {
            Logger::debug("NETWORK", "Failed to connect to " + host + ":" + std::to_string(port));
            close(client_socket);
            return false;
        }
        
        Logger::debug("NETWORK", "Connected to " + host + ":" + std::to_string(port));
        return true;
    }
    
    void handleClientConnection(int client_sock) {
        char buffer[BUFFER_SIZE];
        std::string message_buffer;
        
        Logger::debug("NETWORK", "Handling client connection");
        
        while (running) {
            ssize_t bytes_received = recv(client_sock, buffer, sizeof(buffer) - 1, 0);
            
            if (bytes_received > 0) {
                buffer[bytes_received] = '\0';
                message_buffer += std::string(buffer);
                
                // Process complete messages (assuming newline-delimited)
                size_t pos = 0;
                while ((pos = message_buffer.find('\n')) != std::string::npos) {
                    std::string message = message_buffer.substr(0, pos);
                    message_buffer = message_buffer.substr(pos + 1);
                    
                    if (!message.empty()) {
                        std::cout << message << std::endl;
                        std::cout.flush();
                        Logger::debug("NETWORK", "Received message: " + message);
                    }
                }
            } else if (bytes_received == 0) {
                Logger::debug("NETWORK", "Client disconnected");
                break;
            } else {
                if (errno == EAGAIN || errno == EWOULDBLOCK) {
                    // No data available, continue
                    std::this_thread::sleep_for(std::chrono::milliseconds(10));
                    continue;
                } else {
                    Logger::debug("NETWORK", "Error receiving data: " + std::string(strerror(errno)));
                    break;
                }
            }
        }
        
        close(client_sock);
    }

public:
    NetworkManager() : is_listening(false), is_sending(false), port(0), 
                      server_socket(-1), client_socket(-1), running(false) {
        Logger::initialize();
    }
    
    ~NetworkManager() {
        stop();
        if (server_socket >= 0) close(server_socket);
        if (client_socket >= 0) close(client_socket);
    }
    
    bool startListening(int listen_port) {
        port = listen_port;
        is_listening = true;
        running = true;
        
        if (!createServerSocket()) {
            return false;
        }
        
        Logger::debug("NETWORK", "Starting to listen for connections");
        
        while (running) {
            struct sockaddr_in client_addr;
            socklen_t client_len = sizeof(client_addr);
            
            int client_sock = accept(server_socket, (struct sockaddr*)&client_addr, &client_len);
            if (client_sock < 0) {
                if (errno == EAGAIN || errno == EWOULDBLOCK) {
                    std::this_thread::sleep_for(std::chrono::milliseconds(10));
                    continue;
                } else {
                    Logger::debug("NETWORK", "Failed to accept connection: " + std::string(strerror(errno)));
                    break;
                }
            }
            
            Logger::debug("NETWORK", "New connection accepted");
            
            // Handle each connection in a separate thread
            connection_threads.emplace_back(&NetworkManager::handleClientConnection, this, client_sock);
        }
        
        return true;
    }
    
    bool startSending(const std::string& target_host, int target_port) {
        host = target_host;
        port = target_port;
        is_sending = true;
        running = true;
        
        if (!createClientSocket()) {
            return false;
        }
        
        Logger::debug("NETWORK", "Starting to send messages");
        
        // Read from stdin and send to socket
        std::string line;
        while (running && std::getline(std::cin, line)) {
            if (!running) break;
            
            line = trim(line);
            if (line.empty()) continue;
            
            line += '\n'; // Add newline for message delimiter
            
            ssize_t bytes_sent = send(client_socket, line.c_str(), line.length(), 0);
            if (bytes_sent < 0) {
                Logger::debug("NETWORK", "Failed to send message: " + std::string(strerror(errno)));
                break;
            }
            
            Logger::debug("NETWORK", "Sent message: " + line.substr(0, line.length() - 1));
        }
        
        return true;
    }
    
    void stop() {
        running = false;
        Logger::debug("NETWORK", "Stopping network component");
        
        // Wait for all threads to finish
        for (auto& thread : connection_threads) {
            if (thread.joinable()) {
                thread.join();
            }
        }
        connection_threads.clear();
    }
};

void printUsage(const char* program_name) {
    std::cerr << "Usage:" << std::endl;
    std::cerr << "  " << program_name << " --listen --port <port>" << std::endl;
    std::cerr << "  " << program_name << " --send --host <host> --port <port>" << std::endl;
    std::cerr << std::endl;
    std::cerr << "Options:" << std::endl;
    std::cerr << "  --listen        : Listen for incoming connections" << std::endl;
    std::cerr << "  --send          : Send messages to a remote host" << std::endl;
    std::cerr << "  --host <host>   : Target hostname or IP address" << std::endl;
    std::cerr << "  --port <port>   : Port number" << std::endl;
}

int main(int argc, char* argv[]) {
    if (argc < 3) {
        printUsage(argv[0]);
        return 1;
    }
    
    std::string mode;
    std::string host;
    int port = 0;
    
    // Parse command line arguments
    for (int i = 1; i < argc; i++) {
        std::string arg = argv[i];
        
        if (arg == "--listen") {
            mode = "listen";
        } else if (arg == "--send") {
            mode = "send";
        } else if (arg == "--host" && i + 1 < argc) {
            host = argv[++i];
        } else if (arg == "--port" && i + 1 < argc) {
            port = std::stoi(argv[++i]);
        }
    }
    
    if (mode.empty() || port <= 0) {
        std::cerr << "Error: Invalid arguments" << std::endl;
        printUsage(argv[0]);
        return 1;
    }
    
    if (mode == "send" && host.empty()) {
        std::cerr << "Error: Host required for send mode" << std::endl;
        printUsage(argv[0]);
        return 1;
    }
    
    try {
        NetworkManager network;
        Logger::debug("NETWORK", "Starting network component in " + mode + " mode");
        
        bool success = false;
        if (mode == "listen") {
            success = network.startListening(port);
        } else if (mode == "send") {
            success = network.startSending(host, port);
        }
        
        if (!success) {
            Logger::debug("NETWORK", "Network operation failed");
            return 1;
        }
        
    } catch (const std::exception& e) {
        Logger::debug("NETWORK", "Exception in main: " + std::string(e.what()));
        std::cerr << "Error: " << e.what() << std::endl;
        return 1;
    }
    
    Logger::debug("NETWORK", "Network component finished");
    return 0;
}
