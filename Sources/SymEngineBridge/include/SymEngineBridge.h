#ifndef PAPERCALC_SYMENGINE_BRIDGE_H
#define PAPERCALC_SYMENGINE_BRIDGE_H

#include <stddef.h>

#ifdef __cplusplus
extern "C" {
#endif

int papercalc_solve_real_polynomial(const char *expression, const char *variable,
                                    char *roots, size_t roots_capacity);

#ifdef __cplusplus
}
#endif

#endif
