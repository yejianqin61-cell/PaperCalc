#ifndef PAPERCALC_SYMENGINE_BRIDGE_H
#define PAPERCALC_SYMENGINE_BRIDGE_H

#include <stddef.h>

#ifdef __cplusplus
extern "C" {
#endif

int papercalc_solve_real_polynomial(const char *expression, const char *variable,
                                    char *roots, size_t roots_capacity);

/// Differentiate an expression 1...16 times. Returns -1 for a small output
/// buffer, -2 for invalid arguments, or a positive SymEngine error code.
int papercalc_differentiate(const char *expression, const char *variable,
                            unsigned int order, char *output, size_t output_capacity);

#ifdef __cplusplus
}
#endif

#endif
