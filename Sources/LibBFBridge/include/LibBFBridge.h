#ifndef PAPER_CALC_LIBBF_BRIDGE_H
#define PAPER_CALC_LIBBF_BRIDGE_H

#include <stddef.h>
#include <stdint.h>

int papercalc_libbf_power(const char *base, const char *exponent,
                          uint32_t precision_digits, char *output,
                          size_t output_capacity);

int papercalc_libbf_sqrt(const char *value, uint32_t precision_digits,
                         char *output, size_t output_capacity);

int papercalc_libbf_sqrt_fraction(const char *numerator, const char *denominator,
                                  uint32_t precision_digits, char *output,
                                  size_t output_capacity);

int papercalc_libbf_factorial(uint32_t value, char *output, size_t output_capacity);

int papercalc_libbf_logarithm(const char *numerator, const char *denominator,
                              int base10, uint32_t precision_digits,
                              char *output, size_t output_capacity);

int papercalc_libbf_logarithm_base(const char *numerator, const char *denominator,
                                   const char *base_numerator, const char *base_denominator,
                                   uint32_t precision_digits, char *output, size_t output_capacity);

int papercalc_libbf_trigonometric(int operation, const char *numerator, const char *denominator,
                                  int degrees, uint32_t precision_digits,
                                  char *output, size_t output_capacity);

int papercalc_libbf_hyperbolic(int operation, const char *numerator, const char *denominator,
                               uint32_t precision_digits, char *output, size_t output_capacity);

int papercalc_libbf_exponential(int base10, const char *numerator, const char *denominator,
                                 uint32_t precision_digits, char *output, size_t output_capacity);

int papercalc_libbf_combinatorial(uint32_t n, uint32_t r, int combination,
                                  char *output, size_t output_capacity);

int papercalc_libbf_nth_root(const char *numerator, const char *denominator, uint64_t index,
                             uint32_t precision_digits, char *output, size_t output_capacity);

int papercalc_libbf_rational_power(const char *bn, const char *bd, const char *en, const char *ed,
                                   uint32_t precision_digits, char *output, size_t output_capacity);

int papercalc_libbf_integer_power(const char *base, uint32_t exponent, char *output, size_t output_capacity);

int papercalc_libbf_program(const char *program, uint32_t precision_digits, char *output, size_t output_capacity);

int papercalc_libbf_integer_program(const char *program, char *output, size_t output_capacity);

int papercalc_libbf_integer_ratio(const char *numerator, const char *denominator, char *output, size_t output_capacity);

int papercalc_libbf_integer_ratio_decimal(const char *numerator, const char *denominator, uint32_t digits, char *output, size_t output_capacity);

typedef int (*papercalc_cancel_check)(void *context);
int papercalc_libbf_integer_power_cancellable(const char *base, uint32_t exponent, char *output, size_t capacity, papercalc_cancel_check check, void *context);
int papercalc_libbf_factorial_cancellable(uint32_t value, char *output, size_t capacity, papercalc_cancel_check check, void *context);
int papercalc_libbf_combinatorial_cancellable(uint32_t n, uint32_t r, int combination, char *output, size_t capacity, papercalc_cancel_check check, void *context);
int papercalc_libbf_program_cancellable(const char *program, uint32_t digits, char *output, size_t capacity, papercalc_cancel_check check, void *context);
int papercalc_libbf_integer_program_cancellable(const char *program, char *output, size_t capacity, papercalc_cancel_check check, void *context);
int papercalc_libbf_integer_ratio_cancellable(const char *numerator, const char *denominator, char *output, size_t capacity, papercalc_cancel_check check, void *context);

#endif
