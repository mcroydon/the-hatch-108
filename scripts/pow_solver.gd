class_name PowSolver
extends RefCounted


static func sha256_hex(text: String) -> String:
	var ctx := HashingContext.new()
	ctx.start(HashingContext.HASH_SHA256)
	ctx.update(text.to_utf8_buffer())
	return ctx.finish().hex_encode()


static func has_leading_zero_hex(hex_digest: String, difficulty: int) -> bool:
	if difficulty <= 0:
		return true
	if hex_digest.length() < difficulty:
		return false
	for i in range(difficulty):
		if hex_digest.unicode_at(i) != 48: # '0'
			return false
	return true


static func verify_pow(input_text: String, difficulty: int) -> bool:
	return has_leading_zero_hex(sha256_hex(input_text), difficulty)


# Finds a decimal nonce string such that SHA-256(prefix + ":" + nonce) starts with `difficulty` hex zeros.
static func solve_pow(prefix: String, difficulty: int, max_iterations: int = 2000000) -> String:
	var ctx := HashingContext.new()
	var base := prefix + ":"
	var full_bytes := difficulty / 2
	var odd_nibble := (difficulty % 2) == 1

	for nonce in range(max_iterations):
		var nonce_str := str(nonce)
		ctx.start(HashingContext.HASH_SHA256)
		ctx.update((base + nonce_str).to_utf8_buffer())
		var digest := ctx.finish()

		var ok := true
		for i in range(full_bytes):
			if digest[i] != 0:
				ok = false
				break
		if ok and odd_nibble and (digest[full_bytes] & 0xF0) != 0:
			ok = false
		if ok:
			return nonce_str
	return ""
