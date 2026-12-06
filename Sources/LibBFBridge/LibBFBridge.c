#include "LibBFBridge.h"
#include <libbf.h>

#include <errno.h>
#include <math.h>
#include <stdlib.h>
#include <string.h>

enum {
    PAPERCALC_INVALID_ARGUMENT = -1,
    PAPERCALC_INVALID_DECIMAL = -2,
    PAPERCALC_ARITHMETIC_ERROR = -3,
    PAPERCALC_OUTPUT_TOO_SMALL = -4,
    PAPERCALC_DIVISION_BY_ZERO = -5,
    PAPERCALC_UNDEFINED = -6,
    PAPERCALC_OUT_OF_RANGE = -7,
    PAPERCALC_CANCELLED = -9,
    PAPERCALC_MAX_PRECISION = 1000
};

static int papercalc_cancelled(papercalc_cancel_check check, void *cancel_context) {
    return check && check(cancel_context);
}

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
    return papercalc_libbf_factorial_cancellable(value, output, output_capacity, NULL, NULL);
}

int papercalc_libbf_factorial_cancellable(uint32_t value, char *output, size_t output_capacity, papercalc_cancel_check check, void *cancel_context) {
    if (output == NULL || output_capacity == 0 || value > 1000) {
        return PAPERCALC_INVALID_ARGUMENT;
    }
    output[0] = '\0';
    bf_context_t context;
    bf_context_init(&context, papercalc_realloc, NULL);
    bf_t result;
    bf_init(&context, &result);
    int status = papercalc_cancelled(check, cancel_context) ? PAPERCALC_CANCELLED : bf_set_ui(&result, 1);
    for (uint32_t factor = 2; factor <= value && status == 0; factor++) {
        if (papercalc_cancelled(check, cancel_context)) { status = PAPERCALC_CANCELLED; break; }
        status = bf_mul_ui(&result, &result, factor, BF_PREC_INF, BF_RNDN);
    }
    if (status == PAPERCALC_CANCELLED) {
        /* Preserve the cancellation status. */
    } else if (status != 0) {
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
    if (status == 0 && papercalc_cancelled(check, cancel_context)) { output[0] = '\0'; status = PAPERCALC_CANCELLED; }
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

static int parse_integer64(const char *text, int64_t *value) {
    if (text == NULL || *text == '\0') return PAPERCALC_INVALID_DECIMAL;
    const char *digits = text;
    if (*digits == '-' || *digits == '+') digits++;
    if (*digits == '\0') return PAPERCALC_INVALID_DECIMAL;
    for (const char *cursor = digits; *cursor; cursor++) {
        if (*cursor < '0' || *cursor > '9') return PAPERCALC_INVALID_DECIMAL;
    }
    errno = 0;
    char *end = NULL;
    long long parsed = strtoll(text, &end, 10);
    if (errno == ERANGE || end == text || *end != '\0') return PAPERCALC_INVALID_DECIMAL;
    *value = (int64_t)parsed;
    return 0;
}

int papercalc_libbf_trigonometric(int operation, const char *numerator, const char *denominator,
                                  int degrees, uint32_t precision_digits,
                                  char *output, size_t output_capacity) {
    if (output == NULL || output_capacity == 0 ||
        (operation < 0 || operation > 5) || (degrees != 0 && degrees != 1) ||
        precision_digits == 0 || precision_digits > PAPERCALC_MAX_PRECISION) {
        return PAPERCALC_INVALID_ARGUMENT;
    }
    output[0] = '\0';
    int64_t top, bottom;
    int status = parse_integer64(numerator, &top);
    if (status == 0) status = parse_integer64(denominator, &bottom);
    if (status != 0) return status;
    if (bottom <= 0) return PAPERCALC_ARITHMETIC_ERROR;
    if ((operation == 3 || operation == 4) &&
        ((__int128)top > bottom || (__int128)top < -(__int128)bottom)) {
        return PAPERCALC_ARITHMETIC_ERROR;
    }

    int special = 0;
    int special_value = 0;
    if (degrees && operation <= 2) {
        __int128 quarter_turn = (__int128)90 * bottom;
        __int128 remainder = (__int128)top % ((__int128)360 * bottom);
        top = (int64_t)remainder;
        if (remainder % quarter_turn == 0) {
            int quadrant = (int)(remainder / quarter_turn);
            quadrant = (quadrant % 4 + 4) % 4;
            static const int sine[] = {0, 1, 0, -1};
            static const int cosine_values[] = {1, 0, -1, 0};
            if (operation == 2 && quadrant % 2 != 0) {
                return PAPERCALC_ARITHMETIC_ERROR;
            }
            special = 1;
            special_value = operation == 2 ? 0 : (operation == 1 ? cosine_values[quadrant] : sine[quadrant]);
        }
    }
    if (degrees && operation >= 3 && (top == 0 || top == bottom || top == -bottom)) {
        special = 1;
        if (operation == 3) special_value = top == 0 ? 0 : (top > 0 ? 90 : -90);
        else if (operation == 4) special_value = top == 0 ? 90 : (top > 0 ? 0 : 180);
        else special_value = top == 0 ? 0 : (top > 0 ? 45 : -45);
    }
    if (special && special_value == 0) {
        if (output_capacity < 2) return PAPERCALC_OUTPUT_TOO_SMALL;
        memcpy(output, "0", 2);
        return 0;
    }

    limb_t precision = (limb_t)ceil((double)precision_digits * 3.3219280948873626) + 2;
    limb_t working_precision = precision + 128;
    bf_context_t context;
    bf_context_init(&context, papercalc_realloc, NULL);
    bf_t a, b, input, pi, result;
    bf_init(&context, &a);
    bf_init(&context, &b);
    bf_init(&context, &input);
    bf_init(&context, &pi);
    bf_init(&context, &result);

    int flags = 0;
    if (special) {
        flags = bf_set_si(&result, special_value);
    } else {
        flags = bf_set_si(&a, top);
        if (flags == 0) flags = bf_set_si(&b, bottom);
        if (flags == 0) flags = bf_div(&input, &a, &b, working_precision, BF_RNDN);
        if (degrees && operation <= 2 && !(flags & (BF_ST_INVALID_OP | BF_ST_DIVIDE_ZERO | BF_ST_OVERFLOW |
                                  BF_ST_UNDERFLOW | BF_ST_MEM_ERROR))) {
            flags = bf_const_pi(&pi, working_precision, BF_RNDN);
            if (!(flags & (BF_ST_INVALID_OP | BF_ST_DIVIDE_ZERO | BF_ST_OVERFLOW |
                           BF_ST_UNDERFLOW | BF_ST_MEM_ERROR))) {
                flags = bf_mul(&input, &input, &pi, working_precision, BF_RNDN);
                if (!(flags & (BF_ST_INVALID_OP | BF_ST_DIVIDE_ZERO | BF_ST_OVERFLOW |
                               BF_ST_UNDERFLOW | BF_ST_MEM_ERROR))) {
                    flags = bf_set_ui(&b, 180);
                    if (flags == 0) flags = bf_div(&input, &input, &b, working_precision, BF_RNDN);
                }
            }
        }
        if (!(flags & (BF_ST_INVALID_OP | BF_ST_DIVIDE_ZERO | BF_ST_OVERFLOW |
                       BF_ST_UNDERFLOW | BF_ST_MEM_ERROR))) {
            switch (operation) {
            case 0: flags = bf_sin(&result, &input, precision, BF_RNDN); break;
            case 1: flags = bf_cos(&result, &input, precision, BF_RNDN); break;
            case 2: flags = bf_tan(&result, &input, precision, BF_RNDN); break;
            case 3: flags = bf_asin(&result, &input, working_precision, BF_RNDN); break;
            case 4: flags = bf_acos(&result, &input, working_precision, BF_RNDN); break;
            default: flags = bf_atan(&result, &input, working_precision, BF_RNDN); break;
            }
        }
        if (degrees && operation >= 3 &&
            !(flags & (BF_ST_INVALID_OP | BF_ST_DIVIDE_ZERO | BF_ST_OVERFLOW |
                       BF_ST_UNDERFLOW | BF_ST_MEM_ERROR))) {
            flags = bf_mul_ui(&result, &result, 180, working_precision, BF_RNDN);
            if (!(flags & (BF_ST_INVALID_OP | BF_ST_DIVIDE_ZERO | BF_ST_OVERFLOW |
                           BF_ST_UNDERFLOW | BF_ST_MEM_ERROR))) {
                flags = bf_const_pi(&pi, working_precision, BF_RNDN);
                if (!(flags & (BF_ST_INVALID_OP | BF_ST_DIVIDE_ZERO | BF_ST_OVERFLOW |
                               BF_ST_UNDERFLOW | BF_ST_MEM_ERROR))) {
                    flags = bf_div(&result, &result, &pi, precision, BF_RNDN);
                }
            }
        }
    }
    if (flags & (BF_ST_INVALID_OP | BF_ST_DIVIDE_ZERO | BF_ST_OVERFLOW |
                 BF_ST_UNDERFLOW | BF_ST_MEM_ERROR)) status = PAPERCALC_ARITHMETIC_ERROR;
    if (status == 0) {
        char *formatted = bf_ftoa(NULL, &result, 10, precision_digits, BF_RNDN | BF_FTOA_FORMAT_FIXED);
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
    bf_delete(&pi);
    bf_delete(&input);
    bf_delete(&b);
    bf_delete(&a);
    bf_context_end(&context);
    return status;
}

int papercalc_libbf_hyperbolic(int operation, const char *numerator, const char *denominator,
                               uint32_t precision_digits, char *output, size_t output_capacity) {
    if (output == NULL || output_capacity == 0 || operation < 0 || operation > 5 ||
        precision_digits == 0 || precision_digits > PAPERCALC_MAX_PRECISION) {
        return PAPERCALC_INVALID_ARGUMENT;
    }
    output[0] = '\0';
    int64_t top, bottom;
    int status = parse_integer64(numerator, &top);
    if (status == 0) status = parse_integer64(denominator, &bottom);
    if (status != 0) return status;
    if (bottom <= 0) return PAPERCALC_ARITHMETIC_ERROR;
    if (operation == 4 && top < bottom) return PAPERCALC_ARITHMETIC_ERROR;
    if (operation == 5 && ((__int128)top >= bottom || (__int128)top <= -(__int128)bottom)) {
        return PAPERCALC_ARITHMETIC_ERROR;
    }

    limb_t precision = (limb_t)ceil((double)precision_digits * 3.3219280948873626) + 2;
    limb_t working_precision = precision + 128;
    bf_context_t context;
    bf_context_init(&context, papercalc_realloc, NULL);
    bf_t a, b, input, positive, negative, sum, difference, result;
    bf_init(&context, &a);
    bf_init(&context, &b);
    bf_init(&context, &input);
    bf_init(&context, &positive);
    bf_init(&context, &negative);
    bf_init(&context, &sum);
    bf_init(&context, &difference);
    bf_init(&context, &result);

    const int error_mask = BF_ST_INVALID_OP | BF_ST_DIVIDE_ZERO | BF_ST_OVERFLOW |
                           BF_ST_UNDERFLOW | BF_ST_MEM_ERROR;
    __int128 magnitude = top < 0 ? -(__int128)top : (__int128)top;
    int flags = 0;
    if (operation >= 3) {
        flags = bf_set_si(&a, top);
        if (!(flags & error_mask)) flags = bf_set_si(&b, bottom);
        if (!(flags & error_mask)) flags = bf_div(&input, &a, &b, working_precision, BF_RNDN);
        if (top < 0) bf_neg(&input);
        if (!(flags & error_mask)) flags = bf_set_ui(&b, 1);
        if (operation == 3) {
            if (!(flags & error_mask)) flags = bf_mul(&sum, &input, &input, working_precision, BF_RNDN);
            if (!(flags & error_mask)) flags = bf_add(&sum, &sum, &b, working_precision, BF_RNDN);
            if (!(flags & error_mask)) flags = bf_sqrt(&difference, &sum, working_precision, BF_RNDN);
            if (!(flags & error_mask)) flags = bf_add(&sum, &input, &difference, working_precision, BF_RNDN);
            if (!(flags & error_mask)) flags = bf_log(&result, &sum, working_precision, BF_RNDN);
        } else if (operation == 4) {
            if (!(flags & error_mask)) flags = bf_sub(&difference, &input, &b, working_precision, BF_RNDN);
            if (!(flags & error_mask)) flags = bf_add(&sum, &input, &b, working_precision, BF_RNDN);
            if (!(flags & error_mask)) flags = bf_mul(&difference, &difference, &sum, working_precision, BF_RNDN);
            if (!(flags & error_mask)) flags = bf_sqrt(&sum, &difference, working_precision, BF_RNDN);
            if (!(flags & error_mask)) flags = bf_add(&difference, &input, &sum, working_precision, BF_RNDN);
            if (!(flags & error_mask)) flags = bf_log(&result, &difference, working_precision, BF_RNDN);
        } else {
            if (!(flags & error_mask)) flags = bf_add(&sum, &b, &input, working_precision, BF_RNDN);
            if (!(flags & error_mask)) flags = bf_sub(&difference, &b, &input, working_precision, BF_RNDN);
            if (!(flags & error_mask)) flags = bf_div(&positive, &sum, &difference, working_precision, BF_RNDN);
            if (!(flags & error_mask)) flags = bf_log(&result, &positive, working_precision, BF_RNDN);
            if (!(flags & error_mask)) flags = bf_set_ui(&b, 2);
            if (!(flags & error_mask)) flags = bf_div(&result, &result, &b, working_precision, BF_RNDN);
        }
    } else if (operation == 2 && magnitude > (__int128)2 * precision_digits * bottom) {
        flags = bf_set_ui(&result, 1);
    } else {
        flags = bf_set_si(&a, top);
        if (!(flags & error_mask)) flags = bf_set_si(&b, bottom);
        if (!(flags & error_mask)) flags = bf_div(&input, &a, &b, working_precision, BF_RNDN);
        if (top < 0) bf_neg(&input);
        if (!(flags & error_mask)) flags = bf_exp(&positive, &input, working_precision, BF_RNDN);
        bf_neg(&input);
        if (!(flags & error_mask)) flags = bf_exp(&negative, &input, working_precision, BF_RNDN);
        if (!(flags & error_mask)) flags = bf_add(&sum, &positive, &negative, working_precision, BF_RNDN);
        if (!(flags & error_mask)) flags = bf_sub(&difference, &positive, &negative, working_precision, BF_RNDN);
        if (!(flags & error_mask)) {
            if (operation == 2) {
                flags = bf_div(&result, &difference, &sum, working_precision, BF_RNDN);
            } else {
                flags = bf_set_ui(&b, 2);
                if (!(flags & error_mask)) {
                    flags = bf_div(&result, operation == 0 ? &difference : &sum,
                                   &b, working_precision, BF_RNDN);
                }
            }
        }
    }
    if (flags & error_mask) status = PAPERCALC_ARITHMETIC_ERROR;
    if (status == 0 && top < 0 && (operation == 0 || operation == 2 || operation == 3 || operation == 5)) {
        bf_neg(&result);
    }
    if (status == 0) {
        char *formatted = bf_ftoa(NULL, &result, 10, precision_digits, BF_RNDN | BF_FTOA_FORMAT_FIXED);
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
    bf_delete(&difference);
    bf_delete(&sum);
    bf_delete(&negative);
    bf_delete(&positive);
    bf_delete(&input);
    bf_delete(&b);
    bf_delete(&a);
    bf_context_end(&context);
    return status;
}

int papercalc_libbf_exponential(int base10, const char *numerator, const char *denominator,
                                 uint32_t precision_digits, char *output, size_t output_capacity) {
    if (!output || output_capacity == 0 || (base10 != 0 && base10 != 1) ||
        precision_digits == 0 || precision_digits > PAPERCALC_MAX_PRECISION) {
        return PAPERCALC_INVALID_ARGUMENT;
    }
    output[0] = '\0';
    int64_t top, bottom;
    int status = parse_integer64(numerator, &top);
    if (status == 0) status = parse_integer64(denominator, &bottom);
    if (status != 0) return status;
    if (bottom <= 0) return PAPERCALC_ARITHMETIC_ERROR;
    limb_t precision = (limb_t)ceil((double)precision_digits * 3.3219280948873626) + 130;
    bf_context_t context;
    bf_context_init(&context, papercalc_realloc, NULL);
    bf_t a, b, input, multiplier, result;
    bf_init(&context, &a); bf_init(&context, &b); bf_init(&context, &input);
    bf_init(&context, &multiplier); bf_init(&context, &result);
    const int mask = BF_ST_INVALID_OP | BF_ST_DIVIDE_ZERO | BF_ST_OVERFLOW |
                     BF_ST_UNDERFLOW | BF_ST_MEM_ERROR;
    int flags = bf_set_si(&a, top);
    if (!(flags & mask)) flags = bf_set_si(&b, bottom);
    if (!(flags & mask)) flags = bf_div(&input, &a, &b, precision, BF_RNDN);
    if (base10) {
        if (!(flags & mask)) flags = bf_set_ui(&b, 10);
        if (!(flags & mask)) flags = bf_log(&multiplier, &b, precision, BF_RNDN);
        if (!(flags & mask)) flags = bf_mul(&input, &input, &multiplier, precision, BF_RNDN);
    }
    if (!(flags & mask)) flags = bf_exp(&result, &input, precision, BF_RNDN);
    if (flags & mask) status = PAPERCALC_ARITHMETIC_ERROR;
    if (status == 0) {
        char *formatted = bf_ftoa(NULL, &result, 10, precision_digits, BF_RNDN | BF_FTOA_FORMAT_FIXED);
        if (!formatted) status = PAPERCALC_ARITHMETIC_ERROR;
        else {
            size_t length = strlen(formatted);
            if (length + 1 > output_capacity) status = PAPERCALC_OUTPUT_TOO_SMALL;
            else memcpy(output, formatted, length + 1);
            bf_free(&context, formatted);
        }
    }
    bf_delete(&result); bf_delete(&multiplier); bf_delete(&input); bf_delete(&b); bf_delete(&a);
    bf_context_end(&context);
    return status;
}

int papercalc_libbf_combinatorial(uint32_t n, uint32_t r, int combination,
                                  char *output, size_t output_capacity) {
    return papercalc_libbf_combinatorial_cancellable(n, r, combination, output, output_capacity, NULL, NULL);
}

int papercalc_libbf_combinatorial_cancellable(uint32_t n, uint32_t r, int combination,
                                  char *output, size_t output_capacity, papercalc_cancel_check check, void *cancel_context) {
    if (output == NULL || output_capacity == 0 || n > 1000 || r > n ||
        (combination != 0 && combination != 1)) return PAPERCALC_INVALID_ARGUMENT;
    output[0] = '\0';
    uint32_t count = combination && r > n - r ? n - r : r;
    bf_context_t context;
    bf_context_init(&context, papercalc_realloc, NULL);
    bf_t result, divisor, quotient, remainder;
    bf_init(&context, &result);
    bf_init(&context, &divisor);
    bf_init(&context, &quotient);
    bf_init(&context, &remainder);
    int status = papercalc_cancelled(check, cancel_context) ? PAPERCALC_CANCELLED : bf_set_ui(&result, 1);
    for (uint32_t step = 1; step <= count && status == 0; step++) {
        if (papercalc_cancelled(check, cancel_context)) { status = PAPERCALC_CANCELLED; break; }
        status = bf_mul_ui(&result, &result, n - count + step, BF_PREC_INF, BF_RNDN);
        if (combination && status == 0) {
            status = bf_set_ui(&divisor, step);
            if (status == 0) status = bf_divrem(&quotient, &remainder, &result, &divisor,
                                                 BF_PREC_INF, BF_RNDN, BF_RNDZ);
            if (status == 0 && !bf_is_zero(&remainder)) status = PAPERCALC_ARITHMETIC_ERROR;
            if (status == 0) status = bf_set(&result, &quotient);
        }
    }
    if (status != 0 && status != PAPERCALC_CANCELLED) status = PAPERCALC_ARITHMETIC_ERROR;
    if (status == 0) {
        char *formatted = bf_ftoa(NULL, &result, 10, 0, BF_RNDN | BF_FTOA_FORMAT_FRAC);
        if (formatted == NULL) status = PAPERCALC_ARITHMETIC_ERROR;
        else {
            size_t length = strlen(formatted);
            if (length + 1 > output_capacity) status = PAPERCALC_OUTPUT_TOO_SMALL;
            else memcpy(output, formatted, length + 1);
            bf_free(&context, formatted);
        }
    }
    if (status == 0 && papercalc_cancelled(check, cancel_context)) { output[0] = '\0'; status = PAPERCALC_CANCELLED; }
    bf_delete(&remainder);
    bf_delete(&quotient);
    bf_delete(&divisor);
    bf_delete(&result);
    bf_context_end(&context);
    return status;
}

int papercalc_libbf_nth_root(const char *numerator, const char *denominator, uint64_t index,
                             uint32_t precision_digits, char *output, size_t output_capacity) {
    if (!output || !output_capacity || index == 0 || index > INT64_MAX ||
        precision_digits == 0 || precision_digits > PAPERCALC_MAX_PRECISION) return PAPERCALC_INVALID_ARGUMENT;
    output[0] = '\0';
    int64_t top, bottom;
    int status = parse_integer64(numerator, &top);
    if (status == 0) status = parse_integer64(denominator, &bottom);
    if (status) return status;
    if (bottom <= 0 || (top < 0 && index % 2 == 0)) return PAPERCALC_ARITHMETIC_ERROR;
    limb_t precision = (limb_t)ceil((double)precision_digits * 3.3219280948873626) + 130;
    bf_context_t context;
    bf_context_init(&context, papercalc_realloc, NULL);
    bf_t a, b, x, exponent, result;
    bf_init(&context, &a); bf_init(&context, &b); bf_init(&context, &x);
    bf_init(&context, &exponent); bf_init(&context, &result);
    const int mask = BF_ST_INVALID_OP | BF_ST_DIVIDE_ZERO | BF_ST_OVERFLOW | BF_ST_UNDERFLOW | BF_ST_MEM_ERROR;
    int flags = bf_set_si(&a, top);
    if (top < 0) bf_neg(&a);
    if (!(flags & mask)) flags = bf_set_si(&b, bottom);
    if (!(flags & mask)) flags = bf_div(&x, &a, &b, precision, BF_RNDN);
    if (!(flags & mask)) flags = bf_set_ui(&a, 1);
    if (!(flags & mask)) flags = bf_set_ui(&b, index);
    if (!(flags & mask)) flags = bf_div(&exponent, &a, &b, precision, BF_RNDN);
    if (!(flags & mask)) flags = bf_pow(&result, &x, &exponent, precision, BF_RNDN);
    if (flags & mask) status = PAPERCALC_ARITHMETIC_ERROR;
    if (!status && top < 0) bf_neg(&result);
    if (!status) {
        char *formatted = bf_ftoa(NULL, &result, 10, precision_digits, BF_RNDN | BF_FTOA_FORMAT_FIXED);
        if (!formatted) status = PAPERCALC_ARITHMETIC_ERROR;
        else {
            size_t length = strlen(formatted);
            if (length + 1 > output_capacity) status = PAPERCALC_OUTPUT_TOO_SMALL;
            else memcpy(output, formatted, length + 1);
            bf_free(&context, formatted);
        }
    }
    bf_delete(&result); bf_delete(&exponent); bf_delete(&x); bf_delete(&b); bf_delete(&a);
    bf_context_end(&context);
    return status;
}

int papercalc_libbf_rational_power(const char *bn, const char *bd, const char *en, const char *ed,
                                   uint32_t precision_digits, char *output, size_t output_capacity) {
    if (!output || !output_capacity || !precision_digits || precision_digits > PAPERCALC_MAX_PRECISION)
        return PAPERCALC_INVALID_ARGUMENT;
    output[0] = '\0';
    int64_t base_top, base_bottom, exp_top, exp_bottom;
    int status = parse_integer64(bn, &base_top);
    if (!status) status = parse_integer64(bd, &base_bottom);
    if (!status) status = parse_integer64(en, &exp_top);
    if (!status) status = parse_integer64(ed, &exp_bottom);
    if (status) return status;
    if (base_bottom <= 0 || exp_bottom <= 0 || (base_top == 0 && exp_top < 0)) return PAPERCALC_ARITHMETIC_ERROR;
    uint64_t a = exp_top < 0 ? (uint64_t)0 - (uint64_t)exp_top : (uint64_t)exp_top;
    uint64_t b = (uint64_t)exp_bottom;
    while (b) { uint64_t r = a % b; a = b; b = r; }
    exp_top /= (int64_t)a;
    exp_bottom /= (int64_t)a;
    if (base_top < 0 && exp_bottom % 2 == 0) return PAPERCALC_ARITHMETIC_ERROR;
    limb_t precision = (limb_t)ceil((double)precision_digits * 3.3219280948873626) + 130;
    bf_context_t context;
    bf_context_init(&context, papercalc_realloc, NULL);
    bf_t x, y, a_num, b_den, result;
    bf_init(&context, &x); bf_init(&context, &y); bf_init(&context, &a_num);
    bf_init(&context, &b_den); bf_init(&context, &result);
    const int mask = BF_ST_INVALID_OP | BF_ST_DIVIDE_ZERO | BF_ST_OVERFLOW | BF_ST_UNDERFLOW | BF_ST_MEM_ERROR;
    int flags = bf_set_si(&a_num, base_top);
    if (base_top < 0) bf_neg(&a_num);
    if (!(flags & mask)) flags = bf_set_si(&b_den, base_bottom);
    if (!(flags & mask)) flags = bf_div(&x, &a_num, &b_den, precision, BF_RNDN);
    if (!(flags & mask)) flags = bf_set_si(&a_num, exp_top);
    if (!(flags & mask)) flags = bf_set_si(&b_den, exp_bottom);
    if (!(flags & mask)) flags = bf_div(&y, &a_num, &b_den, precision, BF_RNDN);
    if (!(flags & mask)) flags = bf_pow(&result, &x, &y, precision, BF_RNDN);
    if (flags & mask) status = PAPERCALC_ARITHMETIC_ERROR;
    if (!status && base_top < 0 && exp_top % 2 != 0) bf_neg(&result);
    if (!status) {
        char *formatted = bf_ftoa(NULL, &result, 10, precision_digits, BF_RNDN | BF_FTOA_FORMAT_FIXED);
        if (!formatted) status = PAPERCALC_ARITHMETIC_ERROR;
        else {
            size_t length = strlen(formatted);
            if (length + 1 > output_capacity) status = PAPERCALC_OUTPUT_TOO_SMALL;
            else memcpy(output, formatted, length + 1);
            bf_free(&context, formatted);
        }
    }
    bf_delete(&result); bf_delete(&b_den); bf_delete(&a_num); bf_delete(&y); bf_delete(&x);
    bf_context_end(&context);
    return status;
}

int papercalc_libbf_integer_power(const char *base, uint32_t exponent, char *output, size_t output_capacity) {
    return papercalc_libbf_integer_power_cancellable(base, exponent, output, output_capacity, NULL, NULL);
}

int papercalc_libbf_integer_power_cancellable(const char *base, uint32_t exponent, char *output, size_t output_capacity, papercalc_cancel_check check, void *cancel_context) {
    if (!output || !output_capacity || exponent > 1000) return PAPERCALC_INVALID_ARGUMENT;
    output[0] = '\0';
    if (papercalc_cancelled(check, cancel_context)) return PAPERCALC_CANCELLED;
    int64_t number;
    int status = parse_integer64(base, &number);
    if (status) return status;
    bf_context_t context;
    bf_context_init(&context, papercalc_realloc, NULL);
    bf_t result, factor;
    bf_init(&context, &result); bf_init(&context, &factor);
    int flags = bf_set_ui(&result, 1);
    if (!flags) flags = bf_set_si(&factor, number);
    uint32_t remaining = exponent;
    while (remaining && !flags) {
        if (papercalc_cancelled(check, cancel_context)) { status = PAPERCALC_CANCELLED; break; }
        if (remaining & 1) flags = bf_mul(&result, &result, &factor, BF_PREC_INF, BF_RNDN);
        remaining >>= 1;
        if (remaining && !flags) flags = bf_mul(&factor, &factor, &factor, BF_PREC_INF, BF_RNDN);
    }
    if (flags) status = PAPERCALC_ARITHMETIC_ERROR;
    else if (!status) {
        char *formatted = bf_ftoa(NULL, &result, 10, 0, BF_RNDN | BF_FTOA_FORMAT_FRAC);
        if (!formatted) status = PAPERCALC_ARITHMETIC_ERROR;
        else {
            size_t length = strlen(formatted);
            if (length + 1 > output_capacity) status = PAPERCALC_OUTPUT_TOO_SMALL;
            else memcpy(output, formatted, length + 1);
            bf_free(&context, formatted);
        }
    }
    bf_delete(&factor); bf_delete(&result); bf_context_end(&context);
    if (!status && papercalc_cancelled(check, cancel_context)) { output[0] = '\0'; status = PAPERCALC_CANCELLED; }
    return status;
}

static int papercalc_program_hyperbolic(bf_t *result, const bf_t *input, char op,
                                          limb_t precision) {
    bf_t x, one, a, b, c, d;
    bf_init(input->ctx, &x); bf_init(input->ctx, &one); bf_init(input->ctx, &a);
    bf_init(input->ctx, &b); bf_init(input->ctx, &c); bf_init(input->ctx, &d);
    const int mask = BF_ST_INVALID_OP | BF_ST_DIVIDE_ZERO | BF_ST_OVERFLOW | BF_ST_UNDERFLOW | BF_ST_MEM_ERROR;
    int flags = bf_set(&x, input);
    if (x.sign) bf_neg(&x);
    if (!(flags & mask)) flags = bf_set_ui(&one, 1);
    if (!(flags & mask) && op == 'f' && bf_cmp(&x, &one) < 0) flags = BF_ST_INVALID_OP;
    if (!(flags & mask) && op == 'f' && input->sign) flags = BF_ST_INVALID_OP;
    if (!(flags & mask) && op == 'g' && bf_cmp(&x, &one) >= 0) flags = BF_ST_INVALID_OP;
    if (!(flags & mask) && op != 'f' &&
        (bf_is_zero(&x) || x.expn < -((slimb_t)precision / 2 + 8))) {
        flags = op == 'C' ? bf_set_ui(result, 1) : bf_set(result, input);
        goto done;
    }
    if (!(flags & mask) && op == 'T') {
        flags = bf_set_ui(&a, (uint64_t)precision);
        if (!(flags & mask) && bf_cmp(&x, &a) > 0) {
            flags = bf_set_ui(result, 1);
            if (!(flags & mask) && input->sign) bf_neg(result);
            goto done;
        }
    }
    if (!(flags & mask) && (op == 'H' || op == 'C' || op == 'T')) {
        flags = bf_exp(&a, &x, precision, BF_RNDN);
        bf_neg(&x);
        if (!(flags & mask)) flags = bf_exp(&b, &x, precision, BF_RNDN);
        bf_neg(&x);
        if (!(flags & mask)) flags = bf_add(&c, &a, &b, precision, BF_RNDN);
        if (!(flags & mask)) flags = bf_sub(&d, &a, &b, precision, BF_RNDN);
        if (!(flags & mask)) {
            if (op == 'T') flags = bf_div(result, &d, &c, precision, BF_RNDN);
            else {
                flags = bf_set_ui(&one, 2);
                if (!(flags & mask)) flags = bf_div(result, op == 'H' ? &d : &c, &one, precision, BF_RNDN);
            }
        }
    } else if (!(flags & mask) && op == 'h') {
        flags = bf_mul(&a, &x, &x, precision, BF_RNDN);
        if (!(flags & mask)) flags = bf_add(&b, &a, &one, precision, BF_RNDN);
        if (!(flags & mask)) flags = bf_sqrt(&c, &b, precision, BF_RNDN);
        if (!(flags & mask)) flags = bf_add(&d, &x, &c, precision, BF_RNDN);
        if (!(flags & mask)) flags = bf_log(result, &d, precision, BF_RNDN);
    } else if (!(flags & mask) && op == 'f') {
        flags = bf_sub(&a, &x, &one, precision, BF_RNDN);
        if (!(flags & mask)) flags = bf_add(&b, &x, &one, precision, BF_RNDN);
        if (!(flags & mask)) flags = bf_mul(&c, &a, &b, precision, BF_RNDN);
        if (!(flags & mask)) flags = bf_sqrt(&d, &c, precision, BF_RNDN);
        if (!(flags & mask)) flags = bf_add(&a, &x, &d, precision, BF_RNDN);
        if (!(flags & mask)) flags = bf_log(result, &a, precision, BF_RNDN);
    } else if (!(flags & mask) && op == 'g') {
        flags = bf_add(&a, &one, &x, precision, BF_RNDN);
        if (!(flags & mask)) flags = bf_sub(&b, &one, &x, precision, BF_RNDN);
        if (!(flags & mask)) flags = bf_div(&c, &a, &b, precision, BF_RNDN);
        if (!(flags & mask)) flags = bf_log(&d, &c, precision, BF_RNDN);
        if (!(flags & mask)) flags = bf_set_ui(&one, 2);
        if (!(flags & mask)) flags = bf_div(result, &d, &one, precision, BF_RNDN);
    }
    if (!(flags & mask) && input->sign && (op == 'H' || op == 'T' || op == 'h' || op == 'g')) bf_neg(result);
done:
    bf_delete(&d); bf_delete(&c); bf_delete(&b); bf_delete(&a); bf_delete(&one); bf_delete(&x);
    return flags;
}

static int papercalc_program_error(int flags) {
    if (flags & (BF_ST_OVERFLOW | BF_ST_UNDERFLOW | BF_ST_MEM_ERROR)) return PAPERCALC_ARITHMETIC_ERROR;
    if (flags & BF_ST_INVALID_OP) return PAPERCALC_UNDEFINED;
    if (flags & BF_ST_DIVIDE_ZERO) return PAPERCALC_DIVISION_BY_ZERO;
    return PAPERCALC_ARITHMETIC_ERROR;
}

int papercalc_libbf_program(const char *program, uint32_t precision_digits, char *output, size_t output_capacity) {
    return papercalc_libbf_program_cancellable(program, precision_digits, output, output_capacity, NULL, NULL);
}

int papercalc_libbf_program_cancellable(const char *program, uint32_t precision_digits, char *output, size_t output_capacity, papercalc_cancel_check check, void *cancel_context) {
    if (!program || !output || !output_capacity || !precision_digits || precision_digits > PAPERCALC_MAX_PRECISION ||
        !*program || strlen(program) > 8192) return PAPERCALC_INVALID_ARGUMENT;
    output[0] = '\0';
    if (papercalc_cancelled(check, cancel_context)) return PAPERCALC_CANCELLED;
    limb_t precision = (limb_t)ceil((double)precision_digits * 3.3219280948873626) + 512;
    bf_context_t context;
    bf_context_init(&context, papercalc_realloc, NULL);
    bf_t stack[128], temp, aux, scratch;
    for (size_t i = 0; i < 128; i++) bf_init(&context, &stack[i]);
    bf_init(&context, &temp); bf_init(&context, &aux); bf_init(&context, &scratch);
    size_t depth = 0, instructions = 0;
    int status = 0;
    const int mask = BF_ST_INVALID_OP | BF_ST_DIVIDE_ZERO | BF_ST_OVERFLOW | BF_ST_UNDERFLOW | BF_ST_MEM_ERROR;
    const char *cursor = program;
    while (*cursor && !status) {
        if (papercalc_cancelled(check, cancel_context)) { status = PAPERCALC_CANCELLED; break; }
        const char *end = strchr(cursor, ',');
        size_t length = end ? (size_t)(end - cursor) : strlen(cursor);
        if (++instructions > 512 || !length || length > 129) { status = PAPERCALC_INVALID_ARGUMENT; break; }
        if (length == 1 && (cursor[0] == 'p' || cursor[0] == 'E')) {
            if (depth == 128) { status = PAPERCALC_INVALID_ARGUMENT; break; }
            int flags;
            if (cursor[0] == 'p') flags = bf_const_pi(&stack[depth], precision, BF_RNDN);
            else {
                flags = bf_set_ui(&aux, 1);
                if (!(flags & mask)) flags = bf_exp(&stack[depth], &aux, precision, BF_RNDN);
            }
            if (flags & mask) status = papercalc_program_error(flags);
            else depth++;
        } else if (cursor[0] == '#') {
            if (depth == 128 || length == 1) { status = PAPERCALC_INVALID_ARGUMENT; break; }
            char number[129];
            size_t digits = 0, dots = 0;
            for (size_t i = 1; i < length; i++) {
                if (cursor[i] >= '0' && cursor[i] <= '9') digits++;
                else if (cursor[i] == '.') dots++;
                else { status = PAPERCALC_INVALID_DECIMAL; break; }
                number[i - 1] = cursor[i];
            }
            if (status || !digits || dots > 1) { status = PAPERCALC_INVALID_DECIMAL; break; }
            number[length - 1] = '\0';
            status = parse_decimal(&stack[depth], number, precision);
            if (!status) depth++;
        } else if (length == 1 && cursor[0] == 'F') {
            if (!depth) { status = PAPERCALC_INVALID_ARGUMENT; break; }
            bf_t *input = &stack[depth - 1];
            if (!bf_is_finite(input)) { status = PAPERCALC_ARITHMETIC_ERROR; break; }
            if (input->sign && !bf_is_zero(input)) { status = PAPERCALC_UNDEFINED; break; }
            int flags = bf_set(&aux, input);
            if (!(flags & mask)) flags = bf_rint(&aux, BF_RNDZ);
            if (flags & mask) { status = papercalc_program_error(flags); break; }
            if (!bf_cmp_eq(input, &aux)) { status = PAPERCALC_UNDEFINED; break; }
            int64_t integer = 0;
            flags = bf_get_int64(&integer, input, 0);
            if ((flags & BF_ST_INVALID_OP) || integer > 1000) { status = PAPERCALC_OUT_OF_RANGE; break; }
            if (flags & mask) { status = papercalc_program_error(flags); break; }
            flags = bf_set_ui(&temp, 1);
            for (int64_t factor = 2; factor <= integer && !(flags & mask); factor++) {
                if (papercalc_cancelled(check, cancel_context)) { status = PAPERCALC_CANCELLED; break; }
                flags = bf_mul_ui(&temp, &temp, (uint64_t)factor, precision, BF_RNDN);
            }
            if (status) break;
            if (flags & mask) status = papercalc_program_error(flags);
            else if (bf_set(input, &temp)) status = PAPERCALC_ARITHMETIC_ERROR;
        } else if (length == 1 && strchr("HCThfg", cursor[0])) {
            if (!depth) { status = PAPERCALC_INVALID_ARGUMENT; break; }
            int flags = papercalc_program_hyperbolic(&temp, &stack[depth - 1], cursor[0], precision);
            if (flags & mask) status = papercalc_program_error(flags);
            else if (bf_set(&stack[depth - 1], &temp)) status = PAPERCALC_ARITHMETIC_ERROR;
        } else if (length == 1 && strchr("ijkIJK", cursor[0])) {
            if (!depth) { status = PAPERCALC_INVALID_ARGUMENT; break; }
            const char op = cursor[0];
            const int degrees = op == 'I' || op == 'J' || op == 'K';
            bf_t *input = &stack[depth - 1];
            int flags = bf_set_ui(&aux, 1);
            if (flags & mask) { status = PAPERCALC_ARITHMETIC_ERROR; break; }
            int cmp_positive = bf_cmp(input, &aux);
            bf_neg(&aux);
            int cmp_negative = bf_cmp(input, &aux);
            if ((op == 'i' || op == 'I' || op == 'j' || op == 'J') &&
                (cmp_positive > 0 || cmp_negative < 0)) flags = BF_ST_INVALID_OP;
            int special = degrees && (bf_is_zero(input) || cmp_positive == 0 || cmp_negative == 0);
            if (!(flags & mask) && special) {
                int value;
                if (op == 'I') value = bf_is_zero(input) ? 0 : cmp_positive == 0 ? 90 : -90;
                else if (op == 'J') value = bf_is_zero(input) ? 90 : cmp_positive == 0 ? 0 : 180;
                else value = bf_is_zero(input) ? 0 : cmp_positive == 0 ? 45 : -45;
                flags = bf_set_si(&temp, value);
            } else if (!(flags & mask)) {
                if (op == 'i' || op == 'I') flags = bf_asin(&temp, input, precision, BF_RNDN);
                else if (op == 'j' || op == 'J') flags = bf_acos(&temp, input, precision, BF_RNDN);
                else flags = bf_atan(&temp, input, precision, BF_RNDN);
                if (degrees && !(flags & mask)) {
                    flags = bf_mul_ui(&temp, &temp, 180, precision, BF_RNDN);
                    if (!(flags & mask)) flags = bf_const_pi(&aux, precision, BF_RNDN);
                    if (!(flags & mask)) flags = bf_div(&scratch, &temp, &aux, precision, BF_RNDN);
                    if (!(flags & mask)) flags = bf_set(&temp, &scratch);
                }
            }
            if (flags & mask) status = papercalc_program_error(flags);
            else if (bf_set(&stack[depth - 1], &temp)) status = PAPERCALC_ARITHMETIC_ERROR;
        } else if (length == 1 && strchr("sctuvw", cursor[0])) {
            if (!depth) { status = PAPERCALC_INVALID_ARGUMENT; break; }
            const char op = cursor[0];
            const int degrees = op == 'u' || op == 'v' || op == 'w';
            bf_t *input = &stack[depth - 1];
            int flags = 0, quadrant = -1;
            if (degrees) {
                flags = bf_set_ui(&aux, 360);
                if (!(flags & mask)) flags = bf_rem(&scratch, input, &aux, BF_PREC_INF, BF_RNDN, BF_DIVREM_EUCLIDIAN);
                if (!(flags & mask)) {
                    if (bf_is_zero(&scratch)) quadrant = 0;
                    else {
                        for (int q = 1; q <= 3; q++) {
                            flags = bf_set_ui(&aux, (uint64_t)(90 * q));
                            if (flags & mask) break;
                            if (bf_cmp_eq(&scratch, &aux)) { quadrant = q; break; }
                        }
                    }
                }
                if (!(flags & mask) && quadrant < 0) {
                    flags = bf_const_pi(&aux, precision, BF_RNDN);
                    if (!(flags & mask)) flags = bf_mul(&temp, &scratch, &aux, precision, BF_RNDN);
                    if (!(flags & mask)) flags = bf_set_ui(&aux, 180);
                    if (!(flags & mask)) flags = bf_div(&scratch, &temp, &aux, precision, BF_RNDN);
                    input = &scratch;
                }
            }
            if (!(flags & mask) && quadrant >= 0) {
                static const int sine[] = {0, 1, 0, -1};
                static const int cosine[] = {1, 0, -1, 0};
                if (op == 'w' && quadrant % 2) flags = BF_ST_INVALID_OP;
                else flags = bf_set_si(&temp, op == 'u' ? sine[quadrant] : op == 'v' ? cosine[quadrant] : 0);
            } else if (!(flags & mask)) {
                if (op == 's' || op == 'u') flags = bf_sin(&temp, input, precision, BF_RNDN);
                else if (op == 'c' || op == 'v') flags = bf_cos(&temp, input, precision, BF_RNDN);
                else flags = bf_tan(&temp, input, precision, BF_RNDN);
            }
            if (flags & mask) status = papercalc_program_error(flags);
            else if (bf_set(&stack[depth - 1], &temp)) status = PAPERCALC_ARITHMETIC_ERROR;
        } else if (length == 1 && cursor[0] == '~') {
            if (!depth) status = PAPERCALC_INVALID_ARGUMENT;
        } else if (length == 1 && strchr("NSALD", cursor[0])) {
            if (!depth) { status = PAPERCALC_INVALID_ARGUMENT; break; }
            if (cursor[0] == 'N') bf_neg(&stack[depth - 1]);
            else if (cursor[0] == 'A') { if (stack[depth - 1].sign) bf_neg(&stack[depth - 1]); }
            else {
                if ((cursor[0] == 'L' || cursor[0] == 'D') &&
                    (bf_is_zero(&stack[depth - 1]) || stack[depth - 1].sign)) {
                    status = PAPERCALC_UNDEFINED;
                    break;
                }
                int flags = cursor[0] == 'S' ? bf_sqrt(&temp, &stack[depth - 1], precision, BF_RNDN)
                                             : bf_log(&temp, &stack[depth - 1], precision, BF_RNDN);
                if (cursor[0] == 'D' && !(flags & mask)) {
                    flags = bf_set_ui(&scratch, 10);
                    if (!(flags & mask)) flags = bf_log(&aux, &scratch, precision, BF_RNDN);
                    if (!(flags & mask)) flags = bf_div(&scratch, &temp, &aux, precision, BF_RNDN);
                    if (!(flags & mask)) flags = bf_set(&temp, &scratch);
                }
                if (flags & mask) status = papercalc_program_error(flags);
                else if (bf_set(&stack[depth - 1], &temp)) status = PAPERCALC_ARITHMETIC_ERROR;
            }
        } else if (length == 1 && strchr("+-*/PBR", cursor[0])) {
            if (depth < 2) { status = PAPERCALC_INVALID_ARGUMENT; break; }
            bf_t *lhs = &stack[depth - 2], *rhs = &stack[depth - 1];
            if (cursor[0] == '/' && bf_is_zero(rhs)) { status = PAPERCALC_DIVISION_BY_ZERO; break; }
            if (cursor[0] == 'P' && bf_is_zero(lhs) && rhs->sign && !bf_is_zero(rhs)) {
                status = PAPERCALC_DIVISION_BY_ZERO;
                break;
            }
            int flags;
            switch (cursor[0]) {
            case '+': flags = bf_add(&temp, lhs, rhs, precision, BF_RNDN); break;
            case '-': flags = bf_sub(&temp, lhs, rhs, precision, BF_RNDN); break;
            case '*': flags = bf_mul(&temp, lhs, rhs, precision, BF_RNDN); break;
            case 'P': flags = bf_pow(&temp, lhs, rhs, precision, BF_RNDN); break;
            case 'R': {
                int64_t degree = 0;
                flags = bf_get_int64(&degree, lhs, 0);
                if (!(flags & mask) && degree <= 0) flags = BF_ST_INVALID_OP;
                if (!(flags & mask)) flags = bf_set_si(&aux, degree);
                if (!(flags & mask) && !bf_cmp_eq(lhs, &aux)) flags = BF_ST_INVALID_OP;
                if (!(flags & mask) && rhs->sign && !bf_is_zero(rhs) && degree % 2 == 0) flags = BF_ST_INVALID_OP;
                if (!(flags & mask) && degree == 1) flags = bf_set(&temp, rhs);
                else if (!(flags & mask) && bf_is_zero(rhs)) flags = bf_set_ui(&temp, 0);
                else if (!(flags & mask)) {
                    flags = bf_set_ui(&aux, 1);
                    if (!(flags & mask)) flags = bf_div(&scratch, &aux, lhs, precision, BF_RNDN);
                    if (!(flags & mask)) flags = bf_set(&aux, rhs);
                    if (rhs->sign) bf_neg(&aux);
                    if (!(flags & mask)) flags = bf_pow(&temp, &aux, &scratch, precision, BF_RNDN);
                    if (!(flags & mask) && rhs->sign) bf_neg(&temp);
                }
                break;
            }
            case 'B':
                if (bf_is_zero(lhs) || lhs->sign || bf_is_zero(rhs) || rhs->sign) {
                    flags = BF_ST_INVALID_OP;
                    break;
                }
                flags = bf_log(&temp, rhs, precision, BF_RNDN);
                if (!(flags & mask)) flags = bf_log(&aux, lhs, precision, BF_RNDN);
                if (!(flags & mask) && bf_is_zero(&aux)) flags = BF_ST_INVALID_OP;
                if (!(flags & mask)) flags = bf_div(&scratch, &temp, &aux, precision, BF_RNDN);
                if (!(flags & mask)) flags = bf_set(&temp, &scratch);
                break;
            default: flags = bf_div(&temp, lhs, rhs, precision, BF_RNDN); break;
            }
            if (flags & mask) status = papercalc_program_error(flags);
            else if (bf_set(lhs, &temp)) status = PAPERCALC_ARITHMETIC_ERROR;
            else depth--;
        } else status = PAPERCALC_INVALID_ARGUMENT;
        if (end && !end[1]) { status = PAPERCALC_INVALID_ARGUMENT; break; }
        cursor = end ? end + 1 : cursor + length;
    }
    if (!status && depth != 1) status = PAPERCALC_INVALID_ARGUMENT;
    if (!status && !bf_is_finite(&stack[0])) status = PAPERCALC_ARITHMETIC_ERROR;
    if (!status) {
        char *formatted = bf_ftoa(NULL, &stack[0], 10, precision_digits, BF_RNDN | BF_FTOA_FORMAT_FIXED);
        if (!formatted) status = PAPERCALC_ARITHMETIC_ERROR;
        else {
            size_t length = strlen(formatted);
            if (length + 1 > output_capacity) status = PAPERCALC_OUTPUT_TOO_SMALL;
            else memcpy(output, formatted, length + 1);
            bf_free(&context, formatted);
        }
    }
    bf_delete(&scratch); bf_delete(&aux); bf_delete(&temp);
    if (status == 0 && papercalc_cancelled(check, cancel_context)) { output[0] = '\0'; status = PAPERCALC_CANCELLED; }
    for (size_t i = 0; i < 128; i++) bf_delete(&stack[i]);
    bf_context_end(&context);
    return status;
}

/* Exact integer postfix evaluator. Every intermediate is bounded to 65536 bits. */
static int integer_product_fits(const bf_t *a, const bf_t *b) {
    return bf_is_zero(a) || bf_is_zero(b) ||
        (a->expn <= 65536 && b->expn <= 65536 && a->expn <= 65537 - b->expn);
}

int papercalc_libbf_integer_program(const char *program, char *output, size_t capacity) {
    return papercalc_libbf_integer_program_cancellable(program, output, capacity, NULL, NULL);
}

int papercalc_libbf_integer_program_cancellable(const char *program, char *output, size_t capacity, papercalc_cancel_check check, void *cancel_context) {
    if (!program || !*program || strlen(program) > 8192 || !output || !capacity) return PAPERCALC_INVALID_ARGUMENT;
    output[0] = '\0';
    if (papercalc_cancelled(check, cancel_context)) return PAPERCALC_CANCELLED;
    bf_context_t context;
    bf_context_init(&context, papercalc_realloc, NULL);
    bf_t stack[128], temp, q, rem, factor, power;
    for (size_t i = 0; i < 128; i++) bf_init(&context, &stack[i]);
    bf_init(&context, &temp); bf_init(&context, &q); bf_init(&context, &rem);
    bf_init(&context, &factor); bf_init(&context, &power);
    size_t depth = 0, count = 0;
    int status = 0;
    const char *cursor = program;
    while (*cursor && !status) {
        if (papercalc_cancelled(check, cancel_context)) { status = PAPERCALC_CANCELLED; break; }
        const char *end = strchr(cursor, ',');
        size_t length = end ? (size_t)(end - cursor) : strlen(cursor);
        if (++count > 512 || !length || length > 129) { status = PAPERCALC_INVALID_ARGUMENT; break; }
        if (*cursor == '#') {
            if (depth == 128 || length == 1) { status = PAPERCALC_INVALID_ARGUMENT; break; }
            char digits[129];
            for (size_t i = 1; i < length; i++) {
                if (cursor[i] < '0' || cursor[i] > '9') { status = PAPERCALC_INVALID_DECIMAL; break; }
                digits[i - 1] = cursor[i];
            }
            digits[length - 1] = '\0';
            if (!status) status = parse_decimal(&stack[depth], digits, BF_PREC_INF);
            if (!status) depth++;
        } else if (length == 1 && *cursor == 'N') {
            if (!depth) status = PAPERCALC_INVALID_ARGUMENT;
            else bf_neg(&stack[depth - 1]);
        } else if (length == 1 && *cursor == 'A') {
            if (!depth) status = PAPERCALC_INVALID_ARGUMENT;
            else if (stack[depth - 1].sign) bf_neg(&stack[depth - 1]);
        } else if (length == 1 && *cursor == 'F') {
            if (!depth) { status = PAPERCALC_INVALID_ARGUMENT; break; }
            bf_t *value = &stack[depth - 1];
            if (value->sign && !bf_is_zero(value)) { status = PAPERCALC_UNDEFINED; break; }
            int64_t n = 0;
            if ((bf_get_int64(&n, value, 0) & BF_ST_INVALID_OP) || n > 1000) { status = PAPERCALC_OUT_OF_RANGE; break; }
            int flags = bf_set_ui(&temp, 1);
            for (int64_t i = 2; i <= n && !flags; i++) {
                if (papercalc_cancelled(check, cancel_context)) { status = PAPERCALC_CANCELLED; break; }
                flags = bf_mul_ui(&temp, &temp, (uint64_t)i, BF_PREC_INF, BF_RNDN);
            }
            if (status) break;
            if (flags || bf_set(value, &temp)) status = PAPERCALC_ARITHMETIC_ERROR;
        } else if (length == 1 && strchr("+-*/PKQM", *cursor)) {
            if (depth < 2) { status = PAPERCALC_INVALID_ARGUMENT; break; }
            bf_t *a = &stack[depth - 2], *b = &stack[depth - 1];
            int flags = 0;
            switch (*cursor) {
                case '+': flags = bf_add(&temp, a, b, BF_PREC_INF, BF_RNDN); break;
                case '-': flags = bf_sub(&temp, a, b, BF_PREC_INF, BF_RNDN); break;
                case '*':
                    if (!integer_product_fits(a, b)) status = PAPERCALC_OUT_OF_RANGE;
                    else flags = bf_mul(&temp, a, b, BF_PREC_INF, BF_RNDN);
                    break;
                case '/':
                    if (bf_is_zero(b)) status = PAPERCALC_DIVISION_BY_ZERO;
                    else {
                        flags = bf_divrem(&q, &rem, a, b, BF_PREC_INF, BF_RNDN, BF_RNDZ);
                        if (!flags && !bf_is_zero(&rem)) status = -8;
                        if (!flags && !status) flags = bf_set(&temp, &q);
                    }
                    break;
                case 'M':
                    if (bf_is_zero(b)) status = PAPERCALC_DIVISION_BY_ZERO;
                    else {
                        flags = bf_divrem(&q, &rem, a, b, BF_PREC_INF, BF_RNDN, BF_RNDZ);
                        if (!flags && bf_is_zero(&rem)) flags = bf_set_ui(&rem, 0);
                        if (!flags && rem.sign && !bf_is_zero(&rem)) {
                            flags = bf_set(&factor, b);
                            if (!flags && factor.sign) bf_neg(&factor);
                            if (!flags) flags = bf_add(&rem, &rem, &factor, BF_PREC_INF, BF_RNDN);
                        }
                        if (!flags) flags = bf_set(&temp, &rem);
                    }
                    break;
                case 'K':
                case 'Q': {
                    if ((a->sign && !bf_is_zero(a)) || (b->sign && !bf_is_zero(b)) || bf_cmp(b, a) > 0) {
                        status = PAPERCALC_UNDEFINED; break;
                    }
                    int64_t n = 0, r = 0;
                    if ((bf_get_int64(&n, a, 0) & BF_ST_INVALID_OP) || n > 1000) {
                        status = PAPERCALC_OUT_OF_RANGE; break;
                    }
                    if (bf_get_int64(&r, b, 0) & BF_ST_INVALID_OP) { status = PAPERCALC_OUT_OF_RANGE; break; }
                    int64_t count = *cursor == 'K' && r > n - r ? n - r : r;
                    flags = bf_set_ui(&temp, 1);
                    for (int64_t i = 1; i <= count && !flags && !status; i++) {
                        if (papercalc_cancelled(check, cancel_context)) { status = PAPERCALC_CANCELLED; break; }
                        flags = bf_mul_ui(&temp, &temp, (uint64_t)(n - count + i), BF_PREC_INF, BF_RNDN);
                        if (*cursor == 'K' && !flags) {
                            flags = bf_set_ui(&factor, (uint64_t)i);
                            if (!flags) flags = bf_divrem(&q, &rem, &temp, &factor, BF_PREC_INF, BF_RNDN, BF_RNDZ);
                            if (!flags && !bf_is_zero(&rem)) status = PAPERCALC_ARITHMETIC_ERROR;
                            if (!flags && !status) flags = bf_set(&temp, &q);
                        }
                    }
                    break;
                }
                case 'P': {
                    if (b->sign && !bf_is_zero(b)) { status = PAPERCALC_UNDEFINED; break; }
                    int64_t n = 0;
                    if ((bf_get_int64(&n, b, 0) & BF_ST_INVALID_OP) || n > 1000) { status = PAPERCALC_OUT_OF_RANGE; break; }
                    flags = bf_set_ui(&power, 1);
                    if (!flags) flags = bf_set(&factor, a);
                    while (n && !flags && !status) {
                        if (papercalc_cancelled(check, cancel_context)) { status = PAPERCALC_CANCELLED; break; }
                        if (n & 1) {
                            if (!integer_product_fits(&power, &factor)) status = PAPERCALC_OUT_OF_RANGE;
                            else {
                                flags = bf_mul(&power, &power, &factor, BF_PREC_INF, BF_RNDN);
                                if (!flags && !bf_is_zero(&power) && power.expn > 65536) status = PAPERCALC_OUT_OF_RANGE;
                            }
                        }
                        n >>= 1;
                        if (n && !flags && !status) {
                            if (!integer_product_fits(&factor, &factor)) status = PAPERCALC_OUT_OF_RANGE;
                            else {
                                flags = bf_mul(&factor, &factor, &factor, BF_PREC_INF, BF_RNDN);
                                if (!flags && !bf_is_zero(&factor) && factor.expn > 65536) status = PAPERCALC_OUT_OF_RANGE;
                            }
                        }
                    }
                    if (!flags && !status) flags = bf_set(&temp, &power);
                    break;
                }
            }
            if (flags) status = PAPERCALC_ARITHMETIC_ERROR;
            if (!status && !bf_is_zero(&temp) && temp.expn > 65536) status = PAPERCALC_OUT_OF_RANGE;
            if (!status && bf_set(a, &temp)) status = PAPERCALC_ARITHMETIC_ERROR;
            if (!status) depth--;
        } else status = PAPERCALC_INVALID_ARGUMENT;
        if (end && !end[1]) status = PAPERCALC_INVALID_ARGUMENT;
        cursor = end ? end + 1 : cursor + length;
    }
    if (!status && depth != 1) status = PAPERCALC_INVALID_ARGUMENT;
    if (!status) {
        char *formatted = bf_ftoa(NULL, &stack[0], 10, 0, BF_RNDN | BF_FTOA_FORMAT_FRAC);
        if (!formatted) status = PAPERCALC_ARITHMETIC_ERROR;
        else {
            if (strlen(formatted) + 1 > capacity) status = PAPERCALC_OUTPUT_TOO_SMALL;
            else strcpy(output, formatted);
            bf_free(&context, formatted);
        }
    }
    if (status == 0 && papercalc_cancelled(check, cancel_context)) { output[0] = '\0'; status = PAPERCALC_CANCELLED; }
    for (size_t i = 0; i < 128; i++) bf_delete(&stack[i]);
    bf_delete(&temp); bf_delete(&q); bf_delete(&rem); bf_delete(&factor); bf_delete(&power);
    bf_context_end(&context);
    return status;
}

/* Reduce two decimal integers; both operands are limited to 65536 bits. */
int papercalc_libbf_integer_ratio(const char *numerator, const char *denominator,
                                  char *output, size_t capacity) {
    return papercalc_libbf_integer_ratio_cancellable(numerator, denominator, output, capacity, NULL, NULL);
}

int papercalc_libbf_integer_ratio_cancellable(const char *numerator, const char *denominator,
                                  char *output, size_t capacity, papercalc_cancel_check check, void *cancel_context) {
    if (!numerator || !denominator || !output || !capacity || strlen(numerator) > 19730 || strlen(denominator) > 19730)
        return PAPERCALC_INVALID_ARGUMENT;
    output[0] = '\0';
    if (papercalc_cancelled(check, cancel_context)) return PAPERCALC_CANCELLED;
    const char *inputs[2] = { numerator, denominator };
    for (int i = 0; i < 2; i++) {
        const char *p = inputs[i];
        if (*p == '-') p++;
        if (!*p) return PAPERCALC_INVALID_DECIMAL;
        for (; *p; p++) if (*p < '0' || *p > '9') return PAPERCALC_INVALID_DECIMAL;
    }
    bf_context_t context;
    bf_context_init(&context, papercalc_realloc, NULL);
    bf_t n, d, a, b, rem, q, reduced_n, reduced_d;
    bf_init(&context, &n); bf_init(&context, &d); bf_init(&context, &a); bf_init(&context, &b);
    bf_init(&context, &rem); bf_init(&context, &q); bf_init(&context, &reduced_n); bf_init(&context, &reduced_d);
    int status = parse_decimal(&n, numerator, BF_PREC_INF);
    if (!status) status = parse_decimal(&d, denominator, BF_PREC_INF);
    if (!status && ((!bf_is_zero(&n) && n.expn > 65536) || (!bf_is_zero(&d) && d.expn > 65536))) status = PAPERCALC_OUT_OF_RANGE;
    if (!status && bf_is_zero(&d)) status = PAPERCALC_DIVISION_BY_ZERO;
    if (!status && d.sign) { bf_neg(&n); bf_neg(&d); }
    if (!status && bf_is_zero(&n)) status = bf_set_ui(&n, 0) ? PAPERCALC_ARITHMETIC_ERROR : 0;
    if (!status && (bf_set(&a, &n) || bf_set(&b, &d))) status = PAPERCALC_ARITHMETIC_ERROR;
    if (!status && a.sign) bf_neg(&a);
    size_t steps = 0;
    while (!status && !bf_is_zero(&b)) {
        if (papercalc_cancelled(check, cancel_context)) { status = PAPERCALC_CANCELLED; break; }
        if (++steps > 100000) { status = PAPERCALC_OUT_OF_RANGE; break; }
        if (bf_divrem(&q, &rem, &a, &b, BF_PREC_INF, BF_RNDN, BF_RNDZ) || bf_set(&a, &b) || bf_set(&b, &rem)) status = PAPERCALC_ARITHMETIC_ERROR;
    }
    if (!status && (bf_divrem(&reduced_n, &rem, &n, &a, BF_PREC_INF, BF_RNDN, BF_RNDZ) || !bf_is_zero(&rem) ||
                    bf_divrem(&reduced_d, &rem, &d, &a, BF_PREC_INF, BF_RNDN, BF_RNDZ) || !bf_is_zero(&rem))) status = PAPERCALC_ARITHMETIC_ERROR;
    if (!status) {
        char *top = bf_ftoa(NULL, &reduced_n, 10, 0, BF_RNDN | BF_FTOA_FORMAT_FRAC);
        char *bottom = bf_ftoa(NULL, &reduced_d, 10, 0, BF_RNDN | BF_FTOA_FORMAT_FRAC);
        if (!top || !bottom) status = PAPERCALC_ARITHMETIC_ERROR;
        else {
            size_t top_len = strlen(top), bottom_len = strlen(bottom);
            int whole = strcmp(bottom, "1") == 0;
            size_t required = top_len + (whole ? 0 : bottom_len + 1) + 1;
            if (required > capacity) status = PAPERCALC_OUTPUT_TOO_SMALL;
            else {
                memcpy(output, top, top_len);
                if (!whole) { output[top_len++] = '/'; memcpy(output + top_len, bottom, bottom_len); top_len += bottom_len; }
                output[top_len] = '\0';
            }
        }
        if (top) bf_free(&context, top);
        if (bottom) bf_free(&context, bottom);
    }
    if (status == 0 && papercalc_cancelled(check, cancel_context)) { output[0] = '\0'; status = PAPERCALC_CANCELLED; }
    bf_delete(&n); bf_delete(&d); bf_delete(&a); bf_delete(&b); bf_delete(&rem);
    bf_delete(&q); bf_delete(&reduced_n); bf_delete(&reduced_d);
    bf_context_end(&context);
    return status;
}

int papercalc_libbf_integer_ratio_decimal(const char *numerator, const char *denominator,
                                          uint32_t digits, char *output, size_t capacity) {
    if (!numerator || !denominator || !output || !capacity || !digits || digits > PAPERCALC_MAX_PRECISION ||
        strlen(numerator) > 19730 || strlen(denominator) > 19730) return PAPERCALC_INVALID_ARGUMENT;
    output[0] = '\0';
    const char *inputs[2] = { numerator, denominator };
    for (int i = 0; i < 2; i++) {
        const char *p = inputs[i];
        if (*p == '-') p++;
        if (!*p) return PAPERCALC_INVALID_DECIMAL;
        for (; *p; p++) if (*p < '0' || *p > '9') return PAPERCALC_INVALID_DECIMAL;
    }
    bf_context_t context;
    bf_context_init(&context, papercalc_realloc, NULL);
    bf_t n, d, result;
    bf_init(&context, &n); bf_init(&context, &d); bf_init(&context, &result);
    int status = parse_decimal(&n, numerator, BF_PREC_INF);
    if (!status) status = parse_decimal(&d, denominator, BF_PREC_INF);
    if (!status && ((!bf_is_zero(&n) && n.expn > 65536) || (!bf_is_zero(&d) && d.expn > 65536))) status = PAPERCALC_OUT_OF_RANGE;
    if (!status && bf_is_zero(&d)) status = PAPERCALC_DIVISION_BY_ZERO;
    limb_t precision = (limb_t)ceil((double)digits * 3.3219280948873626) + 64;
    if (!status) {
        int flags = bf_div(&result, &n, &d, precision, BF_RNDN);
        if (flags & (BF_ST_INVALID_OP | BF_ST_DIVIDE_ZERO | BF_ST_OVERFLOW | BF_ST_UNDERFLOW | BF_ST_MEM_ERROR)) status = PAPERCALC_ARITHMETIC_ERROR;
    }
    if (!status) {
        char *formatted = bf_ftoa(NULL, &result, 10, digits, BF_RNDN | BF_FTOA_FORMAT_FIXED);
        if (!formatted) status = PAPERCALC_ARITHMETIC_ERROR;
        else {
            size_t size = strlen(formatted) + 1;
            if (size > capacity) status = PAPERCALC_OUTPUT_TOO_SMALL;
            else memcpy(output, formatted, size);
            bf_free(&context, formatted);
        }
    }
    bf_delete(&n); bf_delete(&d); bf_delete(&result); bf_context_end(&context);
    return status;
}
