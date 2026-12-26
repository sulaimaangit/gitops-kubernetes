package dev.gitopsdemo.api;

import org.springframework.beans.factory.annotation.Value;
import org.springframework.web.bind.annotation.GetMapping;
import org.springframework.web.bind.annotation.RestController;

/** Shows which build answered, so a rollout can be watched from outside the cluster. */
@RestController
class VersionController {

	private final Version version;

	VersionController(@Value("${demo.version}") String version, @Value("${demo.environment}") String environment,
			@Value("${HOSTNAME:unknown}") String pod) {
		this.version = new Version(version, environment, pod);
	}

	@GetMapping("/api/version")
	Version version() {
		return version;
	}

	record Version(String version, String environment, String pod) {
	}

}
