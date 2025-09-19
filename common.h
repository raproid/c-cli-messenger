#ifndef COMMON_H
#define COMMON_H

#include <iostream>
#include <string>
#include <chrono>
#include <iomanip>
#include <sstream>
#include <fstream>
#include <mutex>
#include <thread>
#include <vector>
#include <cstring>
#include <cstdlib>
#include <unistd.h>
#include <sys/stat.h>
#include <sys/types.h>

// Message format constants
#define MAX_MESSAGE_LENGTH 1024
#define MAX_USERNAME_LENGTH 64
#define TIMESTAMP_LENGTH 20
#define MESSAGE_DELIMITER '|'

// Logging utilities
class Logger {
private:
    static std::mutex log_mutex;
    static std::ofstream chat_log;
    static std::ofstream sent_log;
    static std::ofstream received_log;
    static bool initialized;

public:
    static void initialize() {
        std::lock_guard<std::mutex> lock(log_mutex);
        if (!initialized) {
            // Create logs directory if it doesn't exist
            mkdir("logs", 0755);
            
            chat_log.open("logs/chat_log.txt", std::ios::app);
            sent_log.open("logs/sent_messages.log", std::ios::app);
            received_log.open("logs/received_messages.log", std::ios::app);
            initialized = true;
        }
    }

    static void logChat(const std::string& message) {
        std::lock_guard<std::mutex> lock(log_mutex);
        if (chat_log.is_open()) {
            chat_log << getCurrentTimestamp() << " " << message << std::endl;
            chat_log.flush();
        }
    }

    static void logSent(const std::string& message) {
        std::lock_guard<std::mutex> lock(log_mutex);
        if (sent_log.is_open()) {
            sent_log << getCurrentTimestamp() << " SENT: " << message << std::endl;
            sent_log.flush();
        }
    }

    static void logReceived(const std::string& message) {
        std::lock_guard<std::mutex> lock(log_mutex);
        if (received_log.is_open()) {
            received_log << getCurrentTimestamp() << " RECV: " << message << std::endl;
            received_log.flush();
        }
    }

    static void debug(const std::string& component, const std::string& message) {
        std::cerr << "[" << component << "] " << message << std::endl;
    }

    static void cleanup() {
        std::lock_guard<std::mutex> lock(log_mutex);
        if (chat_log.is_open()) chat_log.close();
        if (sent_log.is_open()) sent_log.close();
        if (received_log.is_open()) received_log.close();
    }

private:
    static std::string getCurrentTimestamp() {
        auto now = std::chrono::system_clock::now();
        auto time_t = std::chrono::system_clock::to_time_t(now);
        auto ms = std::chrono::duration_cast<std::chrono::milliseconds>(
            now.time_since_epoch()) % 1000;
        
        std::stringstream ss;
        ss << std::put_time(std::localtime(&time_t), "%Y-%m-%d %H:%M:%S");
        ss << '.' << std::setfill('0') << std::setw(3) << ms.count();
        return ss.str();
    }
};

// Static member definitions
std::mutex Logger::log_mutex;
std::ofstream Logger::chat_log;
std::ofstream Logger::sent_log;
std::ofstream Logger::received_log;
bool Logger::initialized = false;

// Utility functions
std::string getCurrentTimeString() {
    auto now = std::chrono::system_clock::now();
    auto time_t = std::chrono::system_clock::to_time_t(now);
    auto ms = std::chrono::duration_cast<std::chrono::milliseconds>(
        now.time_since_epoch()) % 1000;
    
    std::stringstream ss;
    ss << std::put_time(std::localtime(&time_t), "%H:%M:%S");
    ss << '.' << std::setfill('0') << std::setw(3) << ms.count();
    return ss.str();
}

std::string trim(const std::string& str) {
    size_t first = str.find_first_not_of(' ');
    if (first == std::string::npos) return "";
    size_t last = str.find_last_not_of(' ');
    return str.substr(first, (last - first + 1));
}

bool isValidMessage(const std::string& message) {
    return !message.empty() && message.length() <= MAX_MESSAGE_LENGTH;
}

bool isValidUsername(const std::string& username) {
    return !username.empty() && 
           username.length() <= MAX_USERNAME_LENGTH &&
           username.find(MESSAGE_DELIMITER) == std::string::npos;
}

// Message parsing utilities
struct ParsedMessage {
    std::string timestamp;
    std::string username;
    std::string content;
    bool valid;
};

ParsedMessage parseMessage(const std::string& message) {
    ParsedMessage result;
    result.valid = false;
    
    size_t first_delim = message.find(MESSAGE_DELIMITER);
    if (first_delim == std::string::npos) return result;
    
    size_t second_delim = message.find(MESSAGE_DELIMITER, first_delim + 1);
    if (second_delim == std::string::npos) return result;
    
    result.timestamp = message.substr(0, first_delim);
    result.username = message.substr(first_delim + 1, second_delim - first_delim - 1);
    result.content = message.substr(second_delim + 1);
    result.valid = true;
    
    return result;
}

std::string formatMessage(const std::string& timestamp, const std::string& username, const std::string& content) {
    return timestamp + MESSAGE_DELIMITER + username + MESSAGE_DELIMITER + content;
}

#endif // COMMON_H
