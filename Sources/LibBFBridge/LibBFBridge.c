#include "LibBFBridge.h"
#include <libbf.h>

#include <math.h>
#include <stdlib.h>
#include <string.h>

enum {
    PAPERCALC_INVALID_ARGUMENT = -1,
    PAPERCALC_INVALID_DECIMAL = -2,
    PAPERCALC_ARITHMETIC_ERROR = -3,
    PAPERCALC_OUTPUT_TOO_SMALL = -4,
    PAPERCALC_MAX_PRECISION = 1000
};

static void *papercalc_realloc(void *opaque, void *pointer, size_t size) {
    (void)opaque;
    if (size == 0) {
        free(pointer);
        return NULL;
    }
    return realloc(pointer, size);
}

static int parse_decimal(bf_t *value, const char *text, limb_t precision) {
    const char *end = NULL;
    int status = bf_atof(value, text, &end, 10, precision,
                         BF_RNDN | BF_ATOF_NO_NAN_INF);
    if (status & (BF_ST_INVALID_OP | BF_ST_OVERFLOW | BF_ST_MEM_ERROR)) {
        return PAPERCALC_INVALID_DECIMAL;
    }
    if (end == text || end == NULL || *end != '\0') {
        return PAPERCALC_INVALID_DECIMAL;
    }
    return 0;
}

int papercalc_libbf_power(const char *base, const char *exponent,
                          uint32_t precision_digits, char *output,
                          size_t output_capacity) {
    if (base == NULL || exponent == NULL || output == NULL ||
        output_capacity == 0 || precision_digits == 0 ||
        precision_digits > PAPERCALC_MAX_PRECISION) {
        return PAPERCALC_INVALID_ARGUMENT;
    }
    output[0] = '\0';

    limb_t precision = (limb_t)ceil((double)precision_digits * 3.3219280948873626) + 2;
    limb_t parse_precision = precision + 32;
    bf_context_t context;
    bf_context_init(&context, papercalc_realloc, NULL);

    bf_t base_value, exponent_value, result;
    bf_init(&context, &base_value);
    bf_init(&context, &exponent_value);
    bf_init(&context, &result);

    int status = parse_decimal(&base_value, base, parse_precision);
    if (status == 0) {
        status = parse_decimal(&exponent_value, exponent, parse_precision);
    }
    if (status == 0) {
        int operation_status = bf_pow(&result, &base_value, &exponent_value,
                                      precision, BF_RNDN);
        if (operation_status & (BF_ST_INVALID_OP | BF_ST_DIVIDE_ZERO |
                                BF_ST_OVERFLOW | BF_ST_UNDERFLOW |
                                BF_ST_MEM_ERROR)) {
            status = PAPERCALC_ARITHMETIC_ERROR;
        }
    }

    char *formatted = NULL;
    if (status == 0) {
        formatted = bf_ftoa(NULL, &result, 10, precision_digits,
                            BF_RNDN | BF_FTOA_FORMAT_FIXED);
        if (formatted == NULL) {
            status = PAPERCALC_ARITHMETIC_ERROR;
        } else {
            size_t length = strlen(formatted);
            if (length + 1 > output_capacity) {
                status = PAPERCALC_OUTPUT_TOO_SMALL;
            } else {
                memcpy(output, formatted, length + 1);
            }
            bf_free(&context, formatted);
        }
    }

    bf_delete(&result);
    bf_delete(&exponent_value);
    bf_delete(&base_value);
    bf_context_end(&context);
    return status;
}

int papercalc_libbf_sqrt(const char *value, uint32_t precision_digits,
                         char *output, size_t output_capacity) {
    if (value == NULL || output == NULL || output_capacity == 0 ||
        precision_digits == 0 || precision_digits > PAPERCALC_MAX_PRECISION) {
        return PAPERCALC_INVALID_ARGUMENT;
    }
    output[0] = '\0';
    limb_t precision = (limb_t)ceil((double)precision_digits * 3.3219280948873626) + 2;
    bf_context_t context;
    bf_context_init(&context, papercalc_realloc, NULL);
    bf_t input, result;
    bf_init(&context, &input);
    bf_init(&context, &result);

    int status = parse_decimal(&input, value, precision + 32);
    if (status == 0) {
        int operation_status = bf_sqrt(&result, &input, precision, BF_RNDN);
        if (operation_status & (BF_ST_INVALID_OP | BF_ST_DIVIDE_ZERO |
                                BF_ST_OVERFLOW | BF_ST_UNDERFLOW |
                                BF_ST_MEM_ERROR)) {
            status = PAPERCALC_ARITHMETIC_ERROR;
        }
    }
    if (status == 0) {
        char *formatted = bf_ftoa(NULL, &result, 10, precision_digits,
                                  BF_RNDN | BF_FTOA_FORMAT_FIXED);
        if (formatted == NULL) {
            status = PAPERCALC_ARITHMETIC_ERROR;
        } else {
            size_t length = strlen(formatted);
            if (length + 1 > output_capacity) {
                status = PAPERCALC_OUTPUT_TOO_SMALL;
            } else {
                memcpy(output, formatted, length + 1);
            }
            bf_free(&context, formatted);
        }
    }
    bf_delete(&result);
    bf_delete(&input);
    bf_context_end(&context);
    return status;
}

int papercalc_libbf_sqrt_fraction(const char *numerator, const char *denominator,
                                  uint32_t precision_digits, char *output,
                                  size_t output_capacity) {
    if (numerator == NULL || denominator == NULL || output == NULL ||
        output_capacity == 0 || precision_digits == 0 ||
        precision_digits > PAPERCALC_MAX_PRECISION) {
        return PAPERCALC_INVALID_ARGUMENT;
    }
    output[0] = '\0';
    limb_t precision = (limb_t)ceil((double)precision_digits * 3.3219280948873626) + 2;
    bf_context_t context;
    bf_context_init(&context, papercalc_realloc, NULL);
    bf_t top, bottom, quotient, result;
    bf_init(&context, &top);
    bf_init(&context, &bottom);
    bf_init(&context, &quotient);
    bf_init(&context, &result);

    int status = parse_decimal(&top, numerator, precision + 64);
    if (status == 0) status = parse_decimal(&bottom, denominator, precision + 64);
    if (status == 0) {
        int flags = bf_div(&quotient, &top, &bottom, precision + 64, BF_RNDN);
        if (flags & (BF_ST_INVALID_OP | BF_ST_DIVIDE_ZERO | BF_ST_OVERFLOW |
                     BF_ST_UNDERFLOW | BF_ST_MEM_ERROR)) status = PAPERCALC_ARITHMETIC_ERROR;
    }
    if (status == 0) {
        int flags = bf_sqrt(&result, &quotient, precision, BF_RNDN);
        if (flags & (BF_ST_INVALID_OP | BF_ST_DIVIDE_ZERO | BF_ST_OVERFLOW |
                     BF_ST_UNDERFLOW | BF_ST_MEM_ERROR)) status = PAPERCALC_ARITHMETIC_ERROR;
    }
    if (status == 0) {
        char *formatted = bf_ftoa(NULL, &result, 10, precision_digits,
                                  BF_RNDN | BF_FTOA_FORMAT_FIXED);
        if (formatted == NULL) {
            status = PAPERCALC_ARITHMETIC_ERROR;
        } else {
            size_t length = strlen(formatted);
            if (length + 1 > output_capacity) status = PAPERCALC_OUTPUT_TOO_SMALL;
            else memcpy(output, formatted, length + 1);
            bf_free(&context, formatted);
        }
    }
    bf_delete(&result);
    bf_delete(&quotient);
    bf_delete(&bottom);
    bf_delete(&top);
    bf_context_end(&context);
    return status;
}

int papercalc_libbf_factorial(uint32_t value, char *output, size_t output_capacity) {
    if (output == NULL || output_capacity == 0 || value > 1000) {
        return PAPERCALC_INVALID_ARGUMENT;
    }
    output[0] = '\0';
    bf_context_t context;
    bf_context_init(&context, papercalc_realloc, NULL);
    bf_t result;
    bf_init(&context, &result);
    int status = bf_set_ui(&result, 1);
    for (uint32_t factor = 2; factor <= value && status == 0; factor++) {
        status = bf_mul_ui(&result, &result, factor, BF_PREC_INF, BF_RNDN);
    }
    if (status != 0) {
        status = PAPERCALC_ARITHMETIC_ERROR;
    } else {
        char *formatted = bf_ftoa(NULL, &result, 10, 0, BF_RNDN | BF_FTOA_FORMAT_FRAC);
        if (formatted == NULL) {
            status = PAPERCALC_ARITHMETIC_ERROR;
        } else {
            size_t length = strlen(formatted);
            if (length + 1 > output_capacity) status = PAPERCALC_OUTPUT_TOO_SMALL;
            else memcpy(output, formatted, length + 1);
            bf_free(&context, formatted);
        }
    }
    bf_delete(&result);
    bf_context_end(&context);
    return status;
}

static int papercalc_logarithm_impl(const char *numerator, const char *denominator,
                                    const char *base_numerator, const char *base_denominator,
                                    uint32_t precision_digits, char *output, size_t output_capacity) {
    if (numerator == NULL || denominator == NULL || output == NULL ||
        output_capacity == 0 || precision_digits == 0 ||
        precision_digits > PAPERCALC_MAX_PRECISION ||
        ((base_numerator == NULL) != (base_denominator == NULL))) {
        return PAPERCALC_INVALID_ARGUMENT;
    }
    output[0] = '\0';
    limb_t precision = (limb_t)ceil((double)precision_digits * 3.3219280948873626) + 2;
    limb_t working_precision = precision + 64;
    bf_context_t context;
    bf_context_init(&context, papercalc_realloc, NULL);
    bf_t top, bottom, quotient, result, divisor;
    bf_init(&context, &top);
    bf_init(&context, &bottom);
    bf_init(&context, &quotient);
    bf_init(&context, &result);
    bf_init(&context, &divisor);

    int status = parse_decimal(&top, numerator, working_precision);
    if (status == 0) status = parse_decimal(&bottom, denominator, working_precision);
    if (status == 0) {
        int flags = bf_div(&quotient, &top, &bottom, working_precision, BF_RNDN);
        if (flags & (BF_ST_INVALID_OP | BF_ST_DIVIDE_ZERO | BF_ST_OVERFLOW |
                     BF_ST_UNDERFLOW | BF_ST_MEM_ERROR)) status = PAPERCALC_ARITHMETIC_ERROR;
    }
    if (status == 0 && (bf_is_zero(&quotient) || quotient.sign)) {
        status = PAPERCALC_ARITHMETIC_ERROR;
    }
    if (status == 0) {
        int flags = bf_log(&result, &quotient, working_precision, BF_RNDN);
        if (flags & (BF_ST_INVALID_OP | BF_ST_DIVIDE_ZERO | BF_ST_OVERFLOW |
                     BF_ST_UNDERFLOW | BF_ST_MEM_ERROR)) status = PAPERCALC_ARITHMETIC_ERROR;
    }
    if (status == 0 && base_numerator != NULL) {
        status = parse_decimal(&top, base_numerator, working_precision);
        if (status == 0) status = parse_decimal(&bottom, base_denominator, working_precision);
        if (status == 0) {
            int flags = bf_div(&quotient, &top, &bottom, working_precision, BF_RNDN);
            if (flags & (BF_ST_INVALID_OP | BF_ST_DIVIDE_ZERO | BF_ST_OVERFLOW |
                         BF_ST_UNDERFLOW | BF_ST_MEM_ERROR)) status = PAPERCALC_ARITHMETIC_ERROR;
        }
        if (status == 0 && (bf_is_zero(&quotient) || quotient.sign)) {
            status = PAPERCALC_ARITHMETIC_ERROR;
        }
        if (status == 0) {
            int flags = bf_log(&divisor, &quotient, working_precision, BF_RNDN);
            if (flags & (BF_ST_INVALID_OP | BF_ST_DIVIDE_ZERO | BF_ST_OVERFLOW |
                         BF_ST_UNDERFLOW | BF_ST_MEM_ERROR)) status = PAPERCALC_ARITHMETIC_ERROR;
            if (bf_is_zero(&divisor)) status = PAPERCALC_ARITHMETIC_ERROR;
        }
        if (status == 0) {
            int flags = bf_div(&result, &result, &divisor, precision, BF_RNDN);
            if (flags & (BF_ST_INVALID_OP | BF_ST_DIVIDE_ZERO | BF_ST_OVERFLOW |
                         BF_ST_UNDERFLOW | BF_ST_MEM_ERROR)) status = PAPERCALC_ARITHMETIC_ERROR;
        }
    }
    if (status == 0) {
        char *formatted = bf_ftoa(NULL, &result, 10, precision_digits,
                                  BF_RNDN | BF_FTOA_FORMAT_FIXED);
        if (formatted == NULL) {
            status = PAPERCALC_ARITHMETIC_ERROR;
        } else {
            size_t length = strlen(formatted);
            if (length + 1 > output_capacity) status = PAPERCALC_OUTPUT_TOO_SMALL;
            else memcpy(output, formatted, length + 1);
            bf_free(&context, formatted);
        }
    }
    bf_delete(&divisor);
    bf_delete(&result);
    bf_delete(&quotient);
    bf_delete(&bottom);
    bf_delete(&top);
    bf_context_end(&context);
    return status;
}

int papercalc_libbf_logarithm(const char *numerator, const char *denominator,
                              int base10, uint32_t precision_digits,
                              char *output, size_t output_capacity) {
    if (base10 != 0 && base10 != 1) return PAPERCALC_INVALID_ARGUMENT;
    return papercalc_logarithm_impl(numerator, denominator,
                                   base10 ? "10" : NULL, base10 ? "1" : NULL,
                                   precision_digits, output, output_capacity);
}

int papercalc_libbf_logarithm_base(const char *numerator, const char *denominator,
                                   const char *base_numerator, const char *base_denominator,
                                   uint32_t precision_digits, char *output, size_t output_capacity) {
    if (base_numerator == NULL || base_denominator == NULL) return PAPERCALC_INVALID_ARGUMENT;
    return papercalc_logarithm_impl(numerator, denominator, base_numerator, base_denominator,
                                   precision_digits, output, output_capacity);
}
