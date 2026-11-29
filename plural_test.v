module i18n

struct OperandExpectation {
	input string
	i     u64
	v     u64
	w     u64
	f     u64
	t     u64
}

fn test_english_integer_one_is_one() {
	tag := parse_language_tag('en') or { panic(err) }
	count := plural_count_int(1)

	form := plural_form_for_language(tag, count) or { panic(err) }

	assert form == .one
}

fn test_english_negative_integer_one_is_one() {
	tag := parse_language_tag('en') or { panic(err) }
	count := plural_count_int(-1)

	form := plural_form_for_language(tag, count) or { panic(err) }

	assert form == .one
}

fn test_english_integer_two_is_other() {
	tag := parse_language_tag('en') or { panic(err) }
	count := plural_count_int(2)

	form := plural_form_for_language(tag, count) or { panic(err) }

	assert form == .other
}

fn test_english_decimal_one_point_zero_is_other() {
	tag := parse_language_tag('en') or { panic(err) }
	count := plural_count_string('1.0') or { panic(err) }

	form := plural_form_for_language(tag, count) or { panic(err) }

	assert form == .other
}

fn test_english_negative_string_one_is_one() {
	tag := parse_language_tag('en') or { panic(err) }
	count := plural_count_string('-1') or { panic(err) }

	form := plural_form_for_language(tag, count) or { panic(err) }

	assert form == .one
}

fn test_decimal_operand_normalization() {
	cases := [
		OperandExpectation{ input: '0' },
		OperandExpectation{ input: '-0' },
		OperandExpectation{ input: '1.0', i: 1, v: 1 },
		OperandExpectation{ input: '1.00', i: 1, v: 2 },
		OperandExpectation{ input: '1.0200', i: 1, v: 4, w: 2, f: 200, t: 2 },
		OperandExpectation{ input: '0.0010', v: 4, w: 3, f: 10, t: 1 },
		OperandExpectation{ input: '-1.2300', i: 1, v: 4, w: 2, f: 2300, t: 23 },
		OperandExpectation{ input: '1.000000000000000000001', i: 1, v: 21, w: 21, f: 1, t: 1 },
		OperandExpectation{
			input: '0.018446744073709551615'
			v:     21
			w:     21
			f:     max_u64
			t:     max_u64
		},
	]

	for expected in cases {
		count := plural_count_string(expected.input) or { panic(err) }
		assert count.i == expected.i
		assert count.v == expected.v
		assert count.w == expected.w
		assert count.f == expected.f
		assert count.t == expected.t
		assert count.c == 0
	}
}

fn test_fraction_u64_boundaries() {
	max := plural_count_string('1.18446744073709551615') or { panic(err) }
	assert max.f == max_u64

	plural_count_string('1.18446744073709551616') or {
		assert err.msg().contains('fractional digits are outside u64 range')
		return
	}
	assert false
}

fn test_turkish_always_uses_other() {
	tag := parse_language_tag('tr') or { panic(err) }

	assert plural_form_for_language(tag, plural_count_int(1)) or { panic(err) } == .other
	assert plural_form_for_language(tag, plural_count_int(2)) or { panic(err) } == .other
	assert plural_form_for_language(tag, plural_count_string('1.0') or { panic(err) }) or {
		panic(err)
	} == .other
}

fn test_artificial_klingon_follows_english() {
	tag := parse_language_tag('art-x-klingon') or { panic(err) }

	assert plural_form_for_language(tag, plural_count_int(1)) or { panic(err) } == .one
	assert plural_form_for_language(tag, plural_count_int(2)) or { panic(err) } == .other
	assert plural_form_for_language(tag, plural_count_string('1.0') or { panic(err) }) or {
		panic(err)
	} == .other
}

fn test_unknown_language_errors() {
	tag := parse_language_tag('ru') or { panic(err) }

	plural_form_for_language(tag, plural_count_int(1)) or {
		assert err.msg().contains('no plural rule registered for ru')
		return
	}

	assert false
}

fn test_invalid_decimal_strings_return_error() {
	plural_count_string('1.2.3') or { return }

	assert false
}

fn test_i64_boundary_values_parse_successfully() {
	max := plural_count_string('9223372036854775807') or { panic(err) }
	min := plural_count_string('-9223372036854775808') or { panic(err) }

	assert max.i.str() == '9223372036854775807'
	assert min.i.str() == '9223372036854775808'
}

fn test_i64_minimum_uses_absolute_magnitude() {
	count := plural_count_int(i64(-9223372036854775807) - 1)

	assert count.i.str() == '9223372036854775808'
}

fn test_i64_positive_overflow_returns_error() {
	plural_count_string('9223372036854775808') or { return }

	assert false
}

fn test_i64_negative_overflow_returns_error() {
	plural_count_string('-9223372036854775809') or { return }

	assert false
}
