#ifndef PAPERCALC_SYMENGINE_BRIDGE_H
#define PAPERCALC_SYMENGINE_BRIDGE_H

#include <stddef.h>

#ifdef __cplusplus
extern "C" {
#endif

/// Returns 0 on success, -1 for an unavailable or small output buffer, -2 for
/// invalid input, or a positive SymEngine error code. A valid output buffer is
/// cleared on failure. Expressions are limited to 8192 bytes; variable names
/// must be ASCII identifiers of at most 128 characters.
int papercalc_solve_real_polynomial(const char *expression, const char *variable,
                                    char *roots, size_t roots_capacity);

/// Differentiate an expression 1...16 times. Returns -1 for a small output
/// buffer, -2 for invalid arguments, or a positive SymEngine error code.
int papercalc_differentiate(const char *expression, const char *variable,
                            unsigned int order, char *output, size_t output_capacity);

/// Expand an expression. Uses the same input and output limits as differentiation.
int papercalc_expand(const char *expression, char *output, size_t output_capacity);

#ifdef __cplusplus
}
#endif

#endif
