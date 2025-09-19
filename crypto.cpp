#include "common.h"
#include <openssl/evp.h>
#include <openssl/rand.h>
#include <openssl/err.h>
#include <iomanip>
#include <sstream>

class CryptoManager {
private:
    static const int AES_KEY_LENGTH = 32; // 256 bits
    static const int AES_IV_LENGTH = 16;  // 128 bits
    static const int AES_BLOCK_SIZE = 16;
    
    unsigned char key[AES_KEY_LENGTH];
    bool encrypt_mode;
    
    void initializeOpenSSL() {
        OpenSSL_add_all_algorithms();
        ERR_load_crypto_strings();
    }
    
    void cleanupOpenSSL() {
        EVP_cleanup();
        ERR_free_strings();
    }
    
    void generateKey() {
        // Try to get key from environment variable first
        const char* env_key = std::getenv("MESSENGER_KEY");
        if (env_key && strlen(env_key) == AES_KEY_LENGTH * 2) {
            // Convert hex string to bytes
            for (int i = 0; i < AES_KEY_LENGTH; i++) {
                std::string byte_str = std::string(env_key + i*2, 2);
                key[i] = static_cast<unsigned char>(std::stoi(byte_str, nullptr, 16));
            }
            Logger::debug("CRYPTO", "Using key from environment variable");
        } else {
            // Generate a default key (in production, this should be more secure)
            const char* default_key_hex = "0123456789abcdef0123456789abcdef0123456789abcdef0123456789abcdef";
            for (int i = 0; i < AES_KEY_LENGTH; i++) {
                std::string byte_str = std::string(default_key_hex + i*2, 2);
                key[i] = static_cast<unsigned char>(std::stoi(byte_str, nullptr, 16));
            }
            Logger::debug("CRYPTO", "Using default key (not secure for production)");
        }
    }
    
    std::string bytesToHex(const unsigned char* bytes, int length) {
        std::stringstream ss;
        for (int i = 0; i < length; i++) {
            ss << std::hex << std::setw(2) << std::setfill('0') << static_cast<int>(bytes[i]);
        }
        return ss.str();
    }
    
    void hexToBytes(const std::string& hex, unsigned char* bytes, int length) {
        for (int i = 0; i < length; i++) {
            std::string byte_str = hex.substr(i * 2, 2);
            bytes[i] = static_cast<unsigned char>(std::stoi(byte_str, nullptr, 16));
        }
    }

public:
    CryptoManager(bool encrypt) : encrypt_mode(encrypt) {
        initializeOpenSSL();
        generateKey();
        Logger::debug("CRYPTO", "Crypto component initialized in " + 
                     std::string(encrypt_mode ? "encrypt" : "decrypt") + " mode");
    }
    
    ~CryptoManager() {
        cleanupOpenSSL();
    }
    
    std::string encrypt(const std::string& plaintext) {
        EVP_CIPHER_CTX* ctx = EVP_CIPHER_CTX_new();
        if (!ctx) {
            Logger::debug("CRYPTO", "Failed to create cipher context");
            return "";
        }
        
        if (EVP_EncryptInit_ex(ctx, EVP_aes_256_cbc(), NULL, key, NULL) != 1) {
            Logger::debug("CRYPTO", "Failed to initialize encryption");
            EVP_CIPHER_CTX_free(ctx);
            return "";
        }
        
        // Generate random IV
        unsigned char iv[AES_IV_LENGTH];
        if (RAND_bytes(iv, AES_IV_LENGTH) != 1) {
            Logger::debug("CRYPTO", "Failed to generate random IV");
            EVP_CIPHER_CTX_free(ctx);
            return "";
        }
        
        // Set IV
        if (EVP_EncryptInit_ex(ctx, NULL, NULL, NULL, iv) != 1) {
            Logger::debug("CRYPTO", "Failed to set IV");
            EVP_CIPHER_CTX_free(ctx);
            return "";
        }
        
        // Encrypt
        std::vector<unsigned char> ciphertext(plaintext.length() + AES_BLOCK_SIZE);
        int len;
        int ciphertext_len;
        
        if (EVP_EncryptUpdate(ctx, ciphertext.data(), &len, 
                             reinterpret_cast<const unsigned char*>(plaintext.c_str()), 
                             plaintext.length()) != 1) {
            Logger::debug("CRYPTO", "Failed to encrypt data");
            EVP_CIPHER_CTX_free(ctx);
            return "";
        }
        ciphertext_len = len;
        
        if (EVP_EncryptFinal_ex(ctx, ciphertext.data() + len, &len) != 1) {
            Logger::debug("CRYPTO", "Failed to finalize encryption");
            EVP_CIPHER_CTX_free(ctx);
            return "";
        }
        ciphertext_len += len;
        
        EVP_CIPHER_CTX_free(ctx);
        
        // Combine IV and ciphertext
        std::string result;
        result += bytesToHex(iv, AES_IV_LENGTH);
        result += bytesToHex(ciphertext.data(), ciphertext_len);
        
        Logger::debug("CRYPTO", "Encrypted " + std::to_string(plaintext.length()) + 
                     " bytes to " + std::to_string(result.length()) + " hex characters");
        
        return result;
    }
    
    std::string decrypt(const std::string& encrypted_hex) {
        if (encrypted_hex.length() < AES_IV_LENGTH * 2) {
            Logger::debug("CRYPTO", "Invalid encrypted data length");
            return "";
        }
        
        // Extract IV and ciphertext
        std::string iv_hex = encrypted_hex.substr(0, AES_IV_LENGTH * 2);
        std::string ciphertext_hex = encrypted_hex.substr(AES_IV_LENGTH * 2);
        
        unsigned char iv[AES_IV_LENGTH];
        hexToBytes(iv_hex, iv, AES_IV_LENGTH);
        
        std::vector<unsigned char> ciphertext(ciphertext_hex.length() / 2);
        hexToBytes(ciphertext_hex, ciphertext.data(), ciphertext.size());
        
        EVP_CIPHER_CTX* ctx = EVP_CIPHER_CTX_new();
        if (!ctx) {
            Logger::debug("CRYPTO", "Failed to create cipher context");
            return "";
        }
        
        if (EVP_DecryptInit_ex(ctx, EVP_aes_256_cbc(), NULL, key, iv) != 1) {
            Logger::debug("CRYPTO", "Failed to initialize decryption");
            EVP_CIPHER_CTX_free(ctx);
            return "";
        }
        
        // Decrypt
        std::vector<unsigned char> plaintext(ciphertext.size() + AES_BLOCK_SIZE);
        int len;
        int plaintext_len;
        
        if (EVP_DecryptUpdate(ctx, plaintext.data(), &len, 
                             ciphertext.data(), ciphertext.size()) != 1) {
            Logger::debug("CRYPTO", "Failed to decrypt data");
            EVP_CIPHER_CTX_free(ctx);
            return "";
        }
        plaintext_len = len;
        
        if (EVP_DecryptFinal_ex(ctx, plaintext.data() + len, &len) != 1) {
            Logger::debug("CRYPTO", "Failed to finalize decryption");
            EVP_CIPHER_CTX_free(ctx);
            return "";
        }
        plaintext_len += len;
        
        EVP_CIPHER_CTX_free(ctx);
        
        std::string result(reinterpret_cast<char*>(plaintext.data()), plaintext_len);
        
        Logger::debug("CRYPTO", "Decrypted " + std::to_string(encrypted_hex.length()) + 
                     " hex characters to " + std::to_string(result.length()) + " bytes");
        
        return result;
    }
    
    void processStream() {
        std::string line;
        while (std::getline(std::cin, line)) {
            line = trim(line);
            if (line.empty()) continue;
            
            std::string result;
            if (encrypt_mode) {
                result = encrypt(line);
                if (result.empty()) {
                    Logger::debug("CRYPTO", "Encryption failed for input: " + line);
                    continue;
                }
            } else {
                result = decrypt(line);
                if (result.empty()) {
                    Logger::debug("CRYPTO", "Decryption failed for input: " + line);
                    continue;
                }
            }
            
            std::cout << result << std::endl;
            std::cout.flush();
        }
    }
};

void printUsage(const char* program_name) {
    std::cerr << "Usage: " << program_name << " [--encrypt|--decrypt]" << std::endl;
    std::cerr << "  --encrypt  : Encrypt input from stdin and output to stdout" << std::endl;
    std::cerr << "  --decrypt  : Decrypt input from stdin and output to stdout" << std::endl;
    std::cerr << std::endl;
    std::cerr << "Environment variables:" << std::endl;
    std::cerr << "  MESSENGER_KEY : 64-character hex string for AES-256 key" << std::endl;
    std::cerr << "                  (default: uses hardcoded key - not secure)" << std::endl;
}

int main(int argc, char* argv[]) {
    if (argc != 2) {
        printUsage(argv[0]);
        return 1;
    }
    
    bool encrypt_mode = false;
    std::string mode = argv[1];
    
    if (mode == "--encrypt") {
        encrypt_mode = true;
    } else if (mode == "--decrypt") {
        encrypt_mode = false;
    } else {
        std::cerr << "Error: Invalid mode '" << mode << "'" << std::endl;
        printUsage(argv[0]);
        return 1;
    }
    
    try {
        Logger::initialize();
        CryptoManager crypto(encrypt_mode);
        Logger::debug("CRYPTO", "Starting crypto component");
        crypto.processStream();
    } catch (const std::exception& e) {
        Logger::debug("CRYPTO", "Exception in main: " + std::string(e.what()));
        std::cerr << "Error: " << e.what() << std::endl;
        return 1;
    }
    
    Logger::debug("CRYPTO", "Crypto component finished");
    return 0;
}
