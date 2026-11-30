#include "SymEngineBridge.h"

#include <symengine/cwrapper.h>

#include <cstring>
#include <memory>
#include <string>

namespace {
constexpr int output_too_small = -1;

struct BasicStack {
    basic value;

    BasicStack() { basic_new_stack(value); }
    ~BasicStack() { basic_free_stack(value); }
};

struct SetDeleter {
    void operator()(CSetBasic *value) const { setbasic_free(value); }
};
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
        auto type = basic_get_type(root.value);
        if (type == SYMENGINE_COMPLEX || type == SYMENGINE_COMPLEX_DOUBLE) {
            continue;
        }

        char *text = basic_str(root.value);
        if (text == nullptr) {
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
