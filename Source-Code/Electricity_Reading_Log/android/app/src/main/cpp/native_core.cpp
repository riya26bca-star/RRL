#include <jni.h>

#include <algorithm>
#include <cerrno>
#include <cmath>
#include <cstdint>
#include <cstdio>
#include <cstdlib>
#include <cstring>
#include <ctime>
#include <fstream>
#include <iomanip>
#include <sstream>
#include <stdexcept>
#include <string>
#include <sys/stat.h>
#include <unistd.h>
#include <utility>
#include <vector>

#if defined(_WIN32)
#ifndef NOMINMAX
#define NOMINMAX
#endif
#include <windows.h>
#endif

namespace {

struct Reading {
    long long id;
    long long timestamp;
    double value;
    std::string notes;
};

struct Budget {
    double monthly = 0;
    double rate = 0;
    std::string currency = "$";
};

std::string g_directory;

class UtfChars {
public:
    UtfChars(JNIEnv* env, jstring value) : env_(env), value_(value) {
        if (value_ == nullptr) {
            throw std::invalid_argument("A required text value is missing.");
        }
        chars_ = env_->GetStringChars(value_, nullptr);
        if (chars_ == nullptr) {
            throw std::runtime_error("Could not read text from the app.");
        }
    }

    ~UtfChars() {
        if (chars_ != nullptr) {
            env_->ReleaseStringChars(value_, chars_);
        }
    }

    std::string str() const {
        const jsize length = env_->GetStringLength(value_);
        std::string result;
        for (jsize index = 0; index < length; ++index) {
            std::uint32_t point = chars_[index];
            if (point >= 0xD800 && point <= 0xDBFF && index + 1 < length &&
                chars_[index + 1] >= 0xDC00 && chars_[index + 1] <= 0xDFFF) {
                point = 0x10000 + ((point - 0xD800) << 10) +
                        (chars_[++index] - 0xDC00);
            } else if (point >= 0xD800 && point <= 0xDFFF) {
                point = 0xFFFD;
            }
            if (point <= 0x7F) {
                result.push_back(static_cast<char>(point));
            } else if (point <= 0x7FF) {
                result.push_back(static_cast<char>(0xC0 | (point >> 6)));
                result.push_back(static_cast<char>(0x80 | (point & 0x3F)));
            } else if (point <= 0xFFFF) {
                result.push_back(static_cast<char>(0xE0 | (point >> 12)));
                result.push_back(static_cast<char>(0x80 | ((point >> 6) & 0x3F)));
                result.push_back(static_cast<char>(0x80 | (point & 0x3F)));
            } else {
                result.push_back(static_cast<char>(0xF0 | (point >> 18)));
                result.push_back(static_cast<char>(0x80 | ((point >> 12) & 0x3F)));
                result.push_back(static_cast<char>(0x80 | ((point >> 6) & 0x3F)));
                result.push_back(static_cast<char>(0x80 | (point & 0x3F)));
            }
        }
        return result;
    }

private:
    JNIEnv* env_;
    jstring value_;
    const jchar* chars_ = nullptr;
};

std::string joinPath(const std::string& file) {
    return g_directory + "/" + file;
}

std::string encode(const std::string& value) {
    static const char hex[] = "0123456789ABCDEF";
    std::string result;
    for (unsigned char character : value) {
        if ((character >= 'a' && character <= 'z') ||
            (character >= 'A' && character <= 'Z') ||
            (character >= '0' && character <= '9') ||
            character == '-' || character == '_' || character == '.' ||
            character == '~') {
            result.push_back(static_cast<char>(character));
        } else {
            result.push_back('%');
            result.push_back(hex[character >> 4]);
            result.push_back(hex[character & 0x0F]);
        }
    }
    return result;
}

int hexValue(char value) {
    if (value >= '0' && value <= '9') return value - '0';
    if (value >= 'A' && value <= 'F') return value - 'A' + 10;
    if (value >= 'a' && value <= 'f') return value - 'a' + 10;
    return -1;
}

std::string decode(const std::string& value) {
    std::string result;
    for (std::size_t index = 0; index < value.size(); ++index) {
        if (value[index] != '%') {
            result.push_back(value[index]);
            continue;
        }
        if (index + 2 >= value.size()) {
            throw std::runtime_error("Saved data contains invalid text encoding.");
        }
        const int high = hexValue(value[index + 1]);
        const int low = hexValue(value[index + 2]);
        if (high < 0 || low < 0) {
            throw std::runtime_error("Saved data contains invalid text encoding.");
        }
        result.push_back(static_cast<char>((high << 4) | low));
        index += 2;
    }
    return result;
}

std::vector<std::string> split(const std::string& line, char separator) {
    std::vector<std::string> fields;
    std::size_t start = 0;
    while (true) {
        const std::size_t end = line.find(separator, start);
        fields.push_back(line.substr(start, end == std::string::npos ? end : end - start));
        if (end == std::string::npos) break;
        start = end + 1;
    }
    return fields;
}

double parseDouble(const std::string& value) {
    std::size_t consumed = 0;
    const double parsed = std::stod(value, &consumed);
    if (consumed != value.size() || !std::isfinite(parsed)) {
        throw std::runtime_error("Saved data contains an invalid number.");
    }
    return parsed;
}

long long parseInteger(const std::string& value) {
    std::size_t consumed = 0;
    const long long parsed = std::stoll(value, &consumed);
    if (consumed != value.size()) {
        throw std::runtime_error("Saved data contains an invalid number.");
    }
    return parsed;
}

void atomicWrite(const std::string& path, const std::string& contents) {
    const std::string temporary = path + ".tmp";
    {
        std::ofstream output(temporary, std::ios::binary | std::ios::trunc);
        if (!output) {
            throw std::runtime_error("Could not open local storage for writing.");
        }
        output << contents;
        output.flush();
        if (!output) {
            throw std::runtime_error("Could not save local data.");
        }
    }
#if defined(_WIN32)
    const bool replaced = MoveFileExA(
        temporary.c_str(), path.c_str(),
        MOVEFILE_REPLACE_EXISTING | MOVEFILE_WRITE_THROUGH) != 0;
    const DWORD windowsError = replaced ? ERROR_SUCCESS : GetLastError();
#else
    const bool replaced = std::rename(temporary.c_str(), path.c_str()) == 0;
    const int systemError = replaced ? 0 : errno;
#endif
    if (!replaced) {
        std::remove(temporary.c_str());
#if defined(_WIN32)
        throw std::runtime_error(
            "Could not replace local data. Windows error: " +
            std::to_string(windowsError));
#else
        throw std::runtime_error(
            std::string("Could not replace local data: ") +
            std::strerror(systemError));
#endif
    }
}

std::vector<Reading> loadReadings() {
    const std::string path = joinPath("readings.tsv");
    std::ifstream input(path, std::ios::binary);
    if (!input) {
        struct stat fileInfo {};
        if (stat(path.c_str(), &fileInfo) == 0) {
            throw std::runtime_error("Could not read saved readings.");
        }
        return {};
    }

    std::vector<Reading> readings;
    std::string line;
    while (std::getline(input, line)) {
        if (line.empty()) continue;
        const auto fields = split(line, '|');
        if (fields.size() != 4) {
            throw std::runtime_error("Saved readings are damaged or incomplete.");
        }
        Reading reading{
            parseInteger(fields[0]),
            parseInteger(fields[1]),
            parseDouble(fields[2]),
            decode(fields[3]),
        };
        if (reading.id <= 0 || reading.timestamp <= 0 || reading.value < 0) {
            throw std::runtime_error("Saved readings contain invalid values.");
        }
        readings.push_back(std::move(reading));
    }
    if (!input.eof()) {
        throw std::runtime_error("Could not finish reading saved readings.");
    }
    return readings;
}

void saveReadings(const std::vector<Reading>& readings) {
    std::ostringstream output;
    output << std::setprecision(17);
    for (const Reading& reading : readings) {
        output << reading.id << '|'
               << reading.timestamp << '|'
               << reading.value << '|'
               << encode(reading.notes) << '\n';
    }
    atomicWrite(joinPath("readings.tsv"), output.str());
}

Budget loadBudget() {
    const std::string path = joinPath("budget.tsv");
    std::ifstream input(path, std::ios::binary);
    if (!input) {
        struct stat fileInfo {};
        if (stat(path.c_str(), &fileInfo) == 0) {
            throw std::runtime_error("Could not read saved budget settings.");
        }
        return {};
    }
    std::string line;
    if (!std::getline(input, line)) {
        throw std::runtime_error("Saved budget settings are incomplete.");
    }
    const auto fields = split(line, '|');
    if (fields.size() != 3) {
        throw std::runtime_error("Saved budget settings are invalid.");
    }
    Budget budget{parseDouble(fields[0]), parseDouble(fields[1]), decode(fields[2])};
    if (budget.monthly < 0 || budget.rate < 0 || budget.currency.empty()) {
        throw std::runtime_error("Saved budget settings contain invalid values.");
    }
    return budget;
}

void saveBudget(const Budget& budget) {
    std::ostringstream output;
    output << std::setprecision(17) << budget.monthly << '|'
           << budget.rate << '|' << encode(budget.currency) << '\n';
    atomicWrite(joinPath("budget.tsv"), output.str());
}

bool readingOrder(const Reading& left, const Reading& right) {
    if (left.timestamp != right.timestamp) return left.timestamp < right.timestamp;
    return left.id < right.id;
}

std::vector<Reading> chronological(std::vector<Reading> readings) {
    std::sort(readings.begin(), readings.end(), readingOrder);
    return readings;
}

std::string number(double value) {
    std::ostringstream output;
    output << std::setprecision(17) << value;
    return output.str();
}

void throwJava(JNIEnv* env, const char* className, const char* message) {
    jclass exception = env->FindClass(className);
    if (exception != nullptr) env->ThrowNew(exception, message);
}

jstring toJavaString(JNIEnv* env, const std::string& value) {
    return env->NewStringUTF(value.c_str());
}

}  // namespace

extern "C" JNIEXPORT jboolean JNICALL
Java_com_example_electricity_1reading_1log_NativeStore_initializeNative(
    JNIEnv* env, jobject, jstring directory) {
    try {
        g_directory = UtfChars(env, directory).str();
        struct stat directoryInfo {};
        if (stat(g_directory.c_str(), &directoryInfo) != 0 ||
            !S_ISDIR(directoryInfo.st_mode)) {
            throw std::runtime_error("The app's private storage directory is unavailable.");
        }
        if (access(joinPath("readings.tsv").c_str(), F_OK) != 0 &&
            errno == ENOENT) {
            saveReadings({});
        }
        if (access(joinPath("budget.tsv").c_str(), F_OK) != 0 &&
            errno == ENOENT) {
            saveBudget({});
        }
        loadReadings();
        loadBudget();
        return JNI_TRUE;
    } catch (const std::exception& error) {
        throwJava(env, "java/lang/IllegalStateException", error.what());
        return JNI_FALSE;
    }
}

extern "C" JNIEXPORT jstring JNICALL
Java_com_example_electricity_1reading_1log_NativeStore_nativeReadings(
    JNIEnv* env, jobject) {
    try {
        auto readings = loadReadings();
        std::sort(readings.begin(), readings.end(), [](const Reading& left, const Reading& right) {
            if (left.timestamp != right.timestamp) return left.timestamp > right.timestamp;
            return left.id > right.id;
        });
        std::ostringstream output;
        output << std::setprecision(17);
        for (const Reading& reading : readings) {
            output << reading.id << '|'
                   << reading.value << '|'
                   << reading.timestamp << '|'
                   << encode(reading.notes) << '\n';
        }
        return toJavaString(env, output.str());
    } catch (const std::exception& error) {
        throwJava(env, "java/lang/IllegalStateException", error.what());
        return nullptr;
    }
}

extern "C" JNIEXPORT jstring JNICALL
Java_com_example_electricity_1reading_1log_NativeStore_nativeSummary(
    JNIEnv* env, jobject, jint year, jint month) {
    try {
        if (year < 1 || month < 1 || month > 12) {
            throw std::invalid_argument("The requested summary month is invalid.");
        }
        const auto readings = chronological(loadReadings());
        const Budget budget = loadBudget();
        double totalUsage = 0;
        double monthUsage = 0;
        for (std::size_t index = 1; index < readings.size(); ++index) {
            const Reading& previous = readings[index - 1];
            const Reading& current = readings[index];
            const double delta = current.value - previous.value;
            if (delta <= 0) continue;
            totalUsage += delta;
            const std::time_t currentTime =
                static_cast<std::time_t>(current.timestamp / 1000);
            std::tm localTime {};
#if defined(_WIN32)
            if (localtime_s(&localTime, &currentTime) != 0) {
#else
            if (localtime_r(&currentTime, &localTime) == nullptr) {
#endif
                throw std::runtime_error("Could not calculate reading dates.");
            }
            if (localTime.tm_year + 1900 == year && localTime.tm_mon + 1 == month) {
                monthUsage += delta;
            }
        }
        const double spending = monthUsage * budget.rate;
        const double remaining = budget.monthly - spending;
        const double utilization = budget.monthly > 0
            ? spending / budget.monthly * 100
            : 0;
        const char* status = "not_configured";
        if (budget.monthly > 0 && budget.rate > 0) {
            status = spending > budget.monthly
                ? "exceeded"
                : (utilization >= 80 ? "warning" : "normal");
        }
        std::ostringstream output;
        output << readings.size() << '|'
               << number(readings.empty() ? 0 : readings.back().value) << '|'
               << number(totalUsage) << '|'
               << number(monthUsage) << '|'
               << number(budget.monthly) << '|'
               << number(budget.rate) << '|'
               << number(spending) << '|'
               << number(remaining) << '|'
               << number(utilization) << '|'
               << encode(budget.currency) << '|'
               << status;
        return toJavaString(env, output.str());
    } catch (const std::exception& error) {
        throwJava(env, "java/lang/IllegalStateException", error.what());
        return nullptr;
    }
}

extern "C" JNIEXPORT jlong JNICALL
Java_com_example_electricity_1reading_1log_NativeStore_nativeAddReading(
    JNIEnv* env, jobject, jdouble value, jlong timestamp, jstring notes) {
    try {
        if (!std::isfinite(value) || value < 0 || timestamp <= 0) {
            throw std::invalid_argument("Enter a valid non-negative reading and date.");
        }
        auto readings = loadReadings();
        long long nextId = 1;
        for (const Reading& reading : readings) {
            nextId = std::max(nextId, reading.id + 1);
        }
        readings.push_back(Reading{nextId, timestamp, value, UtfChars(env, notes).str()});
        saveReadings(readings);
        return static_cast<jlong>(nextId);
    } catch (const std::exception& error) {
        throwJava(env, "java/lang/IllegalStateException", error.what());
        return 0;
    }
}

extern "C" JNIEXPORT jboolean JNICALL
Java_com_example_electricity_1reading_1log_NativeStore_nativeUpdateReading(
    JNIEnv* env, jobject, jlong id, jdouble value, jlong timestamp, jstring notes) {
    try {
        if (id <= 0 || !std::isfinite(value) || value < 0 || timestamp <= 0) {
            throw std::invalid_argument("Enter a valid non-negative reading and date.");
        }
        auto readings = loadReadings();
        const auto reading = std::find_if(readings.begin(), readings.end(),
            [id](const Reading& item) { return item.id == id; });
        if (reading == readings.end()) return JNI_FALSE;
        reading->value = value;
        reading->timestamp = timestamp;
        reading->notes = UtfChars(env, notes).str();
        saveReadings(readings);
        return JNI_TRUE;
    } catch (const std::exception& error) {
        throwJava(env, "java/lang/IllegalStateException", error.what());
        return JNI_FALSE;
    }
}

extern "C" JNIEXPORT jboolean JNICALL
Java_com_example_electricity_1reading_1log_NativeStore_nativeDeleteReading(
    JNIEnv* env, jobject, jlong id) {
    try {
        auto readings = loadReadings();
        const auto reading = std::find_if(readings.begin(), readings.end(),
            [id](const Reading& item) { return item.id == id; });
        if (reading == readings.end()) return JNI_FALSE;
        readings.erase(reading);
        saveReadings(readings);
        return JNI_TRUE;
    } catch (const std::exception& error) {
        throwJava(env, "java/lang/IllegalStateException", error.what());
        return JNI_FALSE;
    }
}

extern "C" JNIEXPORT void JNICALL
Java_com_example_electricity_1reading_1log_NativeStore_nativeSaveBudget(
    JNIEnv* env, jobject, jdouble monthly, jdouble rate, jstring currency) {
    try {
        if (!std::isfinite(monthly) || monthly <= 0 ||
            !std::isfinite(rate) || rate <= 0) {
            throw std::invalid_argument("Budget and electricity rate must be greater than zero.");
        }
        const std::string symbol = UtfChars(env, currency).str();
        if (symbol != "$" && symbol != "₹" && symbol != "€" &&
            symbol != "£" && symbol != "¥") {
            throw std::invalid_argument("Choose a supported currency symbol.");
        }
        saveBudget(Budget{monthly, rate, symbol});
    } catch (const std::exception& error) {
        throwJava(env, "java/lang/IllegalStateException", error.what());
    }
}
