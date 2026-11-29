module i18n

pub enum PluralForm {
	invalid
	zero
	one
	two
	few
	many
	other
}

// PluralCount stores an exact decimal count and its fixed-width CLDR operands.
// The n operand is evaluated from these operands and raw rather than stored as a float.
pub struct PluralCount {
	raw string
	i   u64
	v   u64
	w   u64
	f   u64
	t   u64
	c   i64 // reserved for compact-decimal input; currently always zero.
}

// plural_count_int creates a plural count from a signed 64 bit integer.
pub fn plural_count_int(value i64) PluralCount {
	return PluralCount{
		raw: value.str()
		i:   absolute_magnitude_i64(value)
	}
}

// plural_count_string parses plain decimal notation without an exponent.
// Whole values must be representable by i64. Fractional operands must fit u64.
pub fn plural_count_string(value string) !PluralCount {
	if value == '' {
		return error('plural count cannot be empty')
	}

	mut dot_seen := false
	mut whole_digits := []u8{}
	mut fraction_digits := []u8{}
	for index, ch in value {
		if ch == `-` {
			if index != 0 {
				return error('plural count contains an invalid sign')
			}
			whole_digits << u8(ch)
			continue
		}
		if ch == `.` {
			if dot_seen {
				return error('plural count contains multiple decimal points')
			}
			if index == 0 || (index == 1 && value[0] == `-`) {
				return error('plural count must include digits before the decimal point')
			}
			dot_seen = true
			continue
		}
		if ch < `0` || ch > `9` {
			return error('plural count contains an invalid digit')
		}
		if !dot_seen {
			whole_digits << u8(ch)
		} else {
			fraction_digits << u8(ch)
		}
	}

	if whole_digits.len == 0 || (whole_digits.len == 1 && whole_digits[0] == `-`) {
		return error('plural count must include digits')
	}
	if dot_seen && value.ends_with('.') {
		return error('plural count must include digits after the decimal point')
	}

	mut significant_fraction_len := fraction_digits.len
	for significant_fraction_len > 0 && fraction_digits[significant_fraction_len - 1] == `0` {
		significant_fraction_len--
	}

	return PluralCount{
		raw: value
		i:   parse_whole_magnitude(whole_digits)!
		v:   u64(fraction_digits.len)
		w:   u64(significant_fraction_len)
		f:   parse_decimal_u64(fraction_digits)!
		t:   parse_decimal_u64(fraction_digits[..significant_fraction_len])!
	}
}

pub fn (count PluralCount) str() string {
	return count.raw
}

fn has_plural_rule_for_language(tag LanguageTag) bool {
	return match tag.base_key() {
		'en', 'art', 'tr' { true }
		else { false }
	}
}

pub fn plural_form_for_language(tag LanguageTag, count PluralCount) !PluralForm {
	match tag.base_key() {
		'en', 'art' {
			return english_plural_form(count)
		}
		'tr' {
			return .other
		}
		else {
			return error('no plural rule registered for ${tag.str()}')
		}
	}
}

fn english_plural_form(count PluralCount) PluralForm {
	if count.i == 1 && count.v == 0 {
		return .one
	}
	return .other
}

fn absolute_magnitude_i64(value i64) u64 {
	if value < 0 {
		// offset before negation so the minimum i64 remains representable.
		return u64(-(value + 1)) + 1
	}
	return u64(value)
}

fn parse_whole_magnitude(whole_digits []u8) !u64 {
	negative := whole_digits[0] == `-`
	digit_start := if negative { 1 } else { 0 }
	mut meaningful_start := digit_start
	for meaningful_start < whole_digits.len && whole_digits[meaningful_start] == `0` {
		meaningful_start++
	}
	if meaningful_start == whole_digits.len {
		return 0
	}

	limit := if negative { '9223372036854775808' } else { '9223372036854775807' }
	meaningful_len := whole_digits.len - meaningful_start
	if meaningful_len > limit.len {
		return error('plural count whole number is outside i64 range')
	}
	if meaningful_len == limit.len {
		for i := 0; i < meaningful_len; i++ {
			digit := whole_digits[meaningful_start + i]
			limit_digit := limit[i]
			if digit > limit_digit {
				return error('plural count whole number is outside i64 range')
			}
			if digit < limit_digit {
				break
			}
		}
	}

	mut parsed := u64(0)
	for i := digit_start; i < whole_digits.len; i++ {
		digit := u64(whole_digits[i] - `0`)
		parsed = parsed * 10 + digit
	}
	return parsed
}

fn parse_decimal_u64(digits []u8) !u64 {
	mut parsed := u64(0)
	for digit_byte in digits {
		digit := u64(digit_byte - `0`)
		if parsed > (max_u64 - digit) / 10 {
			return error('plural count fractional digits are outside u64 range')
		}
		parsed = parsed * 10 + digit
	}
	return parsed
}
