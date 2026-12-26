package dev.gitopsdemo.api;

import java.util.stream.IntStream;

import jakarta.validation.constraints.Max;
import jakarta.validation.constraints.Min;

import org.springframework.web.bind.annotation.GetMapping;
import org.springframework.web.bind.annotation.PathVariable;
import org.springframework.web.bind.annotation.RestController;

/**
 * Real CPU work, so a load test can push the service into scaling out. It uses plain trial
 * division on purpose: a faster method would need far more traffic to show the same thing.
 */
@RestController
class PrimesController {

	static final int LARGEST_LIMIT = 200_000;

	@GetMapping("/api/primes/{limit}")
	Primes count(@PathVariable @Min(2) @Max(LARGEST_LIMIT) int limit) {
		return new Primes(limit, IntStream.rangeClosed(2, limit).filter(PrimesController::isPrime).count());
	}

	private static boolean isPrime(int number) {
		for (int divisor = 2; (long) divisor * divisor <= number; divisor++) {
			if (number % divisor == 0) {
				return false;
			}
		}
		return true;
	}

	record Primes(int limit, long count) {
	}

}
