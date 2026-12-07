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

struct MapDeleter {
    void operator()(CMapBasicBasic *value) const { mapbasicbasic_free(value); }
};

// SymEngine's general cubic solver can return an unevaluated realness test.
// Factor only a proven rational cubic with an exactly verified bounded root;
// the remaining quadratic is solved by the same kernel before publishing.
bool solve_bounded_rational_root_cubic(const basic polynomial, const basic symbol, CSetBasic *solutions) {
    BasicStack zero, current, next, at_zero, divisor, coefficients[4];
    if (integer_set_si(zero.value, 0) != SYMENGINE_NO_EXCEPTION ||
        basic_assign(current.value, polynomial) != SYMENGINE_NO_EXCEPTION) return false;
    std::unique_ptr<CMapBasicBasic, MapDeleter> substitutions(mapbasicbasic_new());
    if (!substitutions) return false;
    mapbasicbasic_insert(substitutions.get(), symbol, zero.value);
    const long factorial[] = {1, 1, 2, 6};
    for (int i = 0; i < 4; ++i) {
        if (basic_subs(at_zero.value, current.value, substitutions.get()) != SYMENGINE_NO_EXCEPTION ||
            integer_set_si(divisor.value, factorial[i]) != SYMENGINE_NO_EXCEPTION ||
            basic_div(coefficients[i].value, at_zero.value, divisor.value) != SYMENGINE_NO_EXCEPTION) return false;
        const auto type = basic_get_type(coefficients[i].value);
        if (type != SYMENGINE_INTEGER && type != SYMENGINE_RATIONAL) return false;
        if (basic_diff(next.value, current.value, symbol) != SYMENGINE_NO_EXCEPTION ||
            basic_assign(current.value, next.value) != SYMENGINE_NO_EXCEPTION) return false;
    }
    if (!basic_eq(current.value, zero.value) || basic_eq(coefficients[3].value, zero.value)) return false;
    BasicStack candidate, q1, q0, temporary, remainder, square, term, quadratic;
    auto try_candidate = [&](long numerator, long denominator) -> int {
        if (rational_set_si(candidate.value, numerator, denominator) != SYMENGINE_NO_EXCEPTION ||
            basic_mul(temporary.value, coefficients[3].value, candidate.value) != SYMENGINE_NO_EXCEPTION ||
            basic_add(q1.value, coefficients[2].value, temporary.value) != SYMENGINE_NO_EXCEPTION ||
            basic_mul(temporary.value, q1.value, candidate.value) != SYMENGINE_NO_EXCEPTION ||
            basic_add(q0.value, coefficients[1].value, temporary.value) != SYMENGINE_NO_EXCEPTION ||
            basic_mul(temporary.value, q0.value, candidate.value) != SYMENGINE_NO_EXCEPTION ||
            basic_add(remainder.value, coefficients[0].value, temporary.value) != SYMENGINE_NO_EXCEPTION) return -1;
        if (!basic_eq(remainder.value, zero.value)) return 0;
        if (basic_mul(square.value, symbol, symbol) != SYMENGINE_NO_EXCEPTION ||
            basic_mul(quadratic.value, coefficients[3].value, square.value) != SYMENGINE_NO_EXCEPTION ||
            basic_mul(term.value, q1.value, symbol) != SYMENGINE_NO_EXCEPTION ||
            basic_add(temporary.value, quadratic.value, term.value) != SYMENGINE_NO_EXCEPTION ||
            basic_add(quadratic.value, temporary.value, q0.value) != SYMENGINE_NO_EXCEPTION ||
            basic_solve_poly(solutions, quadratic.value, symbol) != SYMENGINE_NO_EXCEPTION) return -1;
        setbasic_insert(solutions, candidate.value);
        return 1;
    };
    for (long i = -100; i <= 100; ++i) {
        const int result = try_candidate(i, 1);
        if (result != 0) return result > 0;
    }
    for (long denominator = 2; denominator <= 10; ++denominator) {
        for (long numerator = -10; numerator <= 10; ++numerator) {
            if (numerator == 0) continue;
            long a = numerator < 0 ? -numerator : numerator, b = denominator;
            while (b != 0) { const long remainder = a % b; a = b; b = remainder; }
            if (a != 1) continue;
            const int result = try_candidate(numerator, denominator);
            if (result != 0) return result > 0;
        }
    }
    return false;
}
}

extern "C" int papercalc_expand(const char *expression, char *output, size_t output_capacity) {
    if (output == nullptr || output_capacity == 0) return invalid_argument;
    output[0] = '\0';
    if (expression == nullptr || expression[0] == '\0' || std::strlen(expression) > 8192) return invalid_argument;
    std::lock_guard<std::mutex> lock(symengine_mutex);
    BasicStack input, expanded;
    auto status = basic_parse(input.value, expression);
    if (status != SYMENGINE_NO_EXCEPTION) return status;
    status = basic_expand(expanded.value, input.value);
    if (status != SYMENGINE_NO_EXCEPTION) return status;
    char *text = basic_str(expanded.value);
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
    if (roots == nullptr || roots_capacity == 0) {
        return output_too_small;
    }
    roots[0] = '\0';
    if (expression == nullptr || expression[0] == '\0' || std::strlen(expression) > 8192 ||
        !valid_variable(variable)) return invalid_argument;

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
    if (!solutions) return SYMENGINE_RUNTIME_ERROR;
    auto solve_status = basic_solve_poly(solutions.get(), polynomial.value,
                                         symbol.value);
    bool used_fallback = false;
    if (solve_status != SYMENGINE_NO_EXCEPTION) {
        solutions.reset(setbasic_new());
        if (!solutions || !solve_bounded_rational_root_cubic(polynomial.value, symbol.value, solutions.get())) {
            return solve_status;
        }
        used_fallback = true;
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
                if (!used_fallback) {
                    solutions.reset(setbasic_new());
                    if (solutions && solve_bounded_rational_root_cubic(polynomial.value, symbol.value, solutions.get())) {
                        used_fallback = true;
                        solution_count = setbasic_size(solutions.get());
                        result.clear();
                        index = static_cast<size_t>(-1);
                        continue;
                    }
                }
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
