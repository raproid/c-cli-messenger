#include "common.h"
#include <atomic>
#include <signal.h>
#include <cstring>
#include <readline/readline.h>
#include <readline/history.h>

class UIController {
private:
    std::atomic<bool> running;
    std::string username;
    std::thread input_thread;
    std::thread output_thread;
    bool readline_available;

public:
    UIController() : running(true), readline_available(false) {
        Logger::initialize();
        Logger::debug("UI", "UI Component initialized");
        
        // Check if readline is available
#ifdef HAVE_READLINE
        readline_available = true;
        // Configure readline
        rl_readline_name = "messenger";
        rl_attempted_completion_function = commandCompletion;
        Logger::debug("UI", "Readline library available - enhanced line editing enabled");
#else
        readline_available = false;
        Logger::debug("UI", "Readline library not available - using basic input");
#endif
        
        // Get username from environment or prompt
        const char* env_user = std::getenv("MESSENGER_USER");
        if (env_user && isValidUsername(env_user)) {
            username = env_user;
        } else {
            // Check if stdin is a terminal (not piped)
            if (isatty(STDIN_FILENO)) {
                std::cout << "Enter your username: ";
                std::getline(std::cin, username);
            } else {
                // If stdin is piped, use default username
                username = "Anonymous";
            }
            if (!isValidUsername(username)) {
                std::cerr << "Invalid username. Using 'Anonymous'" << std::endl;
                username = "Anonymous";
            }
        }
        
        Logger::debug("UI", "Username set to: " + username);
        std::cout << "Welcome, " << username << "! Type /help for commands." << std::endl;
    }

    ~UIController() {
        stop();
        Logger::cleanup();
    }

    void start() {
        // Start input thread (read from stdin and send to stdout)
        input_thread = std::thread(&UIController::inputLoop, this);
        
        // Start output thread (read from stdin and display to user)
        output_thread = std::thread(&UIController::outputLoop, this);
        
        // Wait for threads to finish
        if (input_thread.joinable()) input_thread.join();
        if (output_thread.joinable()) output_thread.join();
    }

    void stop() {
        running = false;
        Logger::debug("UI", "Stopping UI component");
    }

private:
    // Command completion function for readline
    static char** commandCompletion(const char* text, int start, int end) {
        char** matches = nullptr;
        static const char* commands[] = {
            "/help", "/quit", "/exit", "/status", nullptr
        };
        
        if (start == 0) {
            matches = rl_completion_matches(text, commandGenerator);
        }
        
        return matches;
    }
    
    static char* commandGenerator(const char* text, int state) {
        static int list_index, len;
        static const char* commands[] = {
            "/help", "/quit", "/exit", "/status", nullptr
        };
        
        if (!state) {
            list_index = 0;
            len = strlen(text);
        }
        
        while (commands[list_index]) {
            if (strncmp(commands[list_index], text, len) == 0) {
                return strdup(commands[list_index++]);
            }
            list_index++;
        }
        
        return nullptr;
    }
    
    std::string readUserInput() {
        if (readline_available) {
            char* line = readline(">>> ");
            if (line) {
                std::string input(line);
                free(line);
                
                // Add to history if not empty
                if (!input.empty()) {
                    add_history(input.c_str());
                }
                
                return input;
            }
            return "";
        } else {
            // Fallback to basic input
            std::cout << ">>> ";
            std::cout.flush();
            std::string line;
            std::getline(std::cin, line);
            return line;
        }
    }
    
    void inputLoop() {
        std::string line;
        while (running) {
            line = readUserInput();
            if (!running) break;
            
            line = trim(line);
            if (line.empty()) continue;
            
            // Handle commands
            if (line[0] == '/') {
                if (handleCommand(line)) {
                    continue;
                }
            }
            
            // Validate message
            if (!isValidMessage(line)) {
                std::cerr << "Message too long (max " << MAX_MESSAGE_LENGTH << " characters)" << std::endl;
                continue;
            }
            
            // Format message with timestamp and username
            std::string timestamp = getCurrentTimeString();
            std::string formatted_message = formatMessage(timestamp, username, line);
            
            // Log the message
            Logger::logChat("[" + timestamp + "] " + username + ": " + line);
            Logger::logSent(line);
            
            // Send to stdout (next component in pipeline)
            std::cout << formatted_message << std::endl;
            std::cout.flush();
            
            Logger::debug("UI", "Sent message: " + line);
        }
        
        Logger::debug("UI", "Input loop ended");
    }

    void outputLoop() {
        std::string line;
        while (running && std::getline(std::cin, line)) {
            if (!running) break;
            
            line = trim(line);
            if (line.empty()) continue;
            
            // Parse incoming message
            ParsedMessage parsed = parseMessage(line);
            if (!parsed.valid) {
                Logger::debug("UI", "Invalid message format received: " + line);
                continue;
            }
            
            // Display message to user
            std::cout << "[" << parsed.timestamp << "] " << parsed.username << ": " << parsed.content << std::endl;
            
            // Log received message
            Logger::logChat("[" + parsed.timestamp + "] " + parsed.username + ": " + parsed.content);
            Logger::logReceived(parsed.content);
            
            Logger::debug("UI", "Received message from " + parsed.username + ": " + parsed.content);
        }
        
        Logger::debug("UI", "Output loop ended");
    }

    bool handleCommand(const std::string& command) {
        if (command == "/quit" || command == "/exit") {
            std::cout << "Goodbye!" << std::endl;
            Logger::logChat("User quit the application");
            running = false;
            return true;
        }
        else if (command == "/help") {
            std::cout << "Available commands:" << std::endl;
            std::cout << "  /help  - Show this help message" << std::endl;
            std::cout << "  /quit  - Exit the application" << std::endl;
            std::cout << "  /exit  - Exit the application" << std::endl;
            return true;
        }
        else if (command == "/status") {
            std::cout << "Status: Connected as " << username << std::endl;
            return true;
        }
        else {
            std::cout << "Unknown command: " << command << std::endl;
            std::cout << "Type /help for available commands" << std::endl;
            return true;
        }
    }
};

// Signal handler for graceful shutdown
UIController* g_ui_controller = nullptr;

void signalHandler(int signal) {
    if (g_ui_controller) {
        Logger::debug("UI", "Received signal " + std::to_string(signal) + ", shutting down gracefully");
        g_ui_controller->stop();
    }
    exit(0);
}

int main() {
    // Set up signal handlers
    signal(SIGINT, signalHandler);
    signal(SIGTERM, signalHandler);
    
    try {
        UIController ui;
        g_ui_controller = &ui;
        
        Logger::debug("UI", "Starting UI component");
        ui.start();
        
    } catch (const std::exception& e) {
        Logger::debug("UI", "Exception in main: " + std::string(e.what()));
        std::cerr << "Error: " << e.what() << std::endl;
        return 1;
    }
    
    Logger::debug("UI", "UI component finished");
    return 0;
}
