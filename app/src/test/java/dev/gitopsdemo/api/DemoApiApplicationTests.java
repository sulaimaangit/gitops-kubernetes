package dev.gitopsdemo.api;

import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.get;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.jsonPath;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.status;

import org.junit.jupiter.api.Test;
import org.junit.jupiter.params.ParameterizedTest;
import org.junit.jupiter.params.provider.CsvSource;
import org.junit.jupiter.params.provider.ValueSource;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.boot.test.context.SpringBootTest;
import org.springframework.boot.webmvc.test.autoconfigure.AutoConfigureMockMvc;
import org.springframework.test.web.servlet.MockMvc;

@SpringBootTest(properties = { "demo.version=sha-abc1234", "demo.environment=test" })
@AutoConfigureMockMvc
class DemoApiApplicationTests {

	@Autowired
	MockMvc http;

	@Test
	void versionShowsTheBuildAndEnvironment() throws Exception {
		http.perform(get("/api/version"))
			.andExpect(status().isOk())
			.andExpect(jsonPath("$.version").value("sha-abc1234"))
			.andExpect(jsonPath("$.environment").value("test"));
	}

	@ParameterizedTest
	@CsvSource({ "2, 1", "10, 4", "100, 25", "10000, 1229" })
	void countsPrimes(int limit, int count) throws Exception {
		http.perform(get("/api/primes/{limit}", limit))
			.andExpect(status().isOk())
			.andExpect(jsonPath("$.count").value(count));
	}

	@ParameterizedTest
	@ValueSource(strings = { "1", "200001", "abc" })
	void refusesLimitsThatAreInvalidOrTooExpensive(String limit) throws Exception {
		http.perform(get("/api/primes/{limit}", limit)).andExpect(status().isBadRequest());
	}

	@ParameterizedTest
	@ValueSource(strings = { "liveness", "readiness" })
	void probesAnswer(String probe) throws Exception {
		http.perform(get("/actuator/health/{probe}", probe)).andExpect(status().isOk());
	}

}
