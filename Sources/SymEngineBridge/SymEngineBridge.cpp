#include "SymEngineBridge.h"

#include <symengine/cwrapper.h>
#pragma GCC diagnostic push
#pragma GCC diagnostic ignored "-Wunused-parameter"
#include <symengine/number.h>
#include <symengine/parser.h>
#include <symengine/tribool.h>
#pragma GCC diagnostic pop

#include <cstring>
#include <memory>
#include <mutex>
#include <string>

namespace {
constexpr int output_too_small = -1;
constexpr int invalid_argument = -2;
std::mutex symengine_mutex;

bool valid_variable(const char *text) {
    if (text == nullptr || text[0] == '\0') return false;
    size_t length = 0;
    for (const unsigned char *p = reinterpret_cast<const unsigned char *>(text); *p; ++p) {
        const bool letter = (*p >= 'a' && *p <= 'z') || (*p >= 'A' && *p <= 'Z') || *p == '_';
        const bool digit = *p >= '0' && *p <= '9';
        if ((!letter && !(length > 0 && digit)) || ++length > 128) return false;
    }
    return true;
}

struct BasicStack {
    basic value;

    BasicStack() { basic_new_stack(value); }
    ~BasicStack() { basic_free_stack(value); }
};

struct SetDeleter {
    void operator()(CSetBasic *value) const { setbasic_free(value); }
};
}

extern "C" int papercalc_differentiate(const char *expression, const char *variable,
                                         unsigned int order, char *output, size_t output_capacity) {
    if (output == nullptr || output_capacity == 0) return invalid_argument;
    output[0] = '\0';
    if (expression == nullptr || expression[0] == '\0' || std::strlen(expression) > 8192 ||
        !valid_variable(variable) || order == 0 || order > 16) return invalid_argument;

    std::lock_guard<std::mutex> lock(symengine_mutex);
    BasicStack current;
    BasicStack symbol;
    BasicStack derivative;
    auto status = basic_parse(current.value, expression);
    if (status != SYMENGINE_NO_EXCEPTION) return status;
    status = symbol_set(symbol.value, variable);
    if (status != SYMENGINE_NO_EXCEPTION) return status;
    for (unsigned int step = 0; step < order; ++step) {
        status = basic_diff(derivative.value, current.value, symbol.value);
        if (status != SYMENGINE_NO_EXCEPTION) return status;
        status = basic_assign(current.value, derivative.value);
        if (status != SYMENGINE_NO_EXCEPTION) return status;
    }
    char *text = basic_str(current.value);
    if (text == nullptr) return SYMENGINE_RUNTIME_ERROR;
    const size_t length = std::strlen(text);
    if (length + 1 > output_capacity) {
        basic_str_free(text);
        return output_too_small;
    }
    std::memcpy(output, text, length + 1);
    basic_str_free(text);
    return SYMENGINE_NO_EXCEPTION;
}

extern "C" int papercalc_solve_real_polynomial(const char *expression,
                                                const char *variable,
                                                char *roots,
                                                size_t roots_capacity) {
    if (expression == nullptr || variable == nullptr || roots == nullptr ||
        roots_capacity == 0) {
        return output_too_small;
    }
    roots[0] = '\0';

    std::lock_guard<std::mutex> lock(symengine_mutex);
    BasicStack polynomial;
    BasicStack symbol;
    auto parse_status = basic_parse(polynomial.value, expression);
    if (parse_status != SYMENGINE_NO_EXCEPTION) {
        return parse_status;
    }
    auto symbol_status = symbol_set(symbol.value, variable);
    if (symbol_status != SYMENGINE_NO_EXCEPTION) {
        return symbol_status;
    }

    std::unique_ptr<CSetBasic, SetDeleter> solutions(setbasic_new());
    auto solve_status = basic_solve_poly(solutions.get(), polynomial.value,
                                         symbol.value);
    if (solve_status != SYMENGINE_NO_EXCEPTION) {
        return solve_status;
    }

    std::string result;
    auto solution_count = setbasic_size(solutions.get());
    for (size_t index = 0; index < solution_count; ++index) {
        BasicStack root;
        setbasic_get(solutions.get(), static_cast<int>(index), root.value);
        char *text = basic_str(root.value);
        if (text == nullptr) {
            return SYMENGINE_RUNTIME_ERROR;
        }
        try {
            // Complex values can be nested in products such as I*sqrt(2),
            // so their top-level type alone does not establish realness.
            const auto parsed = SymEngine::parse(text);
            const auto real = SymEngine::is_real(*parsed);
            if (SymEngine::is_false(real)) {
                basic_str_free(text);
                continue;
            }
            if (!SymEngine::is_true(real)) {
                basic_str_free(text);
                return SYMENGINE_RUNTIME_ERROR;
            }
        } catch (...) {
            basic_str_free(text);
            return SYMENGINE_RUNTIME_ERROR;
        }
        if (!result.empty()) {
            result.push_back('\n');
        }
        result.append(text);
        basic_str_free(text);
    }

    if (result.size() + 1 > roots_capacity) {
        return output_too_small;
    }
    std::memcpy(roots, result.c_str(), result.size() + 1);
    return SYMENGINE_NO_EXCEPTION;
}
