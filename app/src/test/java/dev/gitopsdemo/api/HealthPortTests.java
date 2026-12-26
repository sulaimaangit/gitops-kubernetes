package dev.gitopsdemo.api;

import static org.assertj.core.api.Assertions.assertThat;

import java.net.URI;
import java.net.http.HttpClient;
import java.net.http.HttpRequest;
import java.net.http.HttpResponse.BodyHandlers;

import org.junit.jupiter.params.ParameterizedTest;
import org.junit.jupiter.params.provider.ValueSource;
import org.springframework.beans.factory.annotation.Value;
import org.springframework.boot.test.context.SpringBootTest;
import org.springframework.boot.test.context.SpringBootTest.WebEnvironment;

/** Uses real ports, because the point is which port answers. */
@SpringBootTest(webEnvironment = WebEnvironment.RANDOM_PORT, properties = "management.server.port=0")
class HealthPortTests {

	@Value("${local.server.port}")
	int apiPort;

	@Value("${local.management.port}")
	int healthPort;

	@ParameterizedTest
	@ValueSource(strings = { "liveness", "readiness" })
	void probesAnswerOnlyOnTheHealthPort(String probe) throws Exception {
		assertThat(status(healthPort, probe)).isEqualTo(200);
		assertThat(status(apiPort, probe)).isEqualTo(404);
	}

	private static int status(int port, String probe) throws Exception {
		URI address = URI.create("http://localhost:%d/actuator/health/%s".formatted(port, probe));
		try (HttpClient client = HttpClient.newHttpClient()) {
			return client.send(HttpRequest.newBuilder(address).build(), BodyHandlers.discarding()).statusCode();
		}
	}

}
